import 'dart:async';
import 'package:flutter/services.dart';

import '../models/android_display_info.dart';

class EdgeTransitionEvent {
  final int edge;
  final double positionFraction;
  const EdgeTransitionEvent({required this.edge, required this.positionFraction});
}

class AndroidVirtualDisplayService {
  static const MethodChannel _channel =
      MethodChannel('com.inputdirector.mobile/virtual_display');

  static final AndroidVirtualDisplayService _instance =
      AndroidVirtualDisplayService._internal();

  factory AndroidVirtualDisplayService() => _instance;

  final _edgeTransitionController = StreamController<EdgeTransitionEvent>.broadcast();
  Stream<EdgeTransitionEvent> get edgeTransitionStream =>
      _edgeTransitionController.stream;

  AndroidVirtualDisplayService._internal() {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
    } catch (_) {}
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onEdgeTransition') {
      final args = call.arguments as Map?;
      final edge = (args?['edge'] as num?)?.toInt() ?? 1;
      final pos = (args?['position'] as num?)?.toDouble() ?? 0.5;
      _edgeTransitionController
          .add(EdgeTransitionEvent(edge: edge, positionFraction: pos));
    }
  }

  AndroidDisplayInfo? _cachedDisplayInfo;
  AndroidDisplayInfo? get cachedDisplayInfo => _cachedDisplayInfo;

  /// 1. Detección de Pantalla
  Future<AndroidDisplayInfo> getDisplayInfo() async {
    try {
      final res = await _channel.invokeMethod<Map>('getDisplayInfo');
      final all = await getAllDisplays();
      if (res != null) {
        final map = Map<String, dynamic>.from(res);
        _cachedDisplayInfo = AndroidDisplayInfo.fromMap(map, all);
        return _cachedDisplayInfo!;
      }
    } catch (_) {}
    _cachedDisplayInfo = AndroidDisplayInfo.fallback();
    return _cachedDisplayInfo!;
  }

  Future<List<Map<String, dynamic>>> getAllDisplays() async {
    try {
      final list = await _channel.invokeListMethod<Map>('getAllDisplays');
      if (list != null) {
        return list.map((item) => Map<String, dynamic>.from(item)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// 2. Permisos del Sistema
  Future<bool> checkOverlayPermission() async {
    try {
      final allowed =
          await _channel.invokeMethod<bool>('checkOverlayPermission');
      return allowed ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  Future<bool> checkAccessibilityPermission() async {
    try {
      final allowed =
          await _channel.invokeMethod<bool>('checkAccessibilityPermission');
      return allowed ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestAccessibilityPermission() async {
    try {
      await _channel.invokeMethod('requestAccessibilityPermission');
    } catch (_) {}
  }

  /// 3. Control del Servicio de Superposición (Overlay)
  Future<bool> startOverlayService() async {
    try {
      final res = await _channel.invokeMethod<bool>('startOverlayService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stopOverlayService() async {
    try {
      final res = await _channel.invokeMethod<bool>('stopOverlayService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hideCursor() async {
    try {
      final res = await _channel.invokeMethod<bool>('hideCursor');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setDirectorEndpoint(String ip, int port, {int systemIndex = 0}) async {
    try {
      await _channel.invokeMethod('setDirectorEndpoint', {
        'ip': ip,
        'port': port,
        'systemIndex': systemIndex,
      });
    } catch (_) {}
  }

  Future<bool> isOverlayRunning() async {
    try {
      final res = await _channel.invokeMethod<bool>('isOverlayRunning');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isAccessibilityRunning() async {
    try {
      final res = await _channel.invokeMethod<bool>('isAccessibilityRunning');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> getReceiverMode() async {
    try {
      final enabled = await _channel.invokeMethod<bool>('getReceiverMode');
      return enabled ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setReceiverMode(bool enabled) async {
    try {
      await _channel
          .invokeMethod<bool>('setReceiverMode', {'enabled': enabled});
    } catch (_) {}
  }

  /// 4. Movimiento y Clics del Mouse Virtual
  Future<void> updateMousePosition(double dx, double dy,
      {double sensitivity = 1.0}) async {
    try {
      await _channel.invokeMethod('updateMousePosition', {
        'dx': dx,
        'dy': dy,
        'sensitivity': sensitivity,
      });
    } catch (_) {}
  }

  Future<void> setMousePosition(double x, double y) async {
    try {
      await _channel.invokeMethod('setMousePosition', {
        'x': x,
        'y': y,
      });
    } catch (_) {}
  }

  Future<void> mouseClick({bool isRightClick = false}) async {
    try {
      await _channel.invokeMethod('mouseClick', {
        'isRightClick': isRightClick,
      });
    } catch (_) {}
  }

  Future<void> mouseDoubleClick() async {
    try {
      await _channel.invokeMethod('mouseDoubleClick');
    } catch (_) {}
  }

  Future<void> mouseScroll(double dx, double dy) async {
    try {
      await _channel.invokeMethod('mouseScroll', {
        'dx': dx,
        'dy': dy,
      });
    } catch (_) {}
  }

  /// 5. Inyección de Texto y Acciones Globales
  Future<bool> injectText(String text) async {
    try {
      final res = await _channel.invokeMethod<bool>('injectText', {
        'text': text,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Entrega una tecla recibida desde Input Director a Android. En equipos
  /// rooteados utiliza `input keyevent`; para caracteres normales conserva un
  /// fallback de accesibilidad dentro del servicio nativo.
  Future<bool> injectVirtualKey(
    int virtualKey, {
    required int scanCode,
    required bool keyUp,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('injectVirtualKey', {
        'virtualKey': virtualKey,
        'scanCode': scanCode,
        'keyUp': keyUp,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> performGlobalAction(String action) async {
    try {
      final res = await _channel.invokeMethod<bool>('performGlobalAction', {
        'action': action,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 6. VirtualDisplay y Presentaciones
  Future<Map<String, dynamic>?> createVirtualDisplay({
    int width = 1280,
    int height = 720,
    int dpi = 240,
    String name = 'IDVirtualScreen',
  }) async {
    try {
      final res = await _channel.invokeMethod<Map>('createVirtualDisplay', {
        'width': width,
        'height': height,
        'dpi': dpi,
        'name': name,
      });
      if (res != null) return Map<String, dynamic>.from(res);
    } catch (_) {}
    return null;
  }

  Future<bool> showPresentation(int displayId, String title) async {
    try {
      final res = await _channel.invokeMethod<bool>('showPresentation', {
        'displayId': displayId,
        'title': title,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> dismissPresentation() async {
    try {
      await _channel.invokeMethod('dismissPresentation');
    } catch (_) {}
  }

  Future<void> releaseVirtualDisplay() async {
    try {
      await _channel.invokeMethod('releaseVirtualDisplay');
    } catch (_) {}
  }
}
