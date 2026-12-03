import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/paired_device.dart';

class DeviceStorageService {
  static const String _keyDevices = 'input_director_paired_devices';
  static const String _keyMouseSensitivity = 'mouse_sensitivity';
  static const String _keyScrollSensitivity = 'scroll_sensitivity';
  static const String _keyInvertScroll = 'invert_scroll';
  static const String _keyKeepAlive = 'keep_alive_seconds';
  static const String _keyAutoReconnect = 'auto_reconnect';
  static const String _keyDefaultClientName = 'default_client_name';
  static const String _keyLastHost = 'last_host';
  static const String _keyLastPort = 'last_port';

  static final DeviceStorageService _instance = DeviceStorageService._internal();
  factory DeviceStorageService() => _instance;
  DeviceStorageService._internal();

  Future<List<PairedDevice>> loadPairedDevices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyDevices);
      if (jsonString == null || jsonString.isEmpty) {
        return [];
      }
      final List<dynamic> decoded = jsonDecode(jsonString) as List<dynamic>;
      final rawList = decoded
          .map((item) => PairedDevice.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();

      // Normalizar y consolidar dispositivos por IP:
      // El puerto correcto para la conexión normal es 31234. Si un equipo se guardó previamente
      // con un puerto efímero dinámico del SO (rango >= 40000, ej. 50528) o si hay entradas duplicadas
      // para la misma IP, consolidarlas en una sola con el puerto correcto 31234 y el nombre más descriptivo.
      final Map<String, PairedDevice> byHost = {};
      bool neededCleanup = false;

      for (final dev in rawList) {
        final hostKey = dev.host;

        // Ignorar si es la propia tablet o dirección inválida
        if (hostKey == '0.0.0.0' || dev.name == 'TABLET-ID') {
          neededCleanup = true;
          continue;
        }

        final isEphemeral = dev.port >= 49152 && dev.port <= 65535;
        final cleanPort = isEphemeral ? 31234 : dev.port;
        if (isEphemeral) neededCleanup = true;

        final preservedId = dev.id.isNotEmpty ? dev.id : hostKey;
        if (!byHost.containsKey(hostKey)) {
          byHost[hostKey] = dev.copyWith(id: preservedId, port: cleanPort);
        } else {
          neededCleanup = true;
          final existing = byHost[hostKey]!;
          final bestName = (existing.name.startsWith('PC ') && !dev.name.startsWith('PC '))
              ? dev.name
              : existing.name;
          final bestPort = (existing.port == 31234 || cleanPort == 31234) ? 31234 : existing.port;
          byHost[hostKey] = existing.copyWith(
            id: existing.id.isNotEmpty ? existing.id : hostKey,
            name: bestName,
            port: bestPort,
            autoConnect: existing.autoConnect || dev.autoConnect,
          );
        }
      }

      final result = byHost.values.toList();
      if (neededCleanup) {
        await savePairedDevices(result);
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  Future<void> savePairedDevices(List<PairedDevice> devices) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(devices.map((d) => d.toJson()).toList());
      await prefs.setString(_keyDevices, encoded);
    } catch (_) {}
  }

  Future<void> addOrUpdatePairedDevice(PairedDevice device) async {
    final devices = await loadPairedDevices();
    final isEphemeral = device.port >= 49152 && device.port <= 65535;
    final cleanPort = isEphemeral ? 31234 : device.port;
    final normalized = device.copyWith(
      id: device.id.isNotEmpty ? device.id : device.host,
      port: cleanPort,
    );
    final index = devices.indexWhere((d) => d.id == normalized.id || d.host == normalized.host);
    if (index >= 0) {
      devices[index] = normalized;
    } else {
      devices.add(normalized);
    }
    await savePairedDevices(devices);
  }

  Future<void> deletePairedDevice(String id) async {
    final devices = await loadPairedDevices();
    devices.removeWhere((d) => d.id == id);
    await savePairedDevices(devices);
  }

  Future<Map<String, dynamic>> loadAppSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'mouseSensitivity': prefs.getDouble(_keyMouseSensitivity) ?? 1.6,
        'scrollSensitivity': prefs.getDouble(_keyScrollSensitivity) ?? 1.0,
        'invertScroll': prefs.getBool(_keyInvertScroll) ?? false,
        'keepAliveSeconds': prefs.getInt(_keyKeepAlive) ?? 2,
        'autoReconnect': prefs.getBool(_keyAutoReconnect) ?? true,
        'clientName': prefs.getString(_keyDefaultClientName) ?? 'TABLET-ID',
        'lastHost': prefs.getString(_keyLastHost) ?? '',
        'lastPort': prefs.getInt(_keyLastPort) ?? 31234,
      };
    } catch (_) {
      return {
        'mouseSensitivity': 1.6,
        'scrollSensitivity': 1.0,
        'invertScroll': false,
        'keepAliveSeconds': 2,
        'autoReconnect': true,
        'clientName': 'TABLET-ID',
        'lastHost': '',
        'lastPort': 31234,
      };
    }
  }

  Future<void> saveAppSettings({
    double? mouseSensitivity,
    double? scrollSensitivity,
    bool? invertScroll,
    int? keepAliveSeconds,
    bool? autoReconnect,
    String? clientName,
    String? lastHost,
    int? lastPort,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mouseSensitivity != null) {
        await prefs.setDouble(_keyMouseSensitivity, mouseSensitivity);
      }
      if (scrollSensitivity != null) {
        await prefs.setDouble(_keyScrollSensitivity, scrollSensitivity);
      }
      if (invertScroll != null) {
        await prefs.setBool(_keyInvertScroll, invertScroll);
      }
      if (keepAliveSeconds != null) {
        await prefs.setInt(_keyKeepAlive, keepAliveSeconds);
      }
      if (autoReconnect != null) {
        await prefs.setBool(_keyAutoReconnect, autoReconnect);
      }
      if (clientName != null) {
        await prefs.setString(_keyDefaultClientName, clientName);
      }
      if (lastHost != null) {
        await prefs.setString(_keyLastHost, lastHost);
      }
      if (lastPort != null) {
        await prefs.setInt(_keyLastPort, lastPort);
      }
    } catch (_) {}
  }
}
