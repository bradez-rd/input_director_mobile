import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:logger/logger.dart';

import '../models/connection_mode.dart';
import '../models/director_macro.dart';
import '../models/director_profile.dart';
import '../models/director_state.dart';
import '../models/native_log_entry.dart';
import 'android_virtual_display_service.dart';
import 'macro_runner.dart';
import 'native_udp_client.dart';

/// The application provides native UDP communication with Input Director on port 31234
/// along with system profiles, macros, monitor layout, and virtual screen controls.
class InputDirectorService extends ChangeNotifier {
  final NativeUdpClient _native = NativeUdpClient();
  final Logger _diagnosticLogger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 3,
      lineLength: 120,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
  );

  LinkState _linkState = LinkState.disconnected;
  DirectorState _state = DirectorState.initial();

  // Configuraciones del usuario
  String _host = '';
  int _port = NativeUdpClient.defaultPort;
  String _clientName = 'TABLET-ID';
  String _targetHostName = '';
  double _mouseSensitivity = 1.6;
  double _scrollSensitivity = 1.0;
  bool _invertScroll = false;
  int _keepAliveSeconds = 2;
  bool _autoReconnect = true;
  bool _receiverMode = false;

  final List<NativeLogEntry> _logs = [];
  final List<DirectorProfile> _profiles = [DirectorProfile.sample()];
  StreamSubscription? _nativeStateSub;
  StreamSubscription? _nativeLinkSub;
  StreamSubscription<EdgeTransitionEvent>? _edgeTransitionSub;

  LinkState get linkState => _linkState;
  DirectorState get state => _state;
  bool get isConnected => _state.isConnected;

  // Getters de configuración
  String get host => _host;
  int get port => _port;
  String get clientName => _clientName;
  String get targetHostName => _targetHostName;
  double get mouseSensitivity => _mouseSensitivity;
  double get scrollSensitivity => _scrollSensitivity;
  bool get invertScroll => _invertScroll;
  int get keepAliveSeconds => _keepAliveSeconds;
  bool get autoReconnect => _autoReconnect;
  bool get receiverMode => _receiverMode;

  // Métricas de paquetes UDP
  int get packetsSent => _native.packetsSent;
  int get packetsReceived => _native.packetsReceived;

  List<NativeLogEntry> get logs => List.unmodifiable(_logs);
  List<DirectorProfile> get profiles => List.unmodifiable(_profiles);

  InputDirectorService() {
    _nativeStateSub = _native.stateStream.listen((state) {
      _state = state;
      notifyListeners();
    });
    _nativeLinkSub = _native.linkStream.listen((linkState) {
      _linkState = linkState;
      notifyListeners();
    });
    _native.logStream.listen((entry) {
      _logs.insert(0, entry);
      if (_logs.length > 500) _logs.removeLast();
      _writeDiagnosticLog(entry);
      notifyListeners();
    });
    _edgeTransitionSub = AndroidVirtualDisplayService()
        .edgeTransitionStream
        .listen((event) {
      addLog(
        NativeLogLevel.info,
        'Borde de pantalla alcanzado (borde ${event.edge}). Devolviendo cursor al PC.',
      );
      _native.sendEdgeTransition(
        edge: event.edge,
        positionFraction: event.positionFraction,
      );
    });
    unawaited(_restoreReceiverMode());
    // Esta aplicación funciona como control remoto directo. No anunciamos la
    // tablet como "Client System" al iniciar: hacerlo permite que el Director
    // transfiera el foco del mouse físico a Android al cruzar un borde.
  }

  void _writeDiagnosticLog(NativeLogEntry entry) {
    switch (entry.level) {
      case NativeLogLevel.success:
      case NativeLogLevel.info:
        _diagnosticLogger.i(entry.message);
      case NativeLogLevel.warning:
        _diagnosticLogger.w(entry.message);
      case NativeLogLevel.error:
        _diagnosticLogger.e(entry.message);
    }
  }

  Future<void> _restoreReceiverMode() async {
    if (!await AndroidVirtualDisplayService().getReceiverMode()) return;
    _receiverMode = true;
    await _native.startServer(clientName: _clientName);
    addLog(NativeLogLevel.info,
        'Modo receptor restaurado: el Director puede controlar Android.');
    notifyListeners();
  }

  void updateSettings({
    String? host,
    int? port,
    String? clientName,
    String? targetHostName,
    double? mouseSensitivity,
    double? scrollSensitivity,
    bool? invertScroll,
    int? keepAliveSeconds,
    bool? autoReconnect,
  }) {
    if (host != null) _host = host;
    if (port != null) _port = port;
    if (clientName != null) {
      _clientName = clientName;
      _native.setClientName(clientName);
    }
    if (targetHostName != null) _targetHostName = targetHostName;
    if (mouseSensitivity != null) _mouseSensitivity = mouseSensitivity;
    if (scrollSensitivity != null) _scrollSensitivity = scrollSensitivity;
    if (invertScroll != null) _invertScroll = invertScroll;
    if (keepAliveSeconds != null) {
      _keepAliveSeconds = keepAliveSeconds;
      _native.setKeepAlive(keepAliveSeconds);
    }
    if (autoReconnect != null) _autoReconnect = autoReconnect;
    notifyListeners();
  }

  void setSensitivity(double value) {
    _mouseSensitivity = value;
    notifyListeners();
  }

  void addLog(NativeLogLevel level, String message) {
    _native.logUserMessage(level, message);
  }

  String exportLogsText() {
    final buffer = StringBuffer();
    buffer.writeln('# Input Director Mobile - Registro de Diagnóstico');
    buffer.writeln('Fecha de exportación: ${DateTime.now().toIso8601String()}');
    buffer.writeln(
        'Estado: ${_state.isConnected ? "Conectado" : "Desconectado"}');
    buffer.writeln(
        'Paquetes: $packetsSent enviados / $packetsReceived recibidos');
    buffer.writeln('----------------------------------------------------');
    for (final entry in _logs) {
      final levelStr = entry.level.name.toUpperCase().padRight(7);
      final t = entry.timestamp;
      final timeStr =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}.${t.millisecond.toString().padLeft(3, '0')}';
      buffer.writeln('[$timeStr] [$levelStr] ${entry.message}');
    }
    return buffer.toString();
  }

  Future<void> connectNative(
    String host, {
    int port = NativeUdpClient.defaultPort,
    String clientName = 'TABLET-ID',
  }) {
    _receiverMode = false;
    if (kIsWeb) {
      _linkState = LinkState.error;
      _state = _state.copyWith(
        isConnected: false,
        statusMessage:
            'UDP nativo no está disponible en navegadores. Usa la app Android.',
      );
      notifyListeners();
      return Future.value();
    }
    return _native.connect(host, port: port, clientName: clientName);
  }

  /// Habilita el modo cliente de forma explícita. Al abrir la aplicación
  /// permanece apagado, para que el cursor del PC no salte a Android.
  Future<void> setReceiverMode(bool enabled) async {
    if (enabled == _receiverMode) return;

    await _native.disconnect();
    _receiverMode = enabled;
    await AndroidVirtualDisplayService().setReceiverMode(enabled);
    if (enabled) {
      await _native.startServer(clientName: _clientName);
      addLog(
        NativeLogLevel.info,
        'Modo receptor activado: el Director puede enviar entrada a Android.',
      );
    } else {
      addLog(
        NativeLogLevel.info,
        'Modo receptor desactivado: la tablet ya no acepta transiciones del Director.',
      );
    }
    notifyListeners();
  }

  Future<void> disconnect() async {
    await _native.disconnect();
    _receiverMode = false;
    await AndroidVirtualDisplayService().setReceiverMode(false);
    _linkState = LinkState.disconnected;
    _state = _state.copyWith(
      isConnected: false,
      latencyMs: 0,
      statusMessage: 'Desconectado',
    );
    notifyListeners();
  }

  void queueMouseMove(Offset delta) =>
      _native.queueMouseMove(delta, sensitivity: _mouseSensitivity);

  void mouseClick(String button, {int count = 1}) =>
      _native.click(button, count: count);

  void mouseScroll(int delta) {
    final effective =
        (_scrollSensitivity * (_invertScroll ? -delta : delta)).round();
    _native.scroll(effective);
  }

  void keyTap(int vkCode) => _native.keyTap(vkCode);

  void key(int vkCode, bool down) => _native.key(vkCode, down: down);

  void sendShortcut(List<int> modifiers, int vkCode) {
    for (final modifier in modifiers) {
      _native.key(modifier, down: true);
    }
    _native.keyTap(vkCode);
    for (final modifier in modifiers.reversed) {
      _native.key(modifier, down: false);
    }
  }

  Future<void> sendText(String text) => _native.sendText(text);

  Future<List<String>> inspectLocalNetwork() => _native.inspectLocalNetwork();

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  /// Ejecuta una macro analizando su secuencia de teclas (KeySequence)
  /// y transmitiendo las pulsaciones Virtual Key y pausas directamente por UDP nativo.
  void executeMacro(DirectorMacro macro) {
    MacroRunner.executeSequence(macro.keySequence, this);
  }

  Future<void> refreshProfiles() async {
    notifyListeners();
  }

  /// Retorna el foco al PC Director mediante el atajo global de Input Director (Ctrl+Alt+Home) y paquete de transición Tipo 7.
  void switchControlToLocal() {
    addLog(
      NativeLogLevel.info,
      'Retornando foco al Director via UDP nativo (Ctrl + Alt + Home / Tipo 7)',
    );
    sendShortcut([0x11, 0x12], 0x24);
    _native.sendEdgeTransition(edge: 1, positionFraction: 0.5);
    _state = _state.copyWith(focusLocation: 'LOCAL', isMirrored: false);
    notifyListeners();
  }

  /// Conmuta foco a un cliente enviando evento UDP.
  void switchControlToClient(String client) {
    addLog(
      NativeLogLevel.info,
      'Solicitud de cambio a cliente "$client" emitida por UDP',
    );
    _state = _state.copyWith(focusLocation: client, isMirrored: false);
    notifyListeners();
  }

  /// Conmuta el Modo Espejo enviando el atajo global de Input Director (Ctrl+Alt+M) por UDP nativo.
  void switchToMirrorMode() {
    final nextMirrored = !_state.isMirrored;
    addLog(
      NativeLogLevel.info,
      'Conmutando Modo Espejo via UDP nativo (Ctrl + Alt + M)',
    );
    sendShortcut([0x11, 0x12], 0x4D);
    _state = _state.copyWith(
      focusLocation: nextMirrored ? 'MIRRORED' : 'LOCAL',
      isMirrored: nextMirrored,
    );
    notifyListeners();
  }

  void switchToProfile(String profile) {
    addLog(
      NativeLogLevel.info,
      'Perfil activo establecido a "$profile" en cliente móvil',
    );
    _state = _state.copyWith(activeProfile: profile);
    notifyListeners();
  }

  void toggleTransitions(bool enable) {
    addLog(
      NativeLogLevel.info,
      'Transición de bordes: ${enable ? "activada" : "desactivada"}',
    );
    notifyListeners();
  }

  /// Alterna habilitación de Input Director mediante atajo global (Ctrl+Alt+Pause) por UDP nativo.
  void toggleID() {
    addLog(
      NativeLogLevel.info,
      'Conmutando Input Director On/Off via UDP nativo (Ctrl + Alt + Pause)',
    );
    sendShortcut([0x11, 0x12], 0x13);
    _state = _state.copyWith(isEnabled: !_state.isEnabled);
    notifyListeners();
  }

  @override
  void dispose() {
    _nativeStateSub?.cancel();
    _nativeLinkSub?.cancel();
    _edgeTransitionSub?.cancel();
    _native.dispose();
    super.dispose();
  }
}
