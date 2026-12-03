import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../models/connection_mode.dart';
import '../models/director_state.dart';
import '../models/discovered_device.dart';
import '../models/native_log_entry.dart';
import 'android_virtual_display_service.dart';

/// Representa una sesión UDP activa con un equipo remoto (Director o Cliente).
class DeviceSession {
  final String id; // clave única, normalmente "$host:$port"
  final InternetAddress address;
  final int port;
  final String clientName;
  final String targetHostName;

  bool isConnected;
  int packetSequence;
  int sessionId;
  int clientSystemIndex;
  Uint8List? peerGuid;
  DateTime lastPacketReceived;
  DateTime lastKeepAliveSent;

  DeviceSession({
    required this.id,
    required this.address,
    required this.port,
    required this.clientName,
    this.targetHostName = '',
    this.isConnected = false,
    this.packetSequence = 1,
    this.sessionId = 0x55aa1234,
    this.clientSystemIndex = 0,
    required this.lastPacketReceived,
    required this.lastKeepAliveSent,
  });

  String get displayName =>
      targetHostName.isNotEmpty ? targetHostName : address.address;
}

class NativeUdpClient {
  static const int defaultPort = 31234;
  static const int _headerSize = 0x8c;
  static const int _inputHeaderSize = 96; // 0x60 para paquetes Tipo 11

  final _stateController = StreamController<DirectorState>.broadcast();
  final _linkController = StreamController<LinkState>.broadcast();
  final _logController = StreamController<NativeLogEntry>.broadcast();
  final _discoveredController = StreamController<DiscoveredDevice>.broadcast();
  final _random = Random.secure();

  RawDatagramSocket? _socket;
  Timer? _keepAliveTimer;
  Timer? _watchdogTimer;
  Timer? _mouseTimer;
  Timer? _incomingMouseLogTimer;
  Offset _pendingDelta = Offset.zero;

  // Mapa de sesiones múltiples (permite 3 o más dispositivos simultáneos)
  final Map<String, DeviceSession> _sessions = {};
  final Set<String> _allowedIncomingHosts = {};
  String? _focusedSessionId;
  bool _mirrorMode = false;

  // Mapa de dispositivos descubiertos automáticamente en la LAN
  final Map<String, DiscoveredDevice> _discoveredDevices = {};

  InternetAddress? _local;
  String _clientName = 'TABLET-ID';
  String _targetHostName = '';
  int _packetsSent = 0;
  int _packetsReceived = 0;
  int _keepAliveSeconds = 2;
  DateTime? _lastEdgeTransitionTime;

  late final Uint8List _guid;
  bool _receiverMode = false;
  DirectorState _state = DirectorState.initial();

  Stream<DirectorState> get stateStream => _stateController.stream;
  Stream<LinkState> get linkStream => _linkController.stream;
  Stream<NativeLogEntry> get logStream => _logController.stream;
  Stream<DiscoveredDevice> get discoveredStream =>
      _discoveredController.stream;

  bool get connected => _sessions.values.any((s) => s.isConnected);
  int get connectedCount =>
      _sessions.values.where((s) => s.isConnected).length;
  List<DeviceSession> get activeSessions =>
      List.unmodifiable(_sessions.values);
  List<DiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices.values);

  int get packetsSent => _packetsSent;
  int get packetsReceived => _packetsReceived;
  String get clientName => _clientName;
  String get targetHostName => _targetHostName;
  int get port => defaultPort;
  int get localPort => _socket?.port ?? defaultPort;
  bool get isMirrored => _mirrorMode;

  String? get focusedSessionId => _focusedSessionId;
  DeviceSession? get focusedSession =>
      _focusedSessionId != null ? _sessions[_focusedSessionId] : null;

  String get currentHost {
    final focused = focusedSession;
    if (focused != null) return focused.address.address;
    if (_sessions.isNotEmpty) return _sessions.values.first.address.address;
    return '';
  }

  /// GUID registrado del cliente en Input Director
  static final Uint8List defaultClientGuid = Uint8List.fromList([
    0x54,
    0x5e,
    0xd4,
    0xfa,
    0x1b,
    0x28,
    0x43,
    0x4f,
    0xa5,
    0xad,
    0x2b,
    0xd6,
    0xc5,
    0xc0,
    0xc1,
    0x85,
  ]);

  int get sessionId => focusedSession?.sessionId ?? 0x55aa1234;
  int get clientSystemIndex => focusedSession?.clientSystemIndex ?? 0;

  NativeUdpClient({Uint8List? customGuid}) {
    if (customGuid != null && customGuid.length == 16) {
      _guid = Uint8List.fromList(customGuid);
    } else {
      _guid = Uint8List.fromList(defaultClientGuid);
    }
  }

  void setClientName(String name) {
    _clientName = name;
  }

  /// Equipos vinculados por el usuario que pueden dirigir esta tablet.
  void setAllowedIncomingHosts(Iterable<String> hosts) {
    _allowedIncomingHosts
      ..clear()
      ..addAll(hosts.where((host) => host.isNotEmpty));
  }

  void setMirrorMode(bool enabled) {
    _mirrorMode = enabled;
    _updateOverallState();
  }

  void switchActiveFocus(String? sessionId) {
    _focusedSessionId = sessionId;
    _mirrorMode = false;
    _updateOverallState();
    if (sessionId != null && _sessions.containsKey(sessionId)) {
      final s = _sessions[sessionId]!;
      _log(NativeLogLevel.info,
          'Foco de control cambiado a "${s.displayName}" (${s.address.address}:${s.port}).');
    }
  }

  void _closeSocket() {
    try {
      _socket?.close();
    } catch (_) {}
    _socket = null;
  }

  Future<void> reopenSocketIfNeeded() async {
    _closeSocket();
    await _ensureSocket();
  }

  Future<void> _ensureSocket() async {
    if (_socket != null) return;
    _local ??= await _findDefaultLocalAddress();

    // Reintentar bind en defaultPort (31234) hasta 3 veces con reuseAddress: true (y reusePort en Android/Linux)
    // para evitar caer innecesariamente en un puerto dinámico efímero en reaperturas rápidas de la app.
    final canReusePort = !Platform.isWindows;
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          defaultPort,
          reuseAddress: true,
          reusePort: canReusePort,
        );
        break;
      } catch (e) {
        if (attempt < 2) {
          await Future.delayed(const Duration(milliseconds: 60));
        } else {
          _log(NativeLogLevel.warning,
              'Puerto $defaultPort ocupado ($e). Abriendo en puerto dinámico.');
          try {
            _socket = await RawDatagramSocket.bind(
              InternetAddress.anyIPv4,
              0,
            );
          } catch (bindErr) {
            _log(NativeLogLevel.error, 'No se pudo vincular socket UDP: $bindErr');
            return;
          }
        }
      }
    }

    if (_socket == null) return;

    try {
      _socket!.broadcastEnabled = true;
    } catch (e) {
      _log(NativeLogLevel.warning, 'No se pudo activar broadcast en socket: $e');
    }

    _log(NativeLogLevel.success,
        'Socket UDP nativo activo en ${_socket!.address.address}:${_socket!.port}');
    _socket!.listen(
      _onSocket,
      onError: (Object e) {
        _log(NativeLogLevel.error, 'Error de socket UDP: $e');
        _closeSocket();
      },
      onDone: () {
        _log(NativeLogLevel.warning, 'Socket UDP cerrado.');
        _closeSocket();
      },
    );

    _startTimers();
  }

  void _startTimers() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = Timer.periodic(
      Duration(seconds: _keepAliveSeconds),
      (_) => _sendAllKeepAlives(),
    );

    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(
      const Duration(milliseconds: 1500),
      (_) => _checkHeartbeatWatchdog(),
    );
  }

  /// Watchdog de desconexión: detecta pérdidas de conexión inesperadas sin provocar falsos positivos
  void _checkHeartbeatWatchdog() {
    final now = DateTime.now();
    // Input Director nativo maneja tolerancias de 25-30s para evitar desconexiones accidentales
    const connectedTimeout = Duration(seconds: 25);
    const connectingTimeout = Duration(seconds: 40);

    bool stateChanged = false;
    for (final session in _sessions.values) {
      final silence = now.difference(session.lastPacketReceived);
      if (session.isConnected) {
        if (silence > connectedTimeout) {
          session.isConnected = false;
          stateChanged = true;
          _log(
            NativeLogLevel.warning,
            'Conexión perdida con ${session.displayName} (${session.address.address}) por tiempo de espera (${silence.inSeconds}s sin respuesta). Reintentando handshake...',
          );
          _sendHandshakeTo(session);
          _sendPingTo(session);
        }
      } else {
        // En espera de confirmación / autorización en el equipo remoto
        if (silence > connectingTimeout) {
          _log(
            NativeLogLevel.warning,
            'Esperando autorización de ${session.displayName} (${session.address.address}). Comprueba si aparece el diálogo "Grant Access" en la pantalla del PC.',
          );
          _sendHandshakeTo(session);
          _sendPingTo(session);
          _sendType5Authorization(session);
          session.lastPacketReceived = now; // Renovar para no repetir el aviso cada 1.5s
        }
      }
    }

    if (stateChanged) {
      _cleanUpCursorIfNoActiveRemoteDirecting();
      _updateOverallState();
    }
  }

  void _cleanUpCursorIfNoActiveRemoteDirecting() {
    // Si ningún Director está conectado o enviando eventos, limpiamos el cursor remoto inmediatamente
    if (!connected || !_receiverMode) {
      unawaited(AndroidVirtualDisplayService().hideCursor());
      unawaited(AndroidVirtualDisplayService().stopOverlayService());
    }
  }

  Future<InternetAddress?> _findDefaultLocalAddress() async {
    try {
      final interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      final all = interfaces
          .expand((i) => i.addresses)
          .where((a) =>
              !a.isLoopback &&
              a.rawAddress.length == 4 &&
              a.rawAddress[0] != 0 &&
              a.rawAddress[0] != 127)
          .toList();
      return all.isNotEmpty ? all.first : null;
    } catch (_) {
      return null;
    }
  }

  Future<InternetAddress> _chooseLocalAddress(InternetAddress target) async {
    final targetBytes = target.rawAddress;
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    final all = interfaces
        .expand((i) => i.addresses)
        .where((a) =>
            !a.isLoopback &&
            a.rawAddress.length == 4 &&
            a.rawAddress[0] != 0 &&
            a.rawAddress[0] != 127)
        .toList();
    for (final address in all) {
      final b = address.rawAddress;
      if (b.length == 4 &&
          b[0] == targetBytes[0] &&
          b[1] == targetBytes[1] &&
          b[2] == targetBytes[2]) {
        return address;
      }
    }
    if (all.isNotEmpty) return all.first;
    return InternetAddress('127.0.0.1');
  }

  /// Inicia el servidor cliente en segundo plano para responder a descubrimientos de red
  /// (Tipo 40 -> 41) y comprobaciones de Input Director (Tipo 42 -> 43).
  Future<void> startServer({String clientName = 'TABLET-ID'}) async {
    _clientName = clientName;
    _receiverMode = true;
    await _ensureSocket();
  }

  /// Conecta a un dispositivo por host/IP sin desconectar otros equipos ya vinculados
  Future<void> connect(
    String host, {
    int port = defaultPort,
    String clientName = 'TABLET-ID',
    String targetHostName = '',
  }) async {
    _clientName = clientName;
    _targetHostName = targetHostName;
    await connectDevice(
      host,
      port: port,
      clientName: clientName,
      targetHostName: targetHostName,
      setFocus: true,
    );
  }

  /// Conecta a un equipo específico manteniendo las conexiones existentes (permite 3+ equipos)
  Future<bool> connectDevice(
    String host, {
    int port = defaultPort,
    String clientName = 'TABLET-ID',
    String targetHostName = '',
    bool setFocus = true,
  }) async {
    await _ensureSocket();
    _linkController.add(LinkState.connecting);

    try {
      final addresses =
          await InternetAddress.lookup(host, type: InternetAddressType.IPv4);
      if (addresses.isEmpty) {
        throw const SocketException('No se encontró dirección IPv4 para el equipo');
      }
      final targetAddr = addresses.first;
      _allowedIncomingHosts.add(targetAddr.address);
      final sessionIdKey = '${targetAddr.address}:$port';

      _local = await _chooseLocalAddress(targetAddr);

      var session = _sessions[sessionIdKey];
      if (session == null) {
        session = DeviceSession(
          id: sessionIdKey,
          address: targetAddr,
          port: port,
          clientName: clientName,
          targetHostName: targetHostName,
          packetSequence: _random.nextInt(0x3fffffff) + 1,
          lastPacketReceived: DateTime.now(),
          lastKeepAliveSent: DateTime.now(),
        );
        _sessions[sessionIdKey] = session;
      }

      if (setFocus || _focusedSessionId == null) {
        _focusedSessionId = sessionIdKey;
      }

      _log(NativeLogLevel.info,
          'Iniciando enlace UDP hacia ${session.displayName} (${targetAddr.address}:$port)...');

      // 1. Envío de solicitud de autorización Tipo 5 (hace que Input Director en el PC abra el diálogo "Grant Access")
      _sendType5Authorization(session);

      // 2. Envío de ping de comprobación Tipo 42 (el PC responde con Tipo 43 confirmando enlace)
      _sendPingTo(session);

      // 3. Envío de saludo complementario Tipo 3 y confirmación Tipo 20
      _sendHandshakeTo(session);
      _sendSessionConfirmationTo(session);

      _log(NativeLogLevel.info,
          'Solicitud enviada a ${session.displayName}. Si es la primera vez que vinculas este equipo, pulsa "Sí" en el diálogo "Grant Access" de tu PC.');

      // Reintentos automáticos escalonados para tolerar pérdida de paquetes UDP iniciales
      Timer(const Duration(milliseconds: 400), () {
        if (_sessions.containsKey(sessionIdKey) && !_sessions[sessionIdKey]!.isConnected) {
          _sendType5Authorization(session!);
          _sendPingTo(session);
          _sendHandshakeTo(session);
        }
      });
      Timer(const Duration(milliseconds: 1000), () {
        if (_sessions.containsKey(sessionIdKey) && !_sessions[sessionIdKey]!.isConnected) {
          _sendType5Authorization(session!);
          _sendPingTo(session);
          _sendHandshakeTo(session);
        }
      });
      Timer(const Duration(milliseconds: 2000), () {
        if (_sessions.containsKey(sessionIdKey) && !_sessions[sessionIdKey]!.isConnected) {
          _sendType5Authorization(session!);
          _sendPingTo(session);
          _sendHandshakeTo(session);
        }
      });

      _updateOverallState();
      return true;
    } catch (e) {
      _log(NativeLogLevel.error, 'Error al conectar a $host:$port: $e');
      _updateOverallState();
      return false;
    }
  }

  /// Desconecta un dispositivo específico sin afectar a los demás
  Future<void> disconnectDevice(String host, {int port = defaultPort}) async {
    final key = '$host:$port';
    final session = _sessions.remove(key);
    if (session != null) {
      _log(NativeLogLevel.info,
          'Desconectado de ${session.displayName} ($host:$port).');
    }

    if (_focusedSessionId == key) {
      _focusedSessionId = _sessions.isNotEmpty ? _sessions.keys.first : null;
    }

    if (_sessions.isEmpty) {
      _cleanUpCursorIfNoActiveRemoteDirecting();
    }
    _updateOverallState();
  }

  /// Cierra todas las sesiones y limpia sockets y cursores
  Future<void> disconnect() async {
    _sessions.clear();
    _focusedSessionId = null;
    _keepAliveTimer?.cancel();
    _watchdogTimer?.cancel();
    _mouseTimer?.cancel();
    _incomingMouseLogTimer?.cancel();

    _socket?.close();
    _socket = null;
    _receiverMode = false;

    // Limpieza total del cursor en Android (evita cursores congelados)
    unawaited(AndroidVirtualDisplayService().hideCursor());
    unawaited(AndroidVirtualDisplayService().stopOverlayService());

    _linkController.add(LinkState.disconnected);
    _state = _state.copyWith(
      isConnected: false,
      statusMessage: 'Desconectado',
    );
    _stateController.add(_state);
    _log(NativeLogLevel.info, 'Sesiones UDP finalizadas y cursor limpiado.');
  }

  void _updateOverallState() {
    final connectedSessions = _sessions.values.where((s) => s.isConnected).toList();
    final isAnyConnected = connectedSessions.isNotEmpty;
    final focused = focusedSession;

    String statusMsg;
    if (_mirrorMode && connectedSessions.length > 1) {
      statusMsg =
          'Modo Espejo activo (${connectedSessions.length} equipos conectados)';
    } else if (focused != null && focused.isConnected) {
      statusMsg =
          'Conectado a ${focused.displayName} (${focused.address.address}:${focused.port})';
    } else if (isAnyConnected) {
      statusMsg =
          '${connectedSessions.length} equipo(s) conectado(s)';
    } else if (_sessions.isNotEmpty) {
      statusMsg = 'Conectando con ${_sessions.values.first.displayName}…';
    } else {
      statusMsg = 'Desconectado';
    }

    _state = _state.copyWith(
      isConnected: isAnyConnected,
      hostName: focused?.displayName ?? (isAnyConnected ? 'Multidispositivo' : ''),
      focusLocation: _mirrorMode ? 'MIRRORED' : (focused?.displayName ?? 'LOCAL'),
      isMirrored: _mirrorMode,
      statusMessage: statusMsg,
    );
    _stateController.add(_state);
    _linkController.add(isAnyConnected
        ? LinkState.connected
        : (_sessions.isNotEmpty ? LinkState.connecting : LinkState.disconnected));
  }

  /// =========================================================================
  /// DESCUBRIMIENTO AUTOMÁTICO EN LA RED (Tipo 40 / Tipo 41)
  /// =========================================================================

  Uint8List _buildScanPacket() {
    final nameUnits = _clientName.codeUnits;
    final payloadLength = (nameUnits.length + 1) * 2;
    final totalLength = _headerSize + payloadLength;
    final packet = Uint8List(totalLength);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 40, Endian.little); // Tipo 40 (0x28) - Scan Network Broadcast
    bd.setUint32(0x18, totalLength, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    packet.setAll(0x20, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x40, 0, Endian.little); // Personal Non-Commercial
    bd.setUint32(0x44, 0, Endian.little);
    bd.setUint32(0x48, 0, Endian.little);

    for (var i = 0; i < nameUnits.length; i++) {
      bd.setUint16(_headerSize + i * 2, nameUnits[i], Endian.little);
    }
    bd.setUint16(_headerSize + nameUnits.length * 2, 0, Endian.little);
    return packet;
  }

  /// Emite paquetes de escaneo UDP (Tipo 40) en broadcast global y por subred
  Future<void> scanNetwork() async {
    await _ensureSocket();
    _log(NativeLogLevel.info,
        'Iniciando descubrimiento automático de equipos en la red local (Tipo 40 UDP)...');

    try {
      final packet = _buildScanPacket();

      // 1. Envío a broadcast general 255.255.255.255
      try {
        _socket!.send(packet, InternetAddress('255.255.255.255'), defaultPort);
        _packetsSent++;
      } catch (e) {
        _log(NativeLogLevel.warning, 'Broadcast 255.255.255.255 falló: $e');
      }

      // 2. Envío a broadcast específico de cada interfaz IPv4 activa
      final interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (addr.isLoopback) continue;
          final bytes = addr.rawAddress;
          if (bytes.length == 4 && bytes[0] != 0 && bytes[0] != 127) {
            final bcastStr = '${bytes[0]}.${bytes[1]}.${bytes[2]}.255';
            try {
              final bcastAddr = InternetAddress(bcastStr);
              _socket!.send(packet, bcastAddr, defaultPort);
              _packetsSent++;
            } catch (_) {}
          }
        }
      }

      // 3. Subnet sweep rápido con Tipo 40 (Scan) y Tipo 42 (Ping) a toda la subred
      await probeSubnet(scanPacket: packet);
    } catch (e) {
      _log(NativeLogLevel.error, 'Error durante escaneo de red: $e');
    }
  }

  /// Escanea los hosts más probables de la subred local mediante Tipo 40 (Scan) y Tipo 42 (Ping)
  Future<void> probeSubnet({Uint8List? scanPacket}) async {
    if (_socket == null || _local == null) return;
    final localBytes = _local!.rawAddress;
    if (localBytes.length != 4 || localBytes[0] == 0 || localBytes[0] == 127) {
      return;
    }

    final prefix = '${localBytes[0]}.${localBytes[1]}.${localBytes[2]}';
    final myLastOctet = localBytes[3];

    final packetToSend = scanPacket ?? _buildScanPacket();

    // Paquete ligero de Ping Tipo 42
    final pingPacket = Uint8List(_headerSize);
    final bd = ByteData.sublistView(pingPacket);
    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 42, Endian.little); // Tipo 42: Ping
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, 0x1000, Endian.little);
    pingPacket.setAll(0x20, _guid);
    pingPacket.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x40, 0, Endian.little);

    // Barrido en lotes pequeños para no saturar socket
    for (int octet = 1; octet <= 254; octet++) {
      if (octet == myLastOctet) continue;
      final targetStr = '$prefix.$octet';
      try {
        final target = InternetAddress(targetStr);
        _socket?.send(packetToSend, target, defaultPort);
        _socket?.send(pingPacket, target, defaultPort);
      } catch (_) {}
      if (octet % 30 == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    }
  }

  /// Procesa datagramas entrantes desde la red
  void _onSocket(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    Datagram? datagram;
    while ((datagram = _socket?.receive()) != null) {
      _packetsReceived++;
      final data = datagram!.data;
      if (!_validHeader(data)) {
        continue;
      }

      final senderAddress = datagram.address;
      final senderPort = datagram.port;
      final bd = ByteData.sublistView(data);
      final type = bd.getUint32(0x14, Endian.little);
      final headerPort = data.length >= 0x38 ? bd.getUint32(0x34, Endian.little) : 0;
      final servicePort = (headerPort > 0 && headerPort <= 65535) ? headerPort : defaultPort;
      final sessionKey = '${senderAddress.address}:$servicePort';

      // Buscar sesión activa:
      // El cliente pudo conectarse usando el puerto de servicio (31234) o la IP del equipo.
      // Los datagramas entrantes pueden provenir del puerto efímero del SO del PC o del puerto 31234.
      final session = _sessions[sessionKey] ??
          _sessions['${senderAddress.address}:$defaultPort'] ??
          _sessions['${senderAddress.address}:$senderPort'] ??
          _sessions.values.cast<DeviceSession?>().firstWhere(
            (s) => s?.address.address == senderAddress.address,
            orElse: () => null,
          );
      // Registro automático en la lista de equipos descubiertos en la LAN
      _registerDiscoveredFromPacket(data, senderAddress, senderPort, type);

      // 0. Tipo 26 (0x1a) y Tipo 28 (0x1c): Consulta de disponibilidad (Director -> Cliente)
      if (type == 26 || type == 28) {
        final cookie = bd.getUint32(0x1c, Endian.little);
        _sendAvailabilityResponse(senderAddress, senderPort, cookie);
        continue;
      }

      // 0b. Tipo 18 (0x12): Notificación de preparación de transición del Director
      if (type == 18) {
        if (_trustedControlSource(session, data)) {
          unawaited(_activateRemoteInput());
        }
        continue;
      }

      // 1. Tipo 3: Handshake Request del Director hacia el Cliente
      if (type == 3) {
        if (!_allowedIncomingHosts.contains(senderAddress.address)) continue;
        final cookie = bd.getUint32(0x1c, Endian.little);
        final directorGuid = Uint8List.fromList(data.sublist(0x20, 0x30));
        if (directorGuid.every((byte) => byte == 0)) continue;

        var s = session ?? _sessions[sessionKey];
        if (s == null) {
          s = DeviceSession(
            id: sessionKey,
            address: senderAddress,
            port: servicePort,
            clientName: _clientName,
            targetHostName: _extractHostname(data),
            isConnected: true,
            lastPacketReceived: DateTime.now(),
            lastKeepAliveSent: DateTime.now(),
          );
          _sessions[sessionKey] = s;
        } else {
          s.isConnected = true;
          s.lastPacketReceived = DateTime.now();
        }
        s.peerGuid = directorGuid;

        _sendHandshakeResponse(senderAddress, senderPort, cookie);
        if (_receiverMode) {
          unawaited(_activateRemoteInput());
        }
        _updateOverallState();
        _log(NativeLogLevel.success,
            'Handshake recibido del Director ${senderAddress.address}:$senderPort.');
        continue;
      }

      // 2. Tipo 40 (0x28): Escaneo de red para sistemas candidatos (Director -> Broadcast)
      if (type == 40) {
        _log(NativeLogLevel.info,
            'Escaneo de red (Tipo 40) detectado desde ${senderAddress.address}:$senderPort.');
        _sendScanResponse(senderAddress, senderPort);
        continue;
      }

      // 2b. Tipo 41 (0x29): Anuncio de candidato descubierto (Respuesta a Tipo 40)
      if (type == 41) {
        continue;
      }

      // 2c. Tipo 42 (0x2a): Ping de disponibilidad (Director -> Cliente)
      if (type == 42) {
        final cookie = bd.getUint32(0x1c, Endian.little);
        _sendPingResponse(senderAddress, senderPort, cookie);
        continue;
      }

      // 2d. Tipo 43 (0x2b): Respuesta a Ping (Cliente -> Director OK)
      if (type == 43) {
        final targetSession = session ??
            _sessions.values.cast<DeviceSession?>().firstWhere(
                  (s) => s?.address.address == senderAddress.address,
                  orElse: () => null,
                );
        if (targetSession != null) {
          final wasConnected = targetSession.isConnected;
          targetSession.isConnected = true;
          targetSession.lastPacketReceived = DateTime.now();
          _updateOverallState();
          if (!wasConnected) {
            _log(NativeLogLevel.success,
                '¡Enlace confirmado con ${targetSession.displayName} (${senderAddress.address}:$senderPort)! Equipo en línea y listo para recibir control.');
          }
        }
        continue;
      }

      // 3. Tipo 5: Transición de foco (Director pasa el control a esta tablet)
      if (type == 5) {
        if (!_trustedControlSource(session, data)) continue;
        if (_lastEdgeTransitionTime != null &&
            DateTime.now().difference(_lastEdgeTransitionTime!).inMilliseconds < 3000) {
          continue;
        }
        final transitionSessionId = bd.getUint32(0x1c, Endian.little);
        if (session != null) {
          session.sessionId = transitionSessionId;
          session.isConnected = true;
          session.lastPacketReceived = DateTime.now();
        }
        _focusedSessionId = session!.id;
        _log(NativeLogLevel.success,
            '¡Foco recibido del Director ${senderAddress.address}! Sesión 0x${transitionSessionId.toRadixString(16)}.');
        if (_receiverMode) {
          unawaited(_activateRemoteInput());
        }
        _updateOverallState();
        continue;
      }

      // 4. Tipo 2 ó Tipo 11: Eventos de Entrada (Ratón / Teclado) del Director hacia la tablet
      if (type == 2 || type == 11) {
        if (!_trustedControlSource(session, data)) {
          // Si el modo receptor no está habilitado, no inyectamos eventos locales
          continue;
        }

        if (_lastEdgeTransitionTime != null &&
            DateTime.now().difference(_lastEdgeTransitionTime!).inMilliseconds < 3000) {
          continue;
        }

        final payloadOffset = (type == 11) ? 96 : _headerSize;
        final numEvents = (data.length >= 0x48)
            ? bd.getUint32(0x44, Endian.little).clamp(1, 64)
            : 1;

        for (var i = 0; i < numEvents; i++) {
          final offset = payloadOffset + (i * 28);
          if (data.length < offset + 28) break;
          final pbd = ByteData.sublistView(data, offset, offset + 28);
          final eventKind = pbd.getUint32(0, Endian.little);
          if (eventKind == 0) {
            // Movimiento / clics de ratón
            final dx = pbd.getInt32(4, Endian.little);
            final dy = pbd.getInt32(8, Endian.little);
            final mouseData = pbd.getInt32(12, Endian.little);
            final flags = pbd.getUint32(16, Endian.little);

            if ((flags & 0x0001) != 0 && (dx != 0 || dy != 0)) {
              AndroidVirtualDisplayService()
                  .updateMousePosition(dx.toDouble(), dy.toDouble());
            }
            if ((flags & 0x0002) != 0) {
              AndroidVirtualDisplayService().mouseClick(isRightClick: false);
            }
            if ((flags & 0x0008) != 0) {
              AndroidVirtualDisplayService().mouseClick(isRightClick: true);
            }
            if ((flags & 0x0800) != 0 && mouseData != 0) {
              AndroidVirtualDisplayService()
                  .mouseScroll(0, (mouseData / 120.0) * 180.0);
            }
          } else if (eventKind == 1) {
            // Teclado
            final flags = pbd.getUint32(8, Endian.little);
            if ((flags & 0x0004) != 0 && (flags & 0x0002) == 0) {
              final charCode = pbd.getUint16(6, Endian.little);
              if (charCode > 0) {
                AndroidVirtualDisplayService()
                    .injectText(String.fromCharCode(charCode));
              }
            } else {
              final virtualKey = pbd.getUint16(4, Endian.little);
              final scanCode = pbd.getUint16(6, Endian.little);
              final keyUp = (flags & 0x0002) != 0;
              AndroidVirtualDisplayService().injectVirtualKey(
                virtualKey,
                scanCode: scanCode,
                keyUp: keyUp,
              );
            }
          }
        }
        continue;
      }

      // 5. Tipo 20: Confirmación de sesión periódica del Director
      if (type == 20) {
        if (session != null) {
          session.lastPacketReceived = DateTime.now();
          if (!session.isConnected) {
            session.isConnected = true;
            _updateOverallState();
          }
        }
        continue;
      }

      // 6. Tipo 4: Saludo de respuesta del Director
      if (type == 4) {
        final targetSession = session ??
            _sessions.values.cast<DeviceSession?>().firstWhere(
                  (s) => s?.address.address == senderAddress.address,
                  orElse: () => null,
                );
        if (targetSession != null) {
          final wasConnected = targetSession.isConnected;
          targetSession.isConnected = true;
          targetSession.lastPacketReceived = DateTime.now();
          _sendSessionConfirmationTo(targetSession);
          _updateOverallState();
          if (!wasConnected) {
            _log(NativeLogLevel.success,
                'Saludo tipo 4 recibido de ${targetSession.displayName}. Enlace establecido.');
          }
        }
        continue;
      }
    }
  }

  void _registerDiscoveredFromPacket(
    Uint8List data,
    InternetAddress addr,
    int port,
    int type,
  ) {
    // Evitar registrarse a sí mismo (tablet) o direcciones inválidas
    if (addr.address == '0.0.0.0') return;
    if (_local != null && addr.address == _local!.address) return;

    final bd = ByteData.sublistView(data);
    final headerPort = data.length >= 0x38 ? bd.getUint32(0x34, Endian.little) : 0;
    final servicePort = (headerPort > 0 && headerPort <= 65535) ? headerPort : defaultPort;

    final name = _extractHostname(data);
    if (name.isNotEmpty && name == _clientName) return;
    final current = _discoveredDevices[addr.address];
    final resolvedName = name.isNotEmpty
        ? name
        : (current?.name.isNotEmpty == true ? current!.name : 'Input Director (${addr.address})');

    final isPaired = _sessions.containsKey('${addr.address}:$servicePort') ||
        _sessions.containsKey('${addr.address}:$defaultPort') ||
        _sessions.values.any((s) => s.address.address == addr.address);

    final isNew = !_discoveredDevices.containsKey(addr.address);
    final dev = DiscoveredDevice(
      host: addr.address,
      port: servicePort, // Siempre asignar el puerto 31234 para conexiones normales
      name: resolvedName,
      lastSeen: DateTime.now(),
      isPaired: isPaired,
    );
    _discoveredDevices[addr.address] = dev;
    if (!_discoveredController.isClosed) {
      _discoveredController.add(dev);
    }
    if (isNew) {
      _log(NativeLogLevel.success,
          'Dispositivo Input Director detectado automáticamente: $resolvedName (${addr.address}:$servicePort)');
    }
  }

  String _extractHostname(Uint8List data) {
    if (data.length <= _headerSize) return '';
    final tailLength = data.length - _headerSize;
    return _readUtf16(data, _headerSize, tailLength).trim();
  }

  String _readUtf16(Uint8List data, int offset, int maxLength) {
    final buffer = StringBuffer();
    final bd = ByteData.sublistView(data);
    final limit = min(offset + maxLength, data.length - 1);
    for (int i = offset; i < limit; i += 2) {
      final code = bd.getUint16(i, Endian.little);
      if (code == 0) break;
      buffer.writeCharCode(code);
    }
    return buffer.toString();
  }

  void _sendScanResponse(InternetAddress remoteAddress, int remotePort) {
    if (_socket == null) return;
    final nameUnits = _clientName.codeUnits;
    final payloadLength = (nameUnits.length + 1) * 2;
    final totalLength = _headerSize + payloadLength;
    final packet = Uint8List(totalLength);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 41, Endian.little); // Tipo 41 (0x29) - Candidate Announcement
    bd.setUint32(0x18, totalLength, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    packet.setAll(0x20, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, 0, Endian.little);
    bd.setUint32(0x48, 0, Endian.little);

    for (var i = 0; i < nameUnits.length; i++) {
      bd.setUint16(_headerSize + i * 2, nameUnits[i], Endian.little);
    }
    bd.setUint16(_headerSize + nameUnits.length * 2, 0, Endian.little);

    _socket!.send(packet, remoteAddress, remotePort);
    _packetsSent++;
  }

  void _sendPingResponse(
    InternetAddress remoteAddress,
    int remotePort,
    int cookie,
  ) {
    if (_socket == null) return;
    final packet = Uint8List(_headerSize);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 43, Endian.little); // Tipo 43 (0x2b) - Ping Response OK
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    packet.setAll(0x20, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little);
    bd.setUint32(0x48, 1, Endian.little);

    _socket!.send(packet, remoteAddress, remotePort);
    _packetsSent++;
  }

  void _sendAvailabilityResponse(
    InternetAddress remoteAddress,
    int remotePort,
    int cookie,
  ) {
    if (_socket == null) return;
    final packet = Uint8List(_headerSize);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 27, Endian.little);
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    packet.setRange(0x20, 0x30, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little);
    bd.setUint32(0x48, 0, Endian.little);
    bd.setUint32(0x4c, 0, Endian.little);

    _socket!.send(packet, remoteAddress, remotePort);
    if (remotePort != defaultPort) {
      _socket!.send(packet, remoteAddress, defaultPort);
    }
    _packetsSent++;
  }

  void _sendHandshakeResponse(
    InternetAddress remoteAddress,
    int remotePort,
    int cookie,
  ) {
    if (_socket == null) return;
    final packet = Uint8List(_headerSize);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 4, Endian.little); // Tipo 4 - Handshake Response
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    packet.setRange(0x20, 0x30, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little);
    bd.setUint32(0x48, 0, Endian.little);
    bd.setUint32(0x4c, 0, Endian.little);

    _socket!.send(packet, remoteAddress, remotePort);
    if (remotePort != defaultPort) {
      _socket!.send(packet, remoteAddress, defaultPort);
    }
    _packetsSent++;
  }

  bool _validHeader(Uint8List data) {
    if (data.length < _inputHeaderSize) return false;
    final bd = ByteData.sublistView(data);
    final type = bd.getUint32(0x14, Endian.little);
    final expectedHeader = type == 11 ? _inputHeaderSize : _headerSize;
    if (data.length < expectedHeader ||
        bd.getUint32(0x0c, Endian.little) != expectedHeader ||
        bd.getUint32(0x18, Endian.little) != data.length) {
      return false;
    }
    return bd.getUint32(0, Endian.little) == 0x12217 &&
        bd.getUint32(4, Endian.little) == 0xd43b8f03 &&
        bd.getUint32(8, Endian.little) == 0x12217 &&
        bd.getUint32(0x10, Endian.little) == 0x1b;
  }

  bool _trustedControlSource(DeviceSession? session, Uint8List data) {
    if (!_receiverMode || session == null || !session.isConnected ||
        !_allowedIncomingHosts.contains(session.address.address) ||
        session.peerGuid == null) {
      return false;
    }
    for (var i = 0; i < 16; i++) {
      if (data[0x20 + i] != session.peerGuid![i]) return false;
    }
    return true;
  }

  /// Envía solicitud de autorización Tipo 5 (Director System Authorization).
  /// Reconstruido a partir de FUN_14004d080 de InputDirector.exe:
  /// Escribe el nombre del cliente en UTF-16LE null-terminated directamente en el offset 140 (0x8c).
  /// Al recibir este paquete, el equipo remoto (FUN_140091930 -> FUN_1400817c0)
  /// despliega la ventana emergente de permisos "Grant Access":
  /// "Add the Director system %s to the authorised list of systems that may control this computer?"
  void _sendType5Authorization(DeviceSession session) {
    if (_socket == null) return;
    final nameUnits = session.clientName.codeUnits;
    final payloadLength = (nameUnits.length + 1) * 2;
    final totalLength = _headerSize + payloadLength;
    final packet = Uint8List(totalLength);
    final bd = ByteData.sublistView(packet);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little); // 140 (0x8c)
    bd.setUint32(0x10, 0x1b, Endian.little); // Versión 27 (0x1b)
    bd.setUint32(0x14, 5, Endian.little); // Tipo 5: Director System Authorization
    bd.setUint32(0x18, totalLength, Endian.little);
    bd.setUint32(0x1c, session.packetSequence++, Endian.little);
    packet.setAll(0x20, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little); // Sin cifrado
    // Offset 0x40 en Input Director es el tipo de licencia (FUN_140013840 / FUN_140050e00):
    // 0 = Personal Non-Commercial, 1 = Commercial, 2 = Evaluation.
    // Usar 0 garantiza compatibilidad total y evita el error "Incompatible Input Director Licenses".
    bd.setUint32(0x40, 0, Endian.little);
    packet.setAll(0x58, session.address.rawAddress);
    bd.setUint32(0x5c, session.port, Endian.little);

    // Escribir el nombre del cliente en UTF-16LE null-terminated a partir del byte 140
    for (var i = 0; i < nameUnits.length; i++) {
      bd.setUint16(_headerSize + (i * 2), nameUnits[i], Endian.little);
    }
    bd.setUint16(_headerSize + (nameUnits.length * 2), 0, Endian.little);

    _sendTo(packet, session.address, session.port);
  }

  /// Envía un ping de disponibilidad Tipo 42 hacia el equipo remoto.
  /// En Input Director nativo (FUN_14004b8c0), Tipo 42 comprueba si el equipo remoto está activo.
  /// El equipo remoto responde con Tipo 43 (Pong / Disponibilidad OK), garantizando bidireccionalidad.
  void _sendPingTo(DeviceSession session) {
    if (_socket == null) return;
    final pingPacket = Uint8List(_headerSize);
    final bd = ByteData.sublistView(pingPacket);

      bd.setUint32(0x00, 0x12217, Endian.little);
      bd.setUint32(0x04, 0xd43b8f03, Endian.little);
      bd.setUint32(0x08, 0x12217, Endian.little);
      bd.setUint32(0x0c, _headerSize, Endian.little);
      bd.setUint32(0x10, 0x1b, Endian.little);
      bd.setUint32(0x14, 42, Endian.little); // Tipo 42: Ping
      bd.setUint32(0x18, _headerSize, Endian.little);
      bd.setUint32(0x1c, session.packetSequence++, Endian.little);
      pingPacket.setAll(0x20, _guid);
      if (_local != null) {
        pingPacket.setAll(0x30, _local!.rawAddress);
      }
      bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
      bd.setUint32(0x38, _headerSize, Endian.little);
      bd.setUint32(0x3c, 0, Endian.little);
      bd.setUint32(0x40, 0, Endian.little); // 0 = Personal Non-Commercial
      pingPacket.setAll(0x58, session.address.rawAddress);
      bd.setUint32(0x5c, session.port, Endian.little);

    _sendTo(pingPacket, session.address, session.port);
  }

  void _sendHandshakeTo(DeviceSession session) {
    final data = base64Decode(
      'FyIBAAOPO9QXIgEAjAAAABsAAAADAAAAFwEAAGG7AAD3RtfnZvqnQqPGNezTzG12CgAACQJ6AACMAAAAAAAAAAAAAAAAAP//AQAFAAAAAAAQAAAAAAAAAAoAAKsCegAAAgAAAAAAAAAAAAAAAAAAAAoAAAAAAOgDgAAAAAAAAAAAAAAAAAAAAAAAAAASAAAAAQAAAACACABnAHIAYQBtACAARgBpAGwAZQBzAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABCxCwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFcASQBOAC0AUgBHAFEAUgA3ADgAMwBIADMAMQBTAAAA',
    );
    final bd = ByteData.sublistView(data);
    _patchCommon(data, bd, type: 3, targetAddr: session.address, targetPort: session.port);
    bd.setUint32(0x78, 0x80, Endian.little);
    _writeUtf16Fixed(data, data.length - 32, 32, session.clientName);
    _sendTo(data, session.address, session.port);
  }

  void _sendAllKeepAlives() {
    for (final session in _sessions.values) {
      // 1. Enviar Ping Tipo 42 para obtener Pong Tipo 43 y confirmar que el equipo sigue en línea
      _sendPingTo(session);

      // 2. Enviar anuncio/confirmación Tipo 20 estándar de Input Director
      _sendSessionConfirmationTo(session);

      // 3. Si aún no está conectado (o se perdió la conexión), reenviar tanto Tipo 5 como Tipo 3 (Handshake Request)
      if (!session.isConnected) {
        _sendType5Authorization(session);
        _sendHandshakeTo(session);
      }
    }
  }

  /// Refresca de inmediato todas las sesiones activas (ej. tras desbloqueo o reactivación de pantalla)
  void refreshSessions() {
    if (_socket == null) {
      unawaited(_ensureSocket());
    }
    for (final session in _sessions.values) {
      _sendType5Authorization(session);
      _sendHandshakeTo(session);
      _sendPingTo(session);
      _sendSessionConfirmationTo(session);
    }
  }

  void _sendSessionConfirmationTo(DeviceSession session) {
    if (_socket == null || _local == null) return;
    final remoteAnnouncement = base64Decode(
      'FyIBAAOPO9QXIgEAjAAAABsAAAAUAAAA7gAAAGK7AAD3RtfnZvqnQqPGNezTzG12CgAACQJ6AACMAAAAAAAAAAAAAAABAAAACgAAqwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASAAAAAQAAAACACABnAHIAYQBtACAARgBpAGwAZQBzAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB3AGkAbgAtADQAbgBzADYANQBnAGIAMAB0ADYAaAAAAA==',
    );
    final remoteBd = ByteData.sublistView(remoteAnnouncement);
    _patchCommon(remoteAnnouncement, remoteBd,
        type: 20, targetAddr: session.address, targetPort: session.port);
    remoteAnnouncement.setAll(0x48, session.address.rawAddress);
    _writeUtf16Fixed(
      remoteAnnouncement,
      remoteAnnouncement.length - 34,
      34,
      session.targetHostName.isNotEmpty
          ? session.targetHostName
          : 'WIN-DIRECTOR',
    );
    _sendTo(remoteAnnouncement, session.address, session.port);

    final localAnnouncement = Uint8List.fromList(remoteAnnouncement);
    final localBd = ByteData.sublistView(localAnnouncement);
    _patchCommon(localAnnouncement, localBd,
        type: 20, targetAddr: session.address, targetPort: session.port);
    localAnnouncement.setAll(0x48, _local!.rawAddress);
    localBd.setUint32(0x4c, 0x00050009, Endian.little);
    localBd.setUint32(0x50, 0x10, Endian.little);
    localBd.setUint32(0x54, 0, Endian.little);
    localAnnouncement.setAll(0x58, session.address.rawAddress);
    localBd.setUint32(0x5c, session.port, Endian.little);
    localBd.setUint32(0x60, 2, Endian.little);
    localBd.setUint32(0x70, 10, Endian.little);
    localBd.setUint16(0x76, 1000, Endian.little);
    localBd.setUint32(0x78, 0x80, Endian.little);
    _writeUtf16Fixed(
      localAnnouncement,
      localAnnouncement.length - 34,
      34,
      session.clientName,
    );
    _sendTo(localAnnouncement, session.address, session.port);
    session.lastKeepAliveSent = DateTime.now();
  }

  void _patchCommon(
    Uint8List data,
    ByteData bd, {
    required int type,
    InternetAddress? targetAddr,
    int? targetPort,
  }) {
    bd.setUint32(0x14, type, Endian.little);
    bd.setUint32(0x18, data.length, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    data.setAll(0x20, _guid);
    if (_local != null) {
      data.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    if (type == 3 && targetAddr != null) {
      data.setAll(0x58, targetAddr.rawAddress);
      bd.setUint32(0x5c, targetPort ?? defaultPort, Endian.little);
    }
    bd.setUint32(0x3c, 0, Endian.little);
  }

  void _writeUtf16Fixed(
    Uint8List data,
    int offset,
    int size,
    String value,
  ) {
    data.fillRange(offset, offset + size, 0);
    final units = value.codeUnits.take((size ~/ 2) - 1).toList();
    final bd = ByteData.sublistView(data);
    for (var i = 0; i < units.length; i++) {
      bd.setUint16(offset + i * 2, units[i], Endian.little);
    }
  }

  bool _sendTo(Uint8List data, InternetAddress target, int port) {
    if (_socket == null) {
      unawaited(_ensureSocket());
      return false;
    }
    try {
      var sent = _socket!.send(data, target, port);
      if (sent == 0) {
        sleep(const Duration(milliseconds: 2));
        sent = _socket!.send(data, target, port);
      }
      if (sent == data.length) {
        _packetsSent++;
        return true;
      }
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('operation not permitted') ||
          errStr.contains('bad file descriptor')) {
        _log(NativeLogLevel.error,
            'Socket UDP revocado por el SO ($e). Se renovará automáticamente.');
        _closeSocket();
      }
    }
    return false;
  }

  void setKeepAlive(int seconds) {
    _keepAliveSeconds = seconds.clamp(1, 10);
    if (_socket != null) {
      _startTimers();
    }
  }

  void logUserMessage(NativeLogLevel level, String message) =>
      _log(level, message);

  /// =========================================================================
  /// ENRUTAMIENTO DE ENTRADA A DISPOSITIVOS REMOTOS (Touchpad / Teclado)
  /// =========================================================================

  void queueMouseMove(Offset delta, {double sensitivity = 1.6}) {
    _pendingDelta += delta * sensitivity;
    _mouseTimer ??= Timer(const Duration(milliseconds: 12), () {
      final move = _pendingDelta;
      _pendingDelta = Offset.zero;
      _mouseTimer = null;
      if (move.distance > 0.2) {
        mouseMove(move.dx.round(), move.dy.round());
      }
    });
  }

  void mouseMove(int dx, int dy) {
    _dispatchInput(_mouseEvent(x: dx, y: dy, flags: 0x0001));
  }

  void mouseButton({required String button, required bool down}) {
    const flags = {
      'left': (0x0002, 0x0004),
      'right': (0x0008, 0x0010),
      'middle': (0x0020, 0x0040),
    };
    final pair = flags[button] ?? flags['left']!;
    _dispatchInput(_mouseEvent(
      x: 0,
      y: 0,
      flags: down ? pair.$1 : pair.$2,
    ));
  }

  void click(String button, {int count = 1}) {
    for (var i = 0; i < count; i++) {
      mouseButton(button: button, down: true);
      mouseButton(button: button, down: false);
    }
  }

  void scroll(int delta, {bool horizontal = false}) => _dispatchInput(
        _mouseEvent(
          x: 0,
          y: 0,
          mouseData: delta,
          flags: horizontal ? 0x1000 : 0x0800,
        ),
      );

  void key(int virtualKey, {required bool down}) =>
      _dispatchInput(_keyboardEvent(virtualKey, flags: down ? 0 : 0x0002));

  void keyTap(int virtualKey) {
    key(virtualKey, down: true);
    key(virtualKey, down: false);
  }

  static ({int vk, bool shift})? _charToVk(int rune) {
    if (rune >= 97 && rune <= 122) {
      return (vk: rune - 32, shift: false);
    }
    if (rune >= 65 && rune <= 90) {
      return (vk: rune, shift: true);
    }
    if (rune >= 48 && rune <= 57) {
      return (vk: rune, shift: false);
    }

    switch (rune) {
      case 0x20:
        return (vk: 0x20, shift: false);
      case 0x0A:
      case 0x0D:
        return (vk: 0x0D, shift: false);
      case 0x09:
        return (vk: 0x09, shift: false);
      case 0x08:
        return (vk: 0x08, shift: false);
      case 0x1B:
        return (vk: 0x1B, shift: false);
      case 0x2D:
        return (vk: 0xBD, shift: false);
      case 0x3D:
        return (vk: 0xBB, shift: false);
      case 0x5B:
        return (vk: 0xDB, shift: false);
      case 0x5D:
        return (vk: 0xDD, shift: false);
      case 0x5C:
        return (vk: 0xDC, shift: false);
      case 0x3B:
        return (vk: 0xBA, shift: false);
      case 0x27:
        return (vk: 0xDE, shift: false);
      case 0x2C:
        return (vk: 0xBC, shift: false);
      case 0x2E:
        return (vk: 0xBE, shift: false);
      case 0x2F:
        return (vk: 0xBF, shift: false);
      case 0x60:
        return (vk: 0xC0, shift: false);
      case 0x21:
        return (vk: 0x31, shift: true);
      case 0x40:
        return (vk: 0x32, shift: true);
      case 0x23:
        return (vk: 0x33, shift: true);
      case 0x24:
        return (vk: 0x34, shift: true);
      case 0x25:
        return (vk: 0x35, shift: true);
      case 0x5E:
        return (vk: 0x36, shift: true);
      case 0x26:
        return (vk: 0x37, shift: true);
      case 0x2A:
        return (vk: 0x38, shift: true);
      case 0x28:
        return (vk: 0x39, shift: true);
      case 0x29:
        return (vk: 0x30, shift: true);
      case 0x5F:
        return (vk: 0xBD, shift: true);
      case 0x2B:
        return (vk: 0xBB, shift: true);
      case 0x7B:
        return (vk: 0xDB, shift: true);
      case 0x7D:
        return (vk: 0xDD, shift: true);
      case 0x7C:
        return (vk: 0xDC, shift: true);
      case 0x3A:
        return (vk: 0xBA, shift: true);
      case 0x22:
        return (vk: 0xDE, shift: true);
      case 0x3C:
        return (vk: 0xBC, shift: true);
      case 0x3E:
        return (vk: 0xBE, shift: true);
      case 0x3F:
        return (vk: 0xBF, shift: true);
      case 0x7E:
        return (vk: 0xC0, shift: true);
      default:
        return null;
    }
  }

  Future<void> sendText(String text) async {
    for (final rune in text.runes) {
      final vkMapping = _charToVk(rune);
      if (vkMapping != null) {
        if (vkMapping.shift) {
          key(0x10, down: true);
          await Future<void>.delayed(const Duration(milliseconds: 6));
        }
        key(vkMapping.vk, down: true);
        await Future<void>.delayed(const Duration(milliseconds: 8));
        key(vkMapping.vk, down: false);
        if (vkMapping.shift) {
          await Future<void>.delayed(const Duration(milliseconds: 6));
          key(0x10, down: false);
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
      } else {
        _dispatchInput(_unicodeEvent(rune, keyUp: false));
        await Future<void>.delayed(const Duration(milliseconds: 8));
        _dispatchInput(_unicodeEvent(rune, keyUp: true));
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
    }
  }

  Uint8List _mouseEvent({
    int x = 0,
    int y = 0,
    int mouseData = 0,
    required int flags,
  }) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 0, Endian.little); // MOUSE
    bd.setInt32(4, x, Endian.little);
    bd.setInt32(8, y, Endian.little);
    bd.setInt32(12, mouseData, Endian.little);
    bd.setUint32(16, flags, Endian.little);
    bd.setUint32(20, 0, Endian.little);
    bd.setUint32(24, 0x80007e2b, Endian.little); // Input Director dwExtraInfo tag
    return event;
  }

  Uint8List _keyboardEvent(int virtualKey, {required int flags}) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 1, Endian.little); // KEYBOARD
    bd.setUint16(4, virtualKey, Endian.little);
    bd.setUint16(6, 0, Endian.little);
    bd.setUint32(8, flags, Endian.little);
    bd.setUint32(16, 0x80007e2b, Endian.little);
    bd.setUint32(24, 0x80007e2b, Endian.little);
    return event;
  }

  Uint8List _unicodeEvent(int rune, {required bool keyUp}) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 1, Endian.little);
    bd.setUint16(4, 0, Endian.little);
    bd.setUint16(6, rune & 0xffff, Endian.little);
    bd.setUint32(8, 0x0004 | (keyUp ? 0x0002 : 0), Endian.little);
    bd.setUint32(16, 0x80007e2b, Endian.little);
    bd.setUint32(24, 0x80007e2b, Endian.little);
    return event;
  }

  /// Despacha un evento de entrada hacia el equipo con foco o hacia todos en Modo Espejo
  void _dispatchInput(Uint8List event) {
    if (_socket == null || _local == null) return;

    if (_mirrorMode) {
      // Replicar en todos los equipos conectados simultáneamente
      for (final session in _sessions.values) {
        if (session.isConnected) {
          _sendInputPacket(event, session);
        }
      }
      return;
    }

    final focused = focusedSession;
    if (focused != null && focused.isConnected) {
      _sendInputPacket(event, focused);
    }
  }

  void _sendInputPacket(Uint8List event, DeviceSession session) {
    session.lastKeepAliveSent = DateTime.now();
    final data = Uint8List(_inputHeaderSize + event.length);
    final bd = ByteData.sublistView(data);
    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _inputHeaderSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 11, Endian.little); // Tipo 11: Direct Input
    bd.setUint32(0x18, data.length, Endian.little);
    bd.setUint32(0x1c, session.packetSequence++, Endian.little);
    data.setAll(0x20, _guid);
    if (_local != null) {
      data.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _inputHeaderSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, 1, Endian.little);
    data.setRange(_inputHeaderSize, data.length, event);

    _sendTo(data, session.address, session.port);
    if (session.port != defaultPort) {
      _sendTo(data, session.address, defaultPort);
    }
  }

  void sendTransitionFocus([int? transitionSessionId]) {
    final focused = focusedSession;
    if (focused == null || _socket == null || _local == null) return;
    if (transitionSessionId != null) focused.sessionId = transitionSessionId;

    final data = Uint8List(_headerSize);
    final bd = ByteData.sublistView(data);
    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 5, Endian.little); // Tipo 5
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, focused.sessionId, Endian.little);
    data.setAll(0x20, _guid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    data.setAll(0x58, focused.address.rawAddress);
    bd.setUint32(0x5c, focused.port, Endian.little);
    _sendTo(data, focused.address, focused.port);
  }

  void sendEdgeTransition({
    required int edge,
    required double positionFraction,
  }) {
    _lastEdgeTransitionTime = DateTime.now();

    final target = focusedSession?.address ?? _local ?? InternetAddress.anyIPv4;
    final sysIndex = focusedSession?.clientSystemIndex ?? 0;

    final data = Uint8List(_headerSize);
    final bd = ByteData.sublistView(data);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 7, Endian.little); // Tipo 7: Edge Transition
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _random.nextInt(0x3fffffff) + 1, Endian.little);
    data.setAll(0x20, defaultClientGuid);
    if (_local != null) {
      data.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);

    bd.setUint32(0x44, sysIndex, Endian.little);
    bd.setUint16(0x48, 0, Endian.little);
    final normCoord = (positionFraction * 65535.0).round().clamp(0, 65535);
    bd.setUint32(0x4c, normCoord, Endian.little);
    bd.setUint32(0x50, edge, Endian.little);
    bd.setUint32(0x54, 0, Endian.little);

    if (_socket != null) {
      _sendTo(data, target, defaultPort);
      _packetsSent++;
    }

    _log(NativeLogLevel.success,
        'Transición de borde Tipo 7 emitida (borde $edge, coord $normCoord). Control devuelto al PC.');
    _updateOverallState();
  }

  Future<List<String>> inspectLocalNetwork() async {
    try {
      final interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      final addresses = interfaces
          .expand((network) => network.addresses)
          .where((address) => !address.isLoopback)
          .map((address) => address.address)
          .toList();
      _log(NativeLogLevel.info,
          'Interfaces locales IPv4: ${addresses.isEmpty ? 'ninguna' : addresses.join(', ')}');
      return addresses;
    } catch (e) {
      _log(NativeLogLevel.error, 'No se pudo inspeccionar interfaces locales: $e');
      return [];
    }
  }

  void _log(NativeLogLevel level, String message) {
    if (!_logController.isClosed) {
      _logController.add(NativeLogEntry(
        timestamp: DateTime.now(),
        level: level,
        message: message,
      ));
    }
  }

  Future<void> _activateRemoteInput() async {
    final display = AndroidVirtualDisplayService();
    if (!await display.checkOverlayPermission()) {
      _log(NativeLogLevel.warning, 'Permiso de superposición necesario para cursor remoto.');
      return;
    }
    if (!await display.startOverlayService()) {
      _log(NativeLogLevel.warning, 'Android no pudo iniciar el cursor remoto.');
      return;
    }
    await display.hideCursor(); // Iniciar oculto hasta que reciba el primer movimiento
  }

  void dispose() {
    disconnect();
    _stateController.close();
    _linkController.close();
    _logController.close();
    _discoveredController.close();
  }
}
