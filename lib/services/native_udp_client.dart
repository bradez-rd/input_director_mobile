import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../models/connection_mode.dart';
import '../models/director_state.dart';
import '../models/native_log_entry.dart';

class NativeUdpClient {
  static const int defaultPort = 31234;
  static const int _headerSize = 0x8c;
  static const int _inputHeaderSize = 96; // 0x60 para paquetes de entrada directa Tipo 11

  final _stateController = StreamController<DirectorState>.broadcast();
  final _linkController = StreamController<LinkState>.broadcast();
  final _logController = StreamController<NativeLogEntry>.broadcast();
  final _random = Random.secure();

  RawDatagramSocket? _socket;
  Timer? _handshakeTimer;
  Timer? _keepAliveTimer;
  Timer? _mouseTimer;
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

  late final Uint8List _guid;
  bool _connected = false;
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

  /// GUID auténtico de Director registrado en Input Director
  static final Uint8List defaultDirectorGuid = Uint8List.fromList([
    0xf7, 0x46, 0xd7, 0xe7, 0x66, 0xfa, 0xa7, 0x42,
    0xa3, 0xc6, 0x35, 0xec, 0xd3, 0xcc, 0x6d, 0x76,
  ]);

  int _sessionId = 0x55aa1234;
  int get sessionId => _sessionId;

  NativeUdpClient({Uint8List? customGuid}) {
    if (customGuid != null && customGuid.length == 16) {
      _guid = Uint8List.fromList(customGuid);
    } else {
      _guid = Uint8List.fromList(defaultDirectorGuid);
    }
  }

  Future<void> connect(
    String host, {
    int port = defaultPort,
    String clientName = 'TABLET-ID',
    String targetHostName = '',
  }) async {
    await disconnect();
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
            statusMessage: 'Enlace UDP activo hacia ${_target!.address}:$_port (modo directo)',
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

  void _onSocket(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    Datagram? datagram;
    while ((datagram = _socket?.receive()) != null) {
      _packetsReceived++;
      final data = datagram!.data;
      if (data.length < _headerSize || !_validHeader(data)) {
        _log(NativeLogLevel.warning,
            'Paquete UDP ignorado: cabecera no reconocida (${data.length} bytes).');
        continue;
      }
      if (_target != null && datagram.address.address != _target!.address) {
        _log(NativeLogLevel.warning,
            'Paquete ignorado desde ${datagram.address.address}: host distinto al configurado.');
        continue;
      }
      final bd = ByteData.sublistView(data);
      final type = bd.getUint32(0x14, Endian.little);
      _log(NativeLogLevel.info,
          'Paquete nativo recibido: tipo $type (${data.length} bytes).');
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
      }
    }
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

  void sendText(String text) {
    for (final rune in text.runes) {
      _sendInput(_unicodeEvent(rune, keyUp: false));
      _sendInput(_unicodeEvent(rune, keyUp: true));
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
    bd.setUint32(24, 0x80007e2b, Endian.little); // Tag Input Director dwExtraInfo
    return event;
  }

  Uint8List _keyboardEvent(int virtualKey, {required int flags}) {
    final event = Uint8List(28);
    final bd = ByteData.sublistView(event);
    bd.setUint32(0, 1, Endian.little); // KEYBOARD
    bd.setUint16(4, virtualKey, Endian.little);
    bd.setUint16(6, 0, Endian.little);
    bd.setUint32(8, flags, Endian.little);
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
    bd.setUint32(24, 0x80007e2b, Endian.little);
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

  void _sendInput(Uint8List event) {
    if (_socket == null || _target == null || _local == null) {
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
    data.setAll(0x20, _guid);
    data.setAll(0x30, _local!.rawAddress);
    bd.setUint32(0x34, _socket?.port ?? defaultPort, Endian.little);
    bd.setUint32(0x38, _inputHeaderSize, Endian.little);
    bd.setUint32(0x3c, 0, Endian.little);
    bd.setUint32(0x44, 1, Endian.little); // 1 evento
    bd.setUint16(0x48, 0, Endian.little);
    bd.setUint16(0x4a, 0, Endian.little);
    bd.setUint32(0x4c, 0, Endian.little);
    data.setAll(_inputHeaderSize, event);

    if (_send(data)) {
      final eventType = ByteData.sublistView(event).getUint32(0, Endian.little);
      _log(NativeLogLevel.info,
          'Paquete INPUT Tipo 11 transmitido (tipo ${eventType == 0 ? 'ratón' : 'teclado'}).');
    }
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

  Future<void> disconnect() async {
    _handshakeTimer?.cancel();
    _keepAliveTimer?.cancel();
    _mouseTimer?.cancel();
    _optimisticTimer?.cancel();
    _handshakeTimer = null;
    _keepAliveTimer = null;
    _optimisticTimer = null;
    _socket?.close();
    _socket = null;
    _connected = false;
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
