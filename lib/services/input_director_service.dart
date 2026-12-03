import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:logger/logger.dart';

import '../models/connection_mode.dart';
import '../models/director_macro.dart';
import '../models/director_profile.dart';
import '../models/director_state.dart';
import '../models/discovered_device.dart';
import '../models/native_log_entry.dart';
import '../models/paired_device.dart';
import 'android_virtual_display_service.dart';
import 'device_storage_service.dart';
import 'macro_runner.dart';
import 'native_udp_client.dart';

/// Servicio central que coordina la comunicación UDP nativa con múltiples equipos Input Director,
/// la persistencia de dispositivos vinculados, el descubrimiento automático en la red LAN,
/// la administración de foco, atajos y el control de ratón y teclado.
class InputDirectorService extends ChangeNotifier {
  final NativeUdpClient _native = NativeUdpClient();
  final DeviceStorageService _storage = DeviceStorageService();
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
  bool _isScanning = false;
  bool _isDisposed = false;

  final List<NativeLogEntry> _logs = [];
  final List<DirectorProfile> _profiles = [];
  final List<PairedDevice> _pairedDevices = [];

  StreamSubscription? _nativeStateSub;
  StreamSubscription? _nativeLinkSub;
  StreamSubscription? _discoveredSub;
  StreamSubscription<EdgeTransitionEvent>? _edgeTransitionSub;
  Timer? _logNotifyTimer;

  LinkState get linkState => _linkState;
  DirectorState get state => _state;
  bool get isConnected => _native.connected;
  int get connectedDevicesCount => _native.connectedCount;
  bool get isScanning => _isScanning;

  // Sesiones activas y dispositivos vinculados
  List<PairedDevice> get pairedDevices => List.unmodifiable(_pairedDevices);
  List<DiscoveredDevice> get discoveredDevices => _native.discoveredDevices;
  List<DeviceSession> get activeSessions => _native.activeSessions;
  String? get focusedSessionId => _native.focusedSessionId;
  bool get isMirrored => _native.isMirrored;

  /// Indica si el usuario está dirigiendo activamente una máquina remota
  bool get isRemotelyDirecting =>
      _native.connected && (_native.isMirrored || _native.focusedSessionId != null);

  /// Nombre del equipo remoto actualmente en foco
  String get currentFocusDisplayName {
    if (_native.isMirrored) return 'Modo Espejo (Todos)';
    final focused = _native.focusedSession;
    if (focused != null) return focused.displayName;
    if (_state.hostName.isNotEmpty) return _state.hostName;
    return 'Ninguno';
  }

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
    _initService();
  }

  Future<void> _initService() async {
    _nativeStateSub = _native.stateStream.listen((state) {
      _state = state;
      _syncPairedDevicesStatus();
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
      _throttleLogNotification();
    });

    _discoveredSub = _native.discoveredStream.listen((_) {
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

    // Cargar configuraciones persistentes y lista de dispositivos vinculados
    await _loadPersistedData();

    // Auto-recuperar modo receptor si estaba configurado
    unawaited(_restoreReceiverMode());

    // Auto-reconectar / comprobar dispositivos previamente configurados al iniciar
    if (_autoReconnect && _pairedDevices.isNotEmpty) {
      unawaited(_autoConnectSavedDevices());
    }

    // Iniciar escaneo pasivo de red
    unawaited(scanNetwork());
  }

  Future<void> _loadPersistedData() async {
    final settings = await _storage.loadAppSettings();
    _mouseSensitivity = settings['mouseSensitivity'] as double? ?? 1.6;
    _scrollSensitivity = settings['scrollSensitivity'] as double? ?? 1.0;
    _invertScroll = settings['invertScroll'] as bool? ?? false;
    _keepAliveSeconds = settings['keepAliveSeconds'] as int? ?? 2;
    _autoReconnect = settings['autoReconnect'] as bool? ?? true;
    _clientName = settings['clientName'] as String? ?? 'TABLET-ID';
    _host = settings['lastHost'] as String? ?? '';
    _port = settings['lastPort'] as int? ?? NativeUdpClient.defaultPort;

    _native.setClientName(_clientName);
    _native.setKeepAlive(_keepAliveSeconds);

    final savedDevices = await _storage.loadPairedDevices();
    _pairedDevices.clear();
    _pairedDevices.addAll(savedDevices);
    await _refreshIncomingHosts();
    notifyListeners();
  }

  Future<void> _refreshIncomingHosts() async {
    final addresses = <String>{};
    for (final device in _pairedDevices) {
      final parsed = InternetAddress.tryParse(device.host);
      if (parsed != null) {
        if (parsed.type == InternetAddressType.IPv4) addresses.add(parsed.address);
        continue;
      }
      try {
        final resolved = await InternetAddress.lookup(
          device.host, type: InternetAddressType.IPv4);
        addresses.addAll(resolved.map((address) => address.address));
      } on SocketException {
        addLog(NativeLogLevel.warning,
            'No se pudo resolver el equipo vinculado ${device.name}.');
      }
    }
    _native.setAllowedIncomingHosts(addresses);
  }

  Future<void> _autoConnectSavedDevices() async {
    addLog(NativeLogLevel.info,
        'Recuperando conexiones previamente configuradas...');
    for (final device in _pairedDevices) {
      if (device.autoConnect) {
        if (device.host == '127.0.0.1' ||
            device.host == '0.0.0.0' ||
            device.name == 'TABLET-ID' ||
            device.name == _clientName) {
          continue;
        }
        unawaited(connectNative(
          device.host,
          port: device.port,
          clientName: device.clientName,
          targetHostName: device.name,
        ));
      }
    }
  }

  void _syncPairedDevicesStatus() {
    for (int i = 0; i < _pairedDevices.length; i++) {
      final dev = _pairedDevices[i];
      final key = '${dev.host}:${dev.port}';
      final isConnected = _native.activeSessions.any((s) => s.id == key && s.isConnected);
      final isOnline = isConnected ||
          _native.discoveredDevices.any((d) => d.host == dev.host);
      _pairedDevices[i] = dev.copyWith(
        isConnected: isConnected,
        isOnline: isOnline,
      );
    }
  }

  /// Maneja la vuelta a primer plano de la app Android (AppLifecycleState.resumed)
  Future<void> handleAppResumed() async {
    addLog(NativeLogLevel.info,
        'Aplicación en primer plano. Verificando estado de red y sesiones...');
    await _native.reopenSocketIfNeeded();
    for (final device in _pairedDevices) {
      if (device.autoConnect) {
        if (device.host == '127.0.0.1' ||
            device.host == '0.0.0.0' ||
            device.name == 'TABLET-ID' ||
            device.name == _clientName) {
          continue;
        }
        final key = '${device.host}:${device.port}';
        final isConnected =
            _native.activeSessions.any((s) => s.id == key && s.isConnected);
        if (!isConnected) {
          unawaited(connectNative(
            device.host,
            port: device.port,
            clientName: device.clientName,
            targetHostName: device.name,
          ));
        }
      }
    }
    _native.refreshSessions();
  }

  /// Reintenta activamente la conexión con los dispositivos vinculados o el host configurado
  Future<void> retryConnection() async {
    addLog(NativeLogLevel.info,
        'Reintentando conexión con dispositivos vinculados...');
    await _native.reopenSocketIfNeeded();

    bool attempted = false;
    for (final device in _pairedDevices) {
      if (device.host == '127.0.0.1' ||
          device.host == '0.0.0.0' ||
          device.name == 'TABLET-ID' ||
          device.name == _clientName) {
        continue;
      }
      attempted = true;
      unawaited(connectNative(
        device.host,
        port: device.port,
        clientName: device.clientName,
        targetHostName: device.name,
      ));
    }

    if (!attempted && _host.isNotEmpty && _host != '0.0.0.0' && _host != '127.0.0.1') {
      unawaited(connectNative(
        _host,
        port: _port,
        clientName: _clientName,
        targetHostName: _targetHostName,
      ));
    }

    _native.refreshSessions();
    notifyListeners();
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

  // =========================================================================
  // GESTIÓN DE DISPOSITIVOS VINCULADOS (PERSISTENCIA: GUARDAR / EDITAR / ELIMINAR)
  // =========================================================================

  Future<void> addPairedDevice(PairedDevice device) async {
    // Evitar registrar la propia tablet o direcciones inválidas
    if (device.host == '0.0.0.0' ||
        device.name == 'TABLET-ID' ||
        (device.name.isNotEmpty && device.name == _clientName)) {
      return;
    }

    final isEphemeral =
        device.port >= 49152 && device.port <= 65535;
    final cleanPort =
        isEphemeral ? NativeUdpClient.defaultPort : device.port;
    final preservedId = (device.id.isNotEmpty && !device.id.contains('_'))
        ? device.id
        : device.host;
    final normalized = device.copyWith(id: preservedId, port: cleanPort);

    final existingIndex = _pairedDevices
        .indexWhere((d) => d.host == normalized.host || d.id == normalized.id);
    if (existingIndex >= 0) {
      _pairedDevices[existingIndex] = normalized;
    } else {
      _pairedDevices.add(normalized);
    }
    await _storage.savePairedDevices(_pairedDevices);
    await _refreshIncomingHosts();
    addLog(NativeLogLevel.success,
        'Dispositivo "${normalized.name}" (${normalized.host}:${normalized.port}) guardado en almacenamiento persistente.');
    notifyListeners();
  }

  Future<void> updatePairedDevice(PairedDevice device) async {
    await addPairedDevice(device);
  }

  Future<void> deletePairedDevice(String id) async {
    final dev = _pairedDevices.firstWhere((d) => d.id == id,
        orElse: () => const PairedDevice(id: '', name: '', host: ''));
    if (dev.host.isNotEmpty) {
      await disconnectFromDevice(dev.host, port: dev.port);
    }
    _pairedDevices.removeWhere((d) => d.id == id);
    await _storage.savePairedDevices(_pairedDevices);
    await _refreshIncomingHosts();
    addLog(NativeLogLevel.info, 'Dispositivo eliminado de la lista de guardados.');
    notifyListeners();
  }

  // =========================================================================
  // CONEXIÓN Y ADMINISTRACIÓN MULTIDISPOSITIVO (3 O MÁS DISPOSITIVOS)
  // =========================================================================

  Future<void> connectNative(
    String host, {
    int port = NativeUdpClient.defaultPort,
    String clientName = 'TABLET-ID',
    String targetHostName = '',
  }) async {
    if (kIsWeb) {
      _linkState = LinkState.error;
      _state = _state.copyWith(
        isConnected: false,
        statusMessage:
            'UDP nativo no está disponible en navegadores. Usa la app Android.',
      );
      notifyListeners();
      return;
    }

    // Normalizar puerto si es un puerto dinámico efímero del SO (49152-65535)
    final isEphemeral = port >= 49152 && port <= 65535;
    final cleanPort =
        isEphemeral ? NativeUdpClient.defaultPort : port;

    // Evitar auto-conexión a la propia tablet
    if (host == '0.0.0.0' ||
        targetHostName == 'TABLET-ID' ||
        (targetHostName.isNotEmpty && targetHostName == clientName)) {
      return;
    }

    _host = host;
    _port = cleanPort;
    _clientName = clientName;
    _targetHostName = targetHostName;

    // Guardar último host y puerto para persistencia
    unawaited(_storage.saveAppSettings(
        lastHost: host, lastPort: cleanPort, clientName: clientName));

    // Agregar o actualizar automáticamente a dispositivos guardados (clave única = host)
    final existing =
        _pairedDevices.where((d) => d.host == host).firstOrNull;
    final deviceName = targetHostName.isNotEmpty
        ? targetHostName
        : (existing?.name ?? 'PC $host');

    final pairedDev = PairedDevice(
      id: existing?.id ?? host,
      name: deviceName,
      host: host,
      port: cleanPort,
      clientName: clientName,
      lastConnected: DateTime.now(),
      autoConnect: existing?.autoConnect ?? true,
      isConnected: false,
      isOnline: false,
    );
    await addPairedDevice(pairedDev);

    final requestSent = await _native.connectDevice(
      host,
      port: cleanPort,
      clientName: clientName,
      targetHostName: targetHostName,
      setFocus: true,
    );
    if (!requestSent) {
      addLog(NativeLogLevel.error,
          'No se pudo iniciar la conexión con $host:$cleanPort.');
    }

    // Actualizar endpoint en el inyector rápido nativo de Android
    unawaited(AndroidVirtualDisplayService()
        .setDirectorEndpoint(host, cleanPort));
    notifyListeners();
  }

  Future<void> disconnectFromDevice(String host, {int port = NativeUdpClient.defaultPort}) async {
    await _native.disconnectDevice(host, port: port);
    _syncPairedDevicesStatus();
    notifyListeners();
  }

  /// Cambia el foco de control a un equipo específico o 'LOCAL' o 'MIRRORED'
  void switchFocusToDevice(String? sessionId) {
    _native.switchActiveFocus(sessionId);
    notifyListeners();
  }

  void setMirrorMode(bool enabled) {
    _native.setMirrorMode(enabled);
    addLog(NativeLogLevel.info,
        'Modo Espejo ${enabled ? "activado: entrada replicada en todos los equipos" : "desactivado"}.');
    notifyListeners();
  }

  /// Escanea la red local para descubrir dispositivos automáticamente (Tipo 40 / 41)
  Future<void> scanNetwork() async {
    if (_isScanning) return;
    _isScanning = true;
    notifyListeners();

    try {
      await _native.scanNetwork();
      await Future<void>.delayed(const Duration(seconds: 2));
    } finally {
      _isScanning = false;
      _syncPairedDevicesStatus();
      notifyListeners();
    }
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

    // Persistir configuración
    unawaited(_storage.saveAppSettings(
      mouseSensitivity: _mouseSensitivity,
      scrollSensitivity: _scrollSensitivity,
      invertScroll: _invertScroll,
      keepAliveSeconds: _keepAliveSeconds,
      autoReconnect: _autoReconnect,
      clientName: _clientName,
      lastHost: _host,
      lastPort: _port,
    ));

    notifyListeners();
  }

  void setSensitivity(double value) {
    _mouseSensitivity = value;
    unawaited(_storage.saveAppSettings(mouseSensitivity: value));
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
        'Estado: ${_native.connected ? "Conectado (${_native.connectedCount} equipos)" : "Desconectado"}');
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
      await AndroidVirtualDisplayService().hideCursor();
      await AndroidVirtualDisplayService().stopOverlayService();
      addLog(
        NativeLogLevel.info,
        'Modo receptor desactivado: la tablet no acepta control remoto y el cursor se limpió.',
      );
    }
    notifyListeners();
  }

  Future<void> disconnect() async {
    await _native.disconnect();
    _receiverMode = false;
    await AndroidVirtualDisplayService().setReceiverMode(false);
    await AndroidVirtualDisplayService().hideCursor();
    await AndroidVirtualDisplayService().stopOverlayService();

    _linkState = LinkState.disconnected;
    _state = _state.copyWith(
      isConnected: false,
      latencyMs: 0,
      statusMessage: 'Desconectado',
    );
    _syncPairedDevicesStatus();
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

  void executeMacro(DirectorMacro macro) {
    MacroRunner.executeSequence(macro.keySequence, this);
  }

  Future<void> refreshProfiles() async {
    await scanNetwork();
    notifyListeners();
  }

  void switchControlToLocal() {
    addLog(
      NativeLogLevel.info,
      'Retornando foco al Director local / control local (Ctrl + Alt + Home)',
    );
    sendShortcut([0x11, 0x12], 0x24);
    _native.sendEdgeTransition(edge: 1, positionFraction: 0.5);
    _native.switchActiveFocus(null);
    _state = _state.copyWith(focusLocation: 'LOCAL', isMirrored: false);
    notifyListeners();
  }

  void switchControlToClient(String client) {
    addLog(
      NativeLogLevel.info,
      'Cambiando foco de control a "$client"',
    );
    final session = _native.activeSessions.where((s) => s.displayName.toLowerCase() == client.toLowerCase() || s.address.address == client).firstOrNull;
    if (session != null) {
      _native.switchActiveFocus(session.id);
    } else {
      _state = _state.copyWith(focusLocation: client, isMirrored: false);
    }
    notifyListeners();
  }

  void switchToMirrorMode() {
    final nextMirrored = !_native.isMirrored;
    setMirrorMode(nextMirrored);
  }

  void switchToProfile(String profile) {
    addLog(
      NativeLogLevel.info,
      'Perfil activo establecido a "$profile"',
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

  void toggleID() {
    addLog(
      NativeLogLevel.info,
      'Conmutando Input Director On/Off via UDP nativo (Ctrl + Alt + Pause)',
    );
    sendShortcut([0x11, 0x12], 0x13);
    _state = _state.copyWith(isEnabled: !_state.isEnabled);
    notifyListeners();
  }

  void _throttleLogNotification() {
    if (_isDisposed) return;
    if (_logNotifyTimer?.isActive ?? false) return;
    _logNotifyTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_isDisposed) notifyListeners();
    });
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _logNotifyTimer?.cancel();
    _nativeStateSub?.cancel();
    _nativeLinkSub?.cancel();
    _discoveredSub?.cancel();
    _edgeTransitionSub?.cancel();
    _native.dispose();
    super.dispose();
  }
}
