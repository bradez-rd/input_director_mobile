import 'dart:async';

import '../models/native_log_entry.dart';
import 'input_director_service.dart';

/// Ejecutor de secuencias de teclas de macros para Input Director sobre UDP nativo.
/// Interpreta la sintaxis oficial de Input Director (ej. "LeftWin:D|R|LeftWin:U|:W400|C|M|D|Enter")
/// y transmite los eventos de teclado Virtual Key directamente al puerto 31234.
class MacroRunner {
  static const Map<String, int> _namedKeys = {
    'CtrlBrk': 0x03,
    'BckSpce': 0x08,
    'Tab': 0x09,
    'Clear': 0x0C,
    'Enter': 0x0D,
    'Pause': 0x13,
    'CapsLock': 0x14,
    'Esc': 0x1B,
    'SpaceBar': 0x20,
    'PgUp': 0x21,
    'PgDn': 0x22,
    'End': 0x23,
    'Home': 0x24,
    'LeftArrow': 0x25,
    'UpArrow': 0x26,
    'RightArrow': 0x27,
    'DownArrow': 0x28,
    'Select': 0x29,
    'Print': 0x2A,
    'Execute': 0x2B,
    'PrintScr': 0x2C,
    'Insert': 0x2D,
    'Delete': 0x2E,
    'Help': 0x2F,
    'LeftWin': 0x5B,
    'RightWin': 0x5C,
    'Apps': 0x5D,
    'CompSleep': 0x5F,
    'Numlock': 0x90,
    'Scrolllock': 0x91,
    'LeftShift': 0x10,
    'RightShift': 0x10,
    'LeftCtrl': 0x11,
    'RightCtrl': 0x11,
    'LeftAlt': 0x12,
    'RightAlt': 0x12,
    'BrowserBack': 0xA6,
    'BrowserForward': 0xA7,
    'BrowserRefresh': 0xA8,
    'BrowserStop': 0xA9,
    'BrowserSearch': 0xAA,
    'BrowserFavorites': 0xAB,
    'BrowserStart': 0xAC,
    'VolumeMute': 0xAD,
    'VolumeDown': 0xAE,
    'VolumeUp': 0xAF,
    'NextTrack': 0xB0,
    'PrevTrack': 0xB1,
    'StopMedia': 0xB2,
    'PlayPause': 0xB3,
    'F1': 0x70,
    'F2': 0x71,
    'F3': 0x72,
    'F4': 0x73,
    'F5': 0x74,
    'F6': 0x75,
    'F7': 0x76,
    'F8': 0x77,
    'F9': 0x78,
    'F10': 0x79,
    'F11': 0x7A,
    'F12': 0x7B,
  };

  static int? _resolveVk(String keyName) {
    if (_namedKeys.containsKey(keyName)) {
      return _namedKeys[keyName];
    }
    if (keyName.length == 1) {
      final upper = keyName.toUpperCase();
      final code = upper.codeUnitAt(0);
      if ((code >= 0x41 && code <= 0x5A) || (code >= 0x30 && code <= 0x39)) {
        return code;
      }
    }
    return null;
  }

  static Future<void> executeSequence(
    String keySequence,
    InputDirectorService service,
  ) async {
    final tokens = keySequence.split('|');
    final heldKeys = <int>{};

    service.addLog(
      NativeLogLevel.info,
      'Ejecutando macro UDP: "$keySequence" (${tokens.length} pasos)',
    );

    for (final rawToken in tokens) {
      final token = rawToken.trim();
      if (token.isEmpty) continue;

      // 1. Pausa: :W<milisegundos>
      if (token.startsWith(':W')) {
        final ms = int.tryParse(token.substring(2)) ?? 100;
        await Future<void>.delayed(Duration(milliseconds: ms));
        continue;
      }

      // 2. Liberar todas las teclas sostenidas: :U
      if (token == ':U') {
        for (final vk in heldKeys) {
          service.key(vk, false);
        }
        heldKeys.clear();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        continue;
      }

      // 3. Tecla con modificador :D (KeyDown) o :U (KeyUp)
      if (token.endsWith(':D')) {
        final keyName = token.substring(0, token.length - 2);
        final vk = _resolveVk(keyName);
        if (vk != null) {
          service.key(vk, true);
          heldKeys.add(vk);
        } else {
          await service.sendText(keyName);
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
        continue;
      }

      if (token.endsWith(':U')) {
        final keyName = token.substring(0, token.length - 2);
        final vk = _resolveVk(keyName);
        if (vk != null) {
          service.key(vk, false);
          heldKeys.remove(vk);
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
        continue;
      }

      // 4. Tecla normal (Tap: Down + Up)
      final vk = _resolveVk(token);
      if (vk != null) {
        service.keyTap(vk);
      } else {
        await service.sendText(token);
      }
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }

    // Seguridad: asegurarse de que no quede ninguna tecla sostenida
    for (final vk in heldKeys) {
      service.key(vk, false);
    }
  }
}
