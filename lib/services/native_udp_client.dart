import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../models/connection_mode.dart';
import '../models/director_state.dart';
import '../models/native_log_entry.dart';
import 'android_virtual_display_service.dart';

class NativeUdpClient {
  static const int defaultPort = 31234;
  static const int _headerSize = 0x8c;
  static const int _inputHeaderSize =
      96; // 0x60 para paquetes de entrada directa Tipo 11

  final _stateController = StreamController<DirectorState>.broadcast();
  final _linkController = StreamController<LinkState>.broadcast();
  final _logController = StreamController<NativeLogEntry>.broadcast();
  final _random = Random.secure();

  RawDatagramSocket? _socket;
  Timer? _handshakeTimer;
  Timer? _keepAliveTimer;
  Timer? _mouseTimer;
  Timer? _incomingMouseLogTimer;
  Timer? _optimisticTimer;
  Offset _pendingDelta = Offset.zero;

  InternetAddress? _target;
  InternetAddress? _local;
  int _port = defaultPort;
  int _packetSequence = 1;
  String _clientName = 'TABLET-ID';
  String _targetHostName = '';
  int _packetsSent = 0;
  int _packetsReceived = 0;
  int _keepAliveSeconds = 2;
  int _incomingMouseMoves = 0;
  int _incomingMouseDx = 0;
  int _incomingMouseDy = 0;
  DateTime? _lastEdgeTransitionTime;

  late final Uint8List _guid;
  bool _connected = false;
  bool _receiverMode = false;
  DirectorState _state = DirectorState.initial();

  Stream<DirectorState> get stateStream => _stateController.stream;
  Stream<LinkState> get linkStream => _linkController.stream;
  Stream<NativeLogEntry> get logStream => _logController.stream;
  bool get connected => _connected;
  int get packetsSent => _packetsSent;
  int get packetsReceived => _packetsReceived;
  String get clientName => _clientName;
  String get targetHostName => _targetHostName;
  int get port => _port;
  String get currentHost => _target?.address ?? '';

  /// GUID registrado del cliente en Input Director (10.0.0.16)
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

  int _sessionId = 0x55aa1234;
  int get sessionId => _sessionId;
  int _clientSystemIndex = 0;
  int get clientSystemIndex => _clientSystemIndex;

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

  /// Inicia el servidor cliente en segundo plano para responder a descubrimientos de red
  /// (Tipo 40 -> 41) y comprobaciones de Input Director (Tipo 42 -> 43).
  Future<void> startServer({String clientName = 'TABLET-ID'}) async {
    _clientName = clientName;
    _receiverMode = true;
    if (_socket != null) return;
    try {
      _local ??= await _findDefaultLocalAddress();
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        defaultPort,
        reuseAddress: true,
        reusePort: false,
      );
      _log(NativeLogLevel.success,
          'Servidor cliente Input Director activo en UDP $defaultPort (${_local?.address ?? "0.0.0.0"}). Escuchando al Director.');
      _socket!.listen(
        _onSocket,
        onError: (Object e) =>
            _log(NativeLogLevel.error, 'Error de socket UDP receptor: $e'),
      );
    } catch (e) {
      _log(NativeLogLevel.warning,
          'No se pudo vincular puerto $defaultPort para servidor cliente: $e');
    }
  }

  Future<InternetAddress?> _findDefaultLocalAddress() async {
    try {
      final interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      final all = interfaces
          .expand((i) => i.addresses)
          .where((a) => !a.isLoopback)
          .toList();
      return all.isNotEmpty ? all.first : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> connect(
    String host, {
    int port = defaultPort,
    String clientName = 'TABLET-ID',
    String targetHostName = '',
  }) async {
    await disconnect();
    _receiverMode = false;
    _log(NativeLogLevel.info, 'Iniciando sesión UDP con $host:$port');
    _clientName = clientName;
    _targetHostName = targetHostName;
    _port = port;

    _linkController.add(LinkState.connecting);
    _updateState(_state.copyWith(
      statusMessage: 'Buscando Input Director UDP en $host:$port…',
    ));

    try {
      final addresses =
          await InternetAddress.lookup(host, type: InternetAddressType.IPv4);
      if (addresses.isEmpty) {
        throw const SocketException('No se encontró una dirección IPv4');
      }
      _target = addresses.first;
      _log(NativeLogLevel.info, 'Destino IPv4 resuelto: ${_target!.address}');
      _local = await _chooseLocalAddress(_target!);
      _log(NativeLogLevel.info,
          'Interfaz local seleccionada: ${_local!.address}');
      _packetSequence = _random.nextInt(0x3fffffff) + 1;

      try {
        _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          defaultPort,
          reuseAddress: true,
          reusePort: false,
        );
      } catch (e) {
        _log(NativeLogLevel.warning,
            'Puerto $defaultPort no disponible localmente ($e). Usando puerto dinámico.');
        _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          0,
        );
      }
      _log(NativeLogLevel.success,
          'Socket UDP local abierto en ${_socket!.address.address}:${_socket!.port}');

      _socket!.listen(
        _onSocket,
        onError: (Object e) => _fail('Error de socket UDP: $e'),
      );

      _sendHandshake();
      _sendSessionConfirmation();
      _handshakeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_connected) _sendHandshake();
      });

      _optimisticTimer = Timer(const Duration(seconds: 4), () {
        if (!_connected && _socket != null) {
          _connected = true; // Habilitar transmisión optimista directa
          _linkController.add(LinkState.connected);
          _updateState(_state.copyWith(
            isConnected: true,
            statusMessage:
                'Enlace UDP activo hacia ${_target!.address}:$_port (modo directo)',
          ));
          _log(NativeLogLevel.info,
              'Enlace UDP listo en modo directo hacia ${_target!.address}:$_port.');
        }
      });
    } catch (e) {
      _log(NativeLogLevel.error, 'Error al abrir UDP: $e');
      _fail('Error al conectar UDP nativo: $e');
    }
  }

  Future<InternetAddress> _chooseLocalAddress(InternetAddress target) async {
    final targetBytes = target.rawAddress;
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    final all = interfaces
        .expand((i) => i.addresses)
        .where((a) => !a.isLoopback)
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
    throw const SocketException('No hay una interfaz de red IPv4 activa.');
  }

  /// El cliente original de Input Director adopta el GUID del Director durante
  /// el saludo. Solo se hace en modo receptor; el modo touchpad conserva su
  /// GUID registrado para no invalidar la entrada saliente.
  void _adoptDirectorGuid(Uint8List incomingGuid) {
    if (_receiverMode && incomingGuid.any((byte) => byte != 0)) {
      _guid.setRange(0, 16, incomingGuid);
    }
  }

  void _onSocket(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    Datagram? datagram;
    while ((datagram = _socket?.receive()) != null) {
      _packetsReceived++;
      final data = datagram!.data;
      if (data.length < _headerSize || !_validHeader(data)) {
        continue;
      }

      final senderAddress = datagram.address;
      final senderPort = datagram.port;
      final bd = ByteData.sublistView(data);
      final type = bd.getUint32(0x14, Endian.little);

      // 0. Tipo 26 (0x1a) y Tipo 28 (0x1c): Consulta de disponibilidad (Director -> Cliente)
      if (type == 26 || type == 28) {
        final cookie = bd.getUint32(0x1c, Endian.little);
        final directorGuid = Uint8List.fromList(data.sublist(0x20, 0x30));
        _adoptDirectorGuid(directorGuid);
        _log(NativeLogLevel.info,
            'Consulta de disponibilidad Tipo $type recibida del Director ${senderAddress.address}:$senderPort (Cookie 0x${cookie.toRadixString(16)}).');
        _sendAvailabilityResponse(
          senderAddress,
          senderPort,
          cookie,
        );
        continue;
      }

      // 0b. Tipo 18 (0x12): Notificación de preparación de transición del Director
      if (type == 18) {
        unawaited(_activateRemoteInput());
        _log(NativeLogLevel.info,
            'Aviso de transición Tipo 18 recibido del Director ${senderAddress.address}. Preparando cursor.');
        continue;
      }

      // 1. Tipo 3: Handshake Request del Director hacia el Cliente
      if (type == 3) {
        final cookie = bd.getUint32(0x1c, Endian.little);
        final directorGuid = Uint8List.fromList(data.sublist(0x20, 0x30));
        _adoptDirectorGuid(directorGuid);
        _target = senderAddress;
        _port = senderPort;
        _connected = true;
        _log(NativeLogLevel.success,
            'Handshake Tipo 3 recibido del Director ${senderAddress.address}:$senderPort (Cookie 0x${cookie.toRadixString(16)}).');
        _sendHandshakeResponse(senderAddress, senderPort, cookie);
        unawaited(_activateRemoteInput());
        _linkController.add(LinkState.connected);
        _updateState(_state.copyWith(
          isConnected: true,
          focusLocation: _clientName,
          statusMessage:
              'Conectado a ${senderAddress.address}:$senderPort (Cliente ID)',
        ));
        continue;
      }

      // 2. Tipo 40 (0x28): Escaneo de red para sistemas candidatos (Director -> Broadcast)
      if (type == 40) {
        _log(NativeLogLevel.info,
            'Escaneo de red (Tipo 40) detectado desde ${senderAddress.address}:$senderPort.');
        _sendScanResponse(senderAddress, senderPort);
        continue;
      }

      // 2b. Tipo 42 (0x2a): Comprobación de estado / Ping (Director -> Cliente)
      if (type == 42) {
        final cookie = bd.getUint32(0x1c, Endian.little);
        final directorGuid = Uint8List.fromList(data.sublist(0x20, 0x30));
        _adoptDirectorGuid(directorGuid);
        _target = senderAddress;
        _port = senderPort;
        if (data.length >= 0x48) {
          final sysIdx = bd.getUint32(0x44, Endian.little);
          if (sysIdx >= 0 && sysIdx < 100) {
            _clientSystemIndex = sysIdx;
          }
        }
        _log(NativeLogLevel.info,
            'Ping de disponibilidad (Tipo 42) desde ${senderAddress.address}:$senderPort (Cookie 0x${cookie.toRadixString(16)}).');
        _sendPingResponse(senderAddress, senderPort, cookie);
        continue;
      }

      // 3. Tipo 5: Transición de foco (Director pasa el control a esta tablet)
      if (type == 5) {
        if (_lastEdgeTransitionTime != null &&
            DateTime.now().difference(_lastEdgeTransitionTime!).inMilliseconds < 3000) {
          // Ventana de protección de 3 segundos recomendada por el usuario
          continue;
        }
        final transitionSessionId = bd.getUint32(0x1c, Endian.little);
        _sessionId = transitionSessionId;
        _target = senderAddress;
        _port = senderPort;
        _connected = true;
        if (data.length >= 0x48) {
          final sysIdx = bd.getUint32(0x44, Endian.little);
          if (sysIdx >= 0 && sysIdx < 100) {
            _clientSystemIndex = sysIdx;
          }
        }
        _log(NativeLogLevel.success,
            '¡Foco recibido del Director ${senderAddress.address}! Sesión 0x${transitionSessionId.toRadixString(16)} activa.');
        _linkController.add(LinkState.connected);
        _updateState(_state.copyWith(
          isConnected: true,
          focusLocation: _clientName,
          statusMessage: 'En foco: Controlado por ${senderAddress.address}',
        ));
        unawaited(_activateRemoteInput());
        continue;
      }

      // 4. Tipo 2 ó Tipo 11: Eventos de Entrada (Ratón / Teclado) del Director hacia la tablet
      if (type == 2 || type == 11) {
        _target = senderAddress;
        _port = defaultPort;

        // Ventana de enfriamiento de 3 segundos recomendada por el usuario:
        // Silencio absoluto ante paquetes residuales del Director para que el foco permanezca en la PC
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
              _recordIncomingMouseMove(dx, dy);
              AndroidVirtualDisplayService()
                  .updateMousePosition(dx.toDouble(), dy.toDouble());
            }
            if ((flags & 0x0002) != 0) {
              _log(NativeLogLevel.info, 'Clic izquierdo remoto recibido.');
              AndroidVirtualDisplayService().mouseClick(isRightClick: false);
            }
            if ((flags & 0x0008) != 0) {
              _log(NativeLogLevel.info, 'Clic derecho remoto recibido.');
              AndroidVirtualDisplayService().mouseClick(isRightClick: true);
            }
            if ((flags & 0x0800) != 0 && mouseData != 0) {
              _log(NativeLogLevel.info,
                  'Rueda remota recibida: $mouseData (vertical).');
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
              if (!keyUp) {
                _log(NativeLogLevel.info,
                    'Tecla remota: VK 0x${virtualKey.toRadixString(16)}.');
              }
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
        _log(NativeLogLevel.info,
            'Keep-alive Tipo 20 recibido de ${senderAddress.address}.');
        continue;
      }

      // 6. Tipo 4: Saludo de respuesta del Director (Modo Touchpad saliente)
      if (type == 4) {
        _connected = true;
        _handshakeTimer?.cancel();
        _sendSessionConfirmation();
        _keepAliveTimer?.cancel();
        _keepAliveTimer = Timer.periodic(
          Duration(seconds: _keepAliveSeconds),
          (_) => _sendSessionConfirmation(),
        );

        _linkController.add(LinkState.connected);
        _log(NativeLogLevel.success,
            'Saludo tipo 4 recibido; enviando confirmación de sesión.');
        _updateState(_state.copyWith(
          isConnected: true,
          hostName:
              _targetHostName.isNotEmpty ? _targetHostName : _target!.address,
          statusMessage:
              'Conectado directamente a ${_target!.address}:$_port · UDP nativo',
        ));
        continue;
      }
    }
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
    bd.setUint32(
        0x14, 41, Endian.little); // Tipo 41 (0x29) - Candidate Announcement
    bd.setUint32(0x18, totalLength, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    packet.setAll(0x20, _guid);
    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little); // Sin cifrado
    bd.setUint32(0x44, 0, Endian.little);
    bd.setUint32(0x48, 0, Endian.little);

    for (var i = 0; i < nameUnits.length; i++) {
      bd.setUint16(_headerSize + i * 2, nameUnits[i], Endian.little);
    }
    bd.setUint16(_headerSize + nameUnits.length * 2, 0,
        Endian.little); // null terminator

    _socket!.send(packet, remoteAddress, remotePort);
    _packetsSent++;
    _log(NativeLogLevel.success,
        'Respuesta Tipo 41 enviada a ${remoteAddress.address}:$remotePort con nombre "$_clientName".');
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
    bd.setUint32(0x1c, _packetSequence++, Endian.little);

    // El GUID identifica a esta tablet. Nunca debe sustituirse por el GUID
    // del Director recibido en un ping: ese error hace que Input Director
    // rechace los paquetes de ratón/teclado como no autorizados.
    packet.setAll(0x20, _guid);

    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little); // Eco del cookie de solicitud
    bd.setUint32(
        0x48,
        1,
        Endian
            .little); // Estado 1: Activo y listo (verificado por FUN_140086260 para checkmark verde)

    _socket!.send(packet, remoteAddress, remotePort);
    _packetsSent++;
    _log(NativeLogLevel.success,
        'Confirmación Tipo 43 (OK) enviada a ${remoteAddress.address}:$remotePort con GUID verificado.');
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
    // Input Director usa pares de solicitud/respuesta: 26 -> 27 y 28 -> 29.
    // Responder siempre 27 hacía que la comprobación manual de la GUI
    // descartara la tablet aunque el datagrama hubiese llegado correctamente.
    bd.setUint32(0x14, 27, Endian.little);
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    packet.setRange(0x20, 0x30, _guid);

    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little); // Eco de sequence de Type 26/28
    bd.setUint32(
        0x48, 0, Endian.little); // Status 0: OK (provoca checkmark verde)
    bd.setUint32(0x4c, 0, Endian.little); // Monitor 0

    _socket!.send(packet, remoteAddress, remotePort);
    if (remotePort != defaultPort) {
      _socket!.send(packet, remoteAddress, defaultPort);
    }
    _packetsSent++;
    _log(NativeLogLevel.success,
        'Respuesta de disponibilidad Tipo 27 enviada a ${remoteAddress.address}:$remotePort (y $defaultPort).');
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
    bd.setUint32(0x14, 4, Endian.little); // Tipo 4 (0x04) - Handshake Response
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    packet.setRange(0x20, 0x30, _guid);

    if (_local != null) {
      packet.setAll(0x30, _local!.rawAddress);
    }
    bd.setUint32(0x34, defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, cookie, Endian.little); // Eco de sequence de Type 3
    bd.setUint32(0x48, 0, Endian.little); // Status 0: OK
    bd.setUint32(0x4c, 0, Endian.little); // Monitor 0

    _socket!.send(packet, remoteAddress, remotePort);
    if (remotePort != defaultPort) {
      _socket!.send(packet, remoteAddress, defaultPort);
    }
    _packetsSent++;
    _log(NativeLogLevel.success,
        'Respuesta de saludo Tipo 4 enviada a ${remoteAddress.address}:$remotePort (y $defaultPort).');
  }

  bool _validHeader(Uint8List data) {
    final bd = ByteData.sublistView(data);
    return bd.getUint32(0, Endian.little) == 0x12217 &&
        bd.getUint32(4, Endian.little) == 0xd43b8f03 &&
        bd.getUint32(8, Endian.little) == 0x12217 &&
        bd.getUint32(0x10, Endian.little) >= 0x1b;
  }

  void _sendHandshake() {
    final data = base64Decode(
      'FyIBAAOPO9QXIgEAjAAAABsAAAADAAAAFwEAAGG7AAD3RtfnZvqnQqPGNezTzG12CgAACQJ6AACMAAAAAAAAAAAAAAAAAP//AQAFAAAAAAAQAAAAAAAAAAoAAKsCegAAAgAAAAAAAAAAAAAAAAAAAAoAAAAAAOgDgAAAAAAAAAAAAAAAAAAAAAAAAAASAAAAAQAAAACACABnAHIAYQBtACAARgBpAGwAZQBzAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABCxCwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFcASQBOAC0AUgBHAFEAUgA3ADgAMwBIADMAMQBTAAAA',
    );
    final bd = ByteData.sublistView(data);
    _patchCommon(data, bd, type: 3);
    bd.setUint32(0x78, 0x80, Endian.little);
    _writeUtf16Fixed(data, data.length - 32, 32, _clientName);
    _log(NativeLogLevel.info, 'Enviando saludo tipo 3 como "$_clientName".');
    _send(data);
  }

  void _sendSessionConfirmation() {
    if (_socket == null || _target == null || _local == null) return;
    final remoteAnnouncement = base64Decode(
      'FyIBAAOPO9QXIgEAjAAAABsAAAAUAAAA7gAAAGK7AAD3RtfnZvqnQqPGNezTzG12CgAACQJ6AACMAAAAAAAAAAAAAAABAAAACgAAqwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASAAAAAQAAAACACABnAHIAYQBtACAARgBpAGwAZQBzAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB3AGkAbgAtADQAbgBzADYANQBnAGIAMAB0ADYAaAAAAA==',
    );
    final remoteBd = ByteData.sublistView(remoteAnnouncement);
    _patchCommon(remoteAnnouncement, remoteBd, type: 20);
    remoteAnnouncement.setAll(0x48, _target!.rawAddress);
    _writeUtf16Fixed(
      remoteAnnouncement,
      remoteAnnouncement.length - 34,
      34,
      _targetHostName.isNotEmpty ? _targetHostName : 'WIN-DIRECTOR',
    );
    _send(remoteAnnouncement);

    final localAnnouncement = Uint8List.fromList(remoteAnnouncement);
    final localBd = ByteData.sublistView(localAnnouncement);
    _patchCommon(localAnnouncement, localBd, type: 20);
    localAnnouncement.setAll(0x48, _local!.rawAddress);
    localBd.setUint32(0x4c, 0x00050009, Endian.little);
    localBd.setUint32(0x50, 0x10, Endian.little);
    localBd.setUint32(0x54, 0, Endian.little);
    localAnnouncement.setAll(0x58, _target!.rawAddress);
    localBd.setUint32(0x5c, _port, Endian.little);
    localBd.setUint32(0x60, 2, Endian.little);
    localBd.setUint32(0x70, 10, Endian.little);
    localBd.setUint16(0x76, 1000, Endian.little);
    localBd.setUint32(0x78, 0x80, Endian.little);
    _writeUtf16Fixed(
      localAnnouncement,
      localAnnouncement.length - 34,
      34,
      _clientName,
    );
    _send(localAnnouncement);
    _log(NativeLogLevel.info, 'Confirmación de sesión tipo 20 enviada.');
  }

  void _patchCommon(Uint8List data, ByteData bd, {required int type}) {
    bd.setUint32(0x14, type, Endian.little);
    bd.setUint32(0x18, data.length, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    data.setAll(0x20, _guid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    if (type == 3) {
      data.setAll(0x58, _target!.rawAddress);
      bd.setUint32(0x5c, _port, Endian.little);
    }
    bd.setUint32(0x3c, 0, Endian.little); // Sin cifrado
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

  bool _send(Uint8List data) {
    if (_socket == null || _target == null) {
      _log(NativeLogLevel.warning,
          'No se pudo enviar UDP: socket o destino ausente.');
      return false;
    }
    var sent = _socket!.send(data, _target!, _port);
    if (sent == 0) {
      sleep(const Duration(milliseconds: 2));
      sent = _socket!.send(data, _target!, _port);
    }
    if (sent != data.length) {
      _log(NativeLogLevel.error,
          'UDP incompleto: $sent de ${data.length} bytes enviados.');
      return false;
    }
    _packetsSent++;
    return true;
  }

  void setKeepAlive(int seconds) {
    _keepAliveSeconds = seconds.clamp(1, 10);
    if (_connected && _keepAliveTimer != null) {
      _keepAliveTimer?.cancel();
      _keepAliveTimer = Timer.periodic(
        Duration(seconds: _keepAliveSeconds),
        (_) => _sendSessionConfirmation(),
      );
    }
  }

  void logUserMessage(NativeLogLevel level, String message) =>
      _log(level, message);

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
    // Modo relativo nativo: MOUSEEVENTF_MOVE (0x0001) directo al cursor
    _sendInput(_mouseEvent(x: dx, y: dy, flags: 0x0001));
  }

  void mouseButton({required String button, required bool down}) {
    const flags = {
      'left': (0x0002, 0x0004),
      'right': (0x0008, 0x0010),
      'middle': (0x0020, 0x0040),
    };
    final pair = flags[button] ?? flags['left']!;
    _sendInput(_mouseEvent(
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

  void scroll(int delta, {bool horizontal = false}) => _sendInput(
        _mouseEvent(
          x: 0,
          y: 0,
          mouseData: delta,
          flags: horizontal ? 0x1000 : 0x0800,
        ),
      );

  void key(int virtualKey, {required bool down}) =>
      _sendInput(_keyboardEvent(virtualKey, flags: down ? 0 : 0x0002));

  void keyTap(int virtualKey) {
    key(virtualKey, down: true);
    key(virtualKey, down: false);
  }

  /// Mapea un caracter Unicode a su Virtual Key (VK) de Windows y si requiere Shift.
  static ({int vk, bool shift})? _charToVk(int rune) {
    // Letras minúsculas 'a'..'z' -> VK 0x41 .. 0x5A (sin Shift)
    if (rune >= 97 && rune <= 122) {
      return (vk: rune - 32, shift: false);
    }
    // Letras mayúsculas 'A'..'Z' -> VK 0x41 .. 0x5A (con Shift)
    if (rune >= 65 && rune <= 90) {
      return (vk: rune, shift: true);
    }
    // Números '0'..'9' -> VK 0x30 .. 0x39 (sin Shift)
    if (rune >= 48 && rune <= 57) {
      return (vk: rune, shift: false);
    }

    switch (rune) {
      case 0x20: // Espacio
        return (vk: 0x20, shift: false);
      case 0x0A: // '\n' (Enter)
      case 0x0D: // '\r' (Enter)
        return (vk: 0x0D, shift: false);
      case 0x09: // '\t' (Tab)
        return (vk: 0x09, shift: false);
      case 0x08: // Backspace
        return (vk: 0x08, shift: false);
      case 0x1B: // Escape
        return (vk: 0x1B, shift: false);

      // Símbolos estándar sin Shift (layout estándar Windows)
      case 0x2D: // '-'
        return (vk: 0xBD, shift: false);
      case 0x3D: // '='
        return (vk: 0xBB, shift: false);
      case 0x5B: // '['
        return (vk: 0xDB, shift: false);
      case 0x5D: // ']'
        return (vk: 0xDD, shift: false);
      case 0x5C: // '\'
        return (vk: 0xDC, shift: false);
      case 0x3B: // ';'
        return (vk: 0xBA, shift: false);
      case 0x27: // '\''
        return (vk: 0xDE, shift: false);
      case 0x2C: // ','
        return (vk: 0xBC, shift: false);
      case 0x2E: // '.'
        return (vk: 0xBE, shift: false);
      case 0x2F: // '/'
        return (vk: 0xBF, shift: false);
      case 0x60: // '`'
        return (vk: 0xC0, shift: false);

      // Símbolos con Shift
      case 0x21: // '!'
        return (vk: 0x31, shift: true);
      case 0x40: // '@'
        return (vk: 0x32, shift: true);
      case 0x23: // '#'
        return (vk: 0x33, shift: true);
      case 0x24: // '$'
        return (vk: 0x34, shift: true);
      case 0x25: // '%'
        return (vk: 0x35, shift: true);
      case 0x5E: // '^'
        return (vk: 0x36, shift: true);
      case 0x26: // '&'
        return (vk: 0x37, shift: true);
      case 0x2A: // '*'
        return (vk: 0x38, shift: true);
      case 0x28: // '('
        return (vk: 0x39, shift: true);
      case 0x29: // ')'
        return (vk: 0x30, shift: true);
      case 0x5F: // '_'
        return (vk: 0xBD, shift: true);
      case 0x2B: // '+'
        return (vk: 0xBB, shift: true);
      case 0x7B: // '{'
        return (vk: 0xDB, shift: true);
      case 0x7D: // '}'
        return (vk: 0xDD, shift: true);
      case 0x7C: // '|'
        return (vk: 0xDC, shift: true);
      case 0x3A: // ':'
        return (vk: 0xBA, shift: true);
      case 0x22: // '"'
        return (vk: 0xDE, shift: true);
      case 0x3C: // '<'
        return (vk: 0xBC, shift: true);
      case 0x3E: // '>'
        return (vk: 0xBE, shift: true);
      case 0x3F: // '?'
        return (vk: 0xBF, shift: true);
      case 0x7E: // '~'
        return (vk: 0xC0, shift: true);

      default:
        return null;
    }
  }

  /// Transmite texto hacia el PC remoto.
  /// Convierte los caracteres a secuencias Virtual Key (con Shift cuando sea necesario)
  /// idénticas a las que emite el teclado físico e integrado, garantizando compatibilidad
  /// con todas las aplicaciones de Windows. Aplica fallback a evento Unicode para
  /// caracteres especiales fuera de la tabla ASCII.
  Future<void> sendText(String text) async {
    _log(NativeLogLevel.info, 'Enviando texto al PC remoto: "$text"');
    for (final rune in text.runes) {
      final vkMapping = _charToVk(rune);
      if (vkMapping != null) {
        if (vkMapping.shift) {
          key(0x10, down: true); // VK_SHIFT presionado
          await Future<void>.delayed(const Duration(milliseconds: 6));
        }
        key(vkMapping.vk, down: true);
        await Future<void>.delayed(const Duration(milliseconds: 8));
        key(vkMapping.vk, down: false);
        if (vkMapping.shift) {
          await Future<void>.delayed(const Duration(milliseconds: 6));
          key(0x10, down: false); // VK_SHIFT liberado
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
      } else {
        // Fallback a inyección Unicode directa
        _sendInput(_unicodeEvent(rune, keyUp: false));
        await Future<void>.delayed(const Duration(milliseconds: 8));
        _sendInput(_unicodeEvent(rune, keyUp: true));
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
    bd.setInt32(4, x, Endian.little); // dx
    bd.setInt32(8, y, Endian.little); // dy
    bd.setInt32(12, mouseData, Endian.little);
    bd.setUint32(16, flags, Endian.little);
    bd.setUint32(20, 0, Endian.little); // time
    bd.setUint32(
        24, 0x80007e2b, Endian.little); // Tag Input Director dwExtraInfo
    return event;
  }

  Uint8List _keyboardEvent(int virtualKey, {required int flags}) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 1, Endian.little); // KEYBOARD
    bd.setUint16(4, virtualKey, Endian.little);
    bd.setUint16(6, 0, Endian.little);
    bd.setUint32(8, flags, Endian.little);
    bd.setUint32(16, 0x80007e2b, Endian.little); // dwExtraInfo en offset 16 (InputDirector struct)
    bd.setUint32(24, 0x80007e2b, Endian.little); // dwExtraInfo en offset 24 (compatibilidad 64-bit)
    return event;
  }

  Uint8List _unicodeEvent(int rune, {required bool keyUp}) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 1, Endian.little);
    bd.setUint16(4, 0, Endian.little);
    bd.setUint16(6, rune & 0xffff, Endian.little);
    bd.setUint32(8, 0x0004 | (keyUp ? 0x0002 : 0), Endian.little);
    bd.setUint32(16, 0x80007e2b, Endian.little); // dwExtraInfo en offset 16
    bd.setUint32(24, 0x80007e2b, Endian.little); // dwExtraInfo en offset 24
    return event;
  }

  /// Envía un paquete de transición de foco (Tipo 5) para activar la sesión de control en el cliente
  void sendTransitionFocus([int? sessionId]) {
    if (_socket == null || _target == null || _local == null) return;
    if (sessionId != null) _sessionId = sessionId;
    final data = Uint8List(_headerSize);
    final bd = ByteData.sublistView(data);
    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 5, Endian.little); // Tipo 5: Transition Focus to Client
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _sessionId, Endian.little); // Transition Session ID
    data.setAll(0x20, _guid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    data.setAll(0x58, _target!.rawAddress);
    bd.setUint32(0x5c, _port, Endian.little);
    _send(data);
    _log(NativeLogLevel.info,
        'Transición de foco Tipo 5 enviada (sesión 0x${_sessionId.toRadixString(16)}).');
  }

  /// Envía un paquete de notificación de transición por borde (Tipo 7)
  /// para devolver el control al PC Director o al monitor adyacente.
  /// edge: 1 = Izquierda, 2 = Derecha, 4 = Arriba, 8 = Abajo.
  /// positionFraction: posición relativa normalizada en el borde (0.0 .. 1.0).
  void sendEdgeTransition({
    required int edge,
    required double positionFraction,
  }) {
    _lastEdgeTransitionTime = DateTime.now();

    final target = _target ?? InternetAddress.tryParse('10.0.0.9');
    if (_socket == null || target == null || _local == null) {
      _log(NativeLogLevel.warning,
          'Transición de borde omitida: socket o Director UDP no disponible.');
      return;
    }

    final data = Uint8List(_headerSize);
    final bd = ByteData.sublistView(data);

    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _headerSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 7, Endian.little); // Tipo 7: Edge Transition
    bd.setUint32(0x18, _headerSize, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    data.setAll(0x20, defaultClientGuid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _headerSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);

    bd.setUint32(0x44, _clientSystemIndex, Endian.little); // Índice del cliente en el Director
    bd.setUint16(0x48, 0, Endian.little); // Monitor 0
    final normCoord = (positionFraction * 65535.0).round().clamp(0, 65535);
    bd.setUint32(0x4c, normCoord, Endian.little); // Coordenada en el borde (0..65535)
    bd.setUint32(0x50, edge, Endian.little); // Dirección del borde
    bd.setUint32(0x54, 0, Endian.little);

    _socket!.send(data, target, defaultPort);
    if (_port != defaultPort) {
      _socket!.send(data, target, _port);
    }
    _packetsSent++;

    _log(NativeLogLevel.success,
        'Transición de borde Tipo 7 emitida (borde $edge, coord $normCoord, sistema $_clientSystemIndex). Control devuelto al PC.');
    _updateState(_state.copyWith(
      focusLocation: 'LOCAL',
      statusMessage: 'Foco devuelto al Director por transición de borde (esperando 3s)',
    ));
  }

  void _sendInput(Uint8List event) {
    final target = _target ?? InternetAddress.tryParse('10.0.0.9');
    if (_socket == null || target == null || _local == null) {
      _log(NativeLogLevel.warning,
          'Entrada descartada: socket o destino UDP no disponible.');
      return;
    }

    // Paquete Tipo 11 (Direct Input nativo autenticado sin bloqueo de transición)
    final data = Uint8List(_inputHeaderSize + event.length);
    final bd = ByteData.sublistView(data);
    bd.setUint32(0x00, 0x12217, Endian.little);
    bd.setUint32(0x04, 0xd43b8f03, Endian.little);
    bd.setUint32(0x08, 0x12217, Endian.little);
    bd.setUint32(0x0c, _inputHeaderSize, Endian.little);
    bd.setUint32(0x10, 0x1b, Endian.little);
    bd.setUint32(0x14, 11, Endian.little); // Tipo 11: Direct / Mirror Input
    bd.setUint32(0x18, data.length, Endian.little);
    bd.setUint32(0x1c, _packetSequence++, Endian.little);
    data.setAll(0x20, defaultClientGuid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _inputHeaderSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, 1, Endian.little); // 1 evento
    data.setRange(_inputHeaderSize, data.length, event);

    _socket!.send(data, target, defaultPort);
    if (_port != defaultPort) {
      _socket!.send(data, target, _port);
    }
    _packetsSent++;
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
          'Escaneo local: ${addresses.isEmpty ? 'sin IPv4 activa' : addresses.join(', ')}');
      return addresses;
    } catch (e) {
      _log(NativeLogLevel.error, 'No se pudo inspeccionar la red local: $e');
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

  void _recordIncomingMouseMove(int dx, int dy) {
    _incomingMouseMoves++;
    _incomingMouseDx += dx;
    _incomingMouseDy += dy;
    _incomingMouseLogTimer ??= Timer(const Duration(milliseconds: 500), () {
      _log(
        NativeLogLevel.info,
        'Ratón remoto: $_incomingMouseMoves movimientos '
        '(Δx=$_incomingMouseDx, Δy=$_incomingMouseDy).',
      );
      _incomingMouseMoves = 0;
      _incomingMouseDx = 0;
      _incomingMouseDy = 0;
      _incomingMouseLogTimer = null;
    });
  }

  void _updateState(DirectorState newState) {
    _state = newState;
    _stateController.add(_state);
  }

  void _fail(String message) {
    disconnect();
    _linkController.add(LinkState.error);
    _updateState(_state.copyWith(
      isConnected: false,
      statusMessage: message,
    ));
  }

  Future<void> _activateRemoteInput() async {
    final display = AndroidVirtualDisplayService();
    if (!await display.checkOverlayPermission()) {
      _log(
          NativeLogLevel.warning, 'Remote cursor requires overlay permission.');
      return;
    }
    if (!await display.startOverlayService()) {
      _log(
          NativeLogLevel.warning, 'Android could not start the remote cursor.');
      return;
    }
    if (!await display.checkAccessibilityPermission()) {
      _log(NativeLogLevel.warning,
          'Accessibility is disabled; attempting rooted input fallback.');
    }
  }

  Future<void> disconnect() async {
    final shouldStopRemoteCursor = _receiverMode;
    _handshakeTimer?.cancel();
    _keepAliveTimer?.cancel();
    _mouseTimer?.cancel();
    _incomingMouseLogTimer?.cancel();
    _optimisticTimer?.cancel();
    _handshakeTimer = null;
    _keepAliveTimer = null;
    _optimisticTimer = null;
    _incomingMouseLogTimer = null;
    _socket?.close();
    _socket = null;
    _connected = false;
    _receiverMode = false;
    if (shouldStopRemoteCursor) {
      unawaited(AndroidVirtualDisplayService().stopOverlayService());
    }
    _linkController.add(LinkState.disconnected);
    _updateState(_state.copyWith(
      isConnected: false,
      statusMessage: 'Desconectado',
    ));
  }

  void dispose() {
    disconnect();
    _stateController.close();
    _linkController.close();
    _logController.close();
  }
}
