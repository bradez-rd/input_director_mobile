import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/models/paired_device.dart';
import 'package:input_director_mobile/services/device_storage_service.dart';
import 'package:input_director_mobile/services/input_director_service.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Escenario 1: Persistencia de dispositivos vinculados', () {
    test('Guarda dispositivo, reinicia almacenamiento y verifica que continúa guardado', () async {
      final storage = DeviceStorageService();

      // 1. Crear y guardar 2 dispositivos
      final device1 = PairedDevice(
        id: 'dev_pc_principal',
        name: 'PC Principal',
        host: '192.168.1.100',
        port: 31234,
        clientName: 'TABLET-ID',
        autoConnect: true,
        lastConnected: DateTime.now(),
      );
      final device2 = PairedDevice(
        id: 'dev_laptop_trabajo',
        name: 'Laptop Trabajo',
        host: '192.168.1.105',
        port: 31234,
        clientName: 'TABLET-ID',
        autoConnect: false,
      );

      await storage.addOrUpdatePairedDevice(device1);
      await storage.addOrUpdatePairedDevice(device2);

      // 2. Simular reinicio de la aplicación leyendo de nuevo
      final loadedAfterRestart = await storage.loadPairedDevices();
      expect(loadedAfterRestart.length, 2);
      expect(loadedAfterRestart[0].id, 'dev_pc_principal');
      expect(loadedAfterRestart[0].name, 'PC Principal');
      expect(loadedAfterRestart[0].host, '192.168.1.100');
      expect(loadedAfterRestart[0].autoConnect, isTrue);

      expect(loadedAfterRestart[1].id, 'dev_laptop_trabajo');
      expect(loadedAfterRestart[1].name, 'Laptop Trabajo');
      expect(loadedAfterRestart[1].host, '192.168.1.105');
      expect(loadedAfterRestart[1].autoConnect, isFalse);

      // 3. Editar un dispositivo
      final updatedDevice1 = device1.copyWith(name: 'PC Principal Modificada', port: 31235);
      await storage.addOrUpdatePairedDevice(updatedDevice1);

      final loadedAfterEdit = await storage.loadPairedDevices();
      expect(loadedAfterEdit.length, 2);
      expect(loadedAfterEdit.firstWhere((d) => d.id == 'dev_pc_principal').name, 'PC Principal Modificada');
      expect(loadedAfterEdit.firstWhere((d) => d.id == 'dev_pc_principal').port, 31235);

      // 4. Eliminar un dispositivo
      await storage.deletePairedDevice('dev_laptop_trabajo');
      final loadedAfterDelete = await storage.loadPairedDevices();
      expect(loadedAfterDelete.length, 1);
      expect(loadedAfterDelete.any((d) => d.id == 'dev_laptop_trabajo'), isFalse);
    });
  });

  group('Escenario 2: Conectar tres o más dispositivos simultáneamente y alternar foco', () {
    test('Permite conectar 3 dispositivos sin desconectar los anteriores', () async {
      final client = NativeUdpClient();

      // Simular apertura de socket UDP
      // Conectar dispositivo 1
      await client.connectDevice('127.0.0.1', port: 35001, targetHostName: 'PC 1');
      expect(client.activeSessions.length, 1);
      expect(client.focusedSessionId, '127.0.0.1:35001');

      // Conectar dispositivo 2 (no debe desconectar dispositivo 1)
      await client.connectDevice('127.0.0.1', port: 35002, targetHostName: 'PC 2');
      expect(client.activeSessions.length, 2);

      // Conectar dispositivo 3
      await client.connectDevice('127.0.0.1', port: 35003, targetHostName: 'PC 3');
      expect(client.activeSessions.length, 3);

      // Verificar que los 3 están presentes
      final ids = client.activeSessions.map((s) => s.id).toSet();
      expect(ids.contains('127.0.0.1:35001'), isTrue);
      expect(ids.contains('127.0.0.1:35002'), isTrue);
      expect(ids.contains('127.0.0.1:35003'), isTrue);

      // Cambiar el foco entre ellos
      client.switchActiveFocus('127.0.0.1:35002');
      expect(client.focusedSession?.targetHostName, 'PC 2');

      client.switchActiveFocus('127.0.0.1:35003');
      expect(client.focusedSession?.targetHostName, 'PC 3');

      // Modo Espejo
      client.setMirrorMode(true);
      expect(client.isMirrored, isTrue);

      client.setMirrorMode(false);
      expect(client.isMirrored, isFalse);

      // Desconectar un solo dispositivo: los otros 2 permanecen
      await client.disconnectDevice('127.0.0.1', port: 35002);
      expect(client.activeSessions.length, 2);
      expect(client.activeSessions.any((s) => s.port == 35002), isFalse);
      expect(client.activeSessions.any((s) => s.port == 35001), isTrue);
      expect(client.activeSessions.any((s) => s.port == 35003), isTrue);

      await client.disconnect();
    });
  });

  group('Escenario 3: Descubrimiento automático en la red (Tipo 40 / 41)', () {
    test('Envía Type 40 y procesa respuesta Type 41 registrando el dispositivo', () async {
      // 1. Crear servidor simulado de Input Director en puerto de prueba
      final testDirectorSocket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);

      final client = NativeUdpClient();
      await client.scanNetwork();

      // Responder como Input Director con datagrama Tipo 41 (Candidate Announcement)
      final candidateName = 'DIRECTOR-SALA';
      final nameUnits = candidateName.codeUnits;
      final payloadLength = (nameUnits.length + 1) * 2;
      final totalLength = 140 + payloadLength;
      final packet = Uint8List(totalLength);
      final bd = ByteData.sublistView(packet);

      bd.setUint32(0x00, 0x12217, Endian.little);
      bd.setUint32(0x04, 0xd43b8f03, Endian.little);
      bd.setUint32(0x08, 0x12217, Endian.little);
      bd.setUint32(0x0c, 140, Endian.little);
      bd.setUint32(0x10, 0x1b, Endian.little);
      bd.setUint32(0x14, 41, Endian.little); // Tipo 41
      bd.setUint32(0x18, totalLength, Endian.little);
      bd.setUint32(0x1c, 1, Endian.little);

      for (var i = 0; i < nameUnits.length; i++) {
        bd.setUint16(140 + i * 2, nameUnits[i], Endian.little);
      }
      bd.setUint16(140 + nameUnits.length * 2, 0, Endian.little);

      // Enviar respuesta al socket del cliente
      final clientPort = client.localPort;
      testDirectorSocket.send(packet, InternetAddress.loopbackIPv4, clientPort);

      // Esperar brevemente a que el stream reciba el datagrama
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(client.discoveredDevices.any((d) => d.name == 'DIRECTOR-SALA'), isTrue);

      testDirectorSocket.close();
      await client.disconnect();
    });
  });

  group('Escenario 4 & 5: Control Touchpad y Limpieza de Cursor al Desconectar', () {
    test('isRemotelyDirecting es false cuando no hay equipo remoto, evitando control local', () async {
      final service = InputDirectorService();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // 1. Estado inicial desconectado
      expect(service.isConnected, isFalse);
      expect(service.isRemotelyDirecting, isFalse);

      // 2. Desconexión manual limpia cursor y estado
      await service.disconnect();
      expect(service.isConnected, isFalse);
      expect(service.isRemotelyDirecting, isFalse);

      service.dispose();
    });
  });

  group('Escenario 6 & 7: Interrupción, reconexión y conexión manual', () {
    test('Conexión manual por IP sigue funcionando y se recupera tras desconexión', () async {
      final service = InputDirectorService();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Conexión manual directa a loopback
      await service.connectNative('127.0.0.1', port: 35010, targetHostName: 'PC Manual');

      expect(service.pairedDevices.any((d) => d.host == '127.0.0.1'), isTrue);
      expect(service.activeSessions.any((s) => s.address.address == '127.0.0.1'), isTrue);

      // Simular desconexión
      await service.disconnectFromDevice('127.0.0.1', port: 35010);
      expect(service.activeSessions.any((s) => s.address.address == '127.0.0.1'), isFalse);

      // Reanudar / reconectar sin reiniciar la app
      await service.connectNative('127.0.0.1', port: 35010, targetHostName: 'PC Manual');
      expect(service.activeSessions.any((s) => s.address.address == '127.0.0.1'), isTrue);

      await service.disconnect();
      service.dispose();
    });
  });

  group('Escenario 8: Verificación de Handshake Tipo 5 (Grant Access) y Ping/Pong Tipo 42/43', () {
    test('Envía Type 5 con hostname en offset 140 y mantiene conexión con Type 43 Pong', () async {
      // 1. Crear socket que simula Input Director en el PC
      final mockPcSocket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final pcPort = mockPcSocket.port;

      final client = NativeUdpClient();
      final receivedTypes = <int>[];
      String? extractedHostname;

      mockPcSocket.listen((event) {
        if (event == RawSocketEvent.read) {
          Datagram? rawDg;
          while ((rawDg = mockPcSocket.receive()) != null) {
            final dg = rawDg!;
            if (dg.data.length >= 140) {
              final bd = ByteData.sublistView(dg.data);
              final type = bd.getUint32(0x14, Endian.little);
              receivedTypes.add(type);

              if (type == 5) {
                // Extraer hostname UTF-16LE en offset 140
                final buf = StringBuffer();
                for (int i = 140; i < dg.data.length - 1; i += 2) {
                  final code = bd.getUint16(i, Endian.little);
                  if (code == 0) break;
                  buf.writeCharCode(code);
                }
                extractedHostname = buf.toString();
              }

              if (type == 42) {
                // Responder con Tipo 43 (Pong) simulando Input Director en PC
                final pong = Uint8List(140);
                final pbd = ByteData.sublistView(pong);
                pbd.setUint32(0x00, 0x12217, Endian.little);
                pbd.setUint32(0x04, 0xd43b8f03, Endian.little);
                pbd.setUint32(0x08, 0x12217, Endian.little);
                pbd.setUint32(0x0c, 140, Endian.little);
                pbd.setUint32(0x10, 0x1b, Endian.little);
                pbd.setUint32(0x14, 43, Endian.little); // Tipo 43: Pong
                pbd.setUint32(0x18, 140, Endian.little);
                pbd.setUint32(0x1c, 0x1234, Endian.little);
                pbd.setUint32(0x34, 31234, Endian.little);
                pbd.setUint32(0x38, 140, Endian.little);
                mockPcSocket.send(pong, dg.address, dg.port);
              }
            }
          }
        }
      });

      // 2. Conectar cliente hacia el mock PC
      await client.connectDevice(
        '127.0.0.1',
        port: pcPort,
        clientName: 'SAMSUNG-TAB-PRO',
        targetHostName: 'MI-PC-WINDOWS',
      );

      // Esperar brevemente a que se intercambien los paquetes
      await Future<void>.delayed(const Duration(milliseconds: 450));

      // Verificar que se envió Tipo 5 y Tipo 42
      expect(receivedTypes.contains(5), isTrue, reason: 'Debe enviar Tipo 5 para abrir "Grant Access" en PC. Recibidos: $receivedTypes');
      expect(receivedTypes.contains(42), isTrue, reason: 'Debe enviar Tipo 42 Ping. Recibidos: $receivedTypes');
      expect(extractedHostname, 'SAMSUNG-TAB-PRO', reason: 'El hostname UTF-16LE debe comenzar en offset 140');

      // Verificar que al recibir Tipo 43 Pong, la sesión está confirmada y conectada
      final session = client.focusedSession;
      expect(session, isNotNull);
      expect(session!.isConnected, isTrue);

      mockPcSocket.close();
      await client.disconnect();
    });
  });

  group('Escenario 9: Reconexión automática con Handshake Tipo 3 y Consolidación por IP', () {
    test('Consolida puertos efímeros por IP y descarta auto-dispositivo TABLET-ID', () async {
      final storage = DeviceStorageService();
      // Guardar simulación de dispositivos duplicados y efímeros
      final dev1 = PairedDevice(
        id: '10.0.0.9_50528',
        name: 'DESKTOP-3PQKG5Q',
        host: '10.0.0.9',
        port: 50528,
        clientName: 'TABLET-ID',
      );
      final dev2 = PairedDevice(
        id: '10.0.0.9_31234',
        name: 'PC 10.0.0.9',
        host: '10.0.0.9',
        port: 31234,
        clientName: 'TABLET-ID',
      );
      final devSelf = PairedDevice(
        id: '10.0.0.16_31234',
        name: 'TABLET-ID',
        host: '10.0.0.16',
        port: 31234,
        clientName: 'TABLET-ID',
      );

      await storage.savePairedDevices([dev1, dev2, devSelf]);

      final loaded = await storage.loadPairedDevices();
      // Debe haber exactamente 1 dispositivo para 10.0.0.9 con puerto 31234, y TABLET-ID debe haber sido eliminado
      expect(loaded.length, 1);
      expect(loaded.first.host, '10.0.0.9');
      expect(loaded.first.port, 31234);
      expect(loaded.first.name, 'DESKTOP-3PQKG5Q');
      expect(loaded.any((d) => d.name == 'TABLET-ID'), isFalse);
    });

    test('Keep-alive envía Tipo 3 Handshake cuando la sesión está desconectada y recupera enlace con Tipo 4', () async {
      final mockPcSocket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final pcPort = mockPcSocket.port;

      final client = NativeUdpClient();
      final receivedTypes = <int>[];

      mockPcSocket.listen((event) {
        if (event == RawSocketEvent.read) {
          Datagram? rawDg;
          while ((rawDg = mockPcSocket.receive()) != null) {
            final dg = rawDg!;
            if (dg.data.length >= 140) {
              final bd = ByteData.sublistView(dg.data);
              final type = bd.getUint32(0x14, Endian.little);
              receivedTypes.add(type);

              if (type == 3) {
                // Responder con Tipo 4 (Handshake Response)
                final resp = Uint8List(140);
                final rbd = ByteData.sublistView(resp);
                rbd.setUint32(0x00, 0x12217, Endian.little);
                rbd.setUint32(0x04, 0xd43b8f03, Endian.little);
                rbd.setUint32(0x08, 0x12217, Endian.little);
                rbd.setUint32(0x0c, 140, Endian.little);
                rbd.setUint32(0x10, 0x1b, Endian.little);
                rbd.setUint32(0x14, 4, Endian.little); // Tipo 4: Handshake Response
                rbd.setUint32(0x18, 140, Endian.little);
                rbd.setUint32(0x1c, 0x55aa, Endian.little);
                rbd.setUint32(0x34, 31234, Endian.little);
                rbd.setUint32(0x38, 140, Endian.little);
                mockPcSocket.send(resp, dg.address, dg.port);
              }
            }
          }
        }
      });

      await client.connectDevice(
        '127.0.0.1',
        port: pcPort,
        clientName: 'TABLET-TEST',
        targetHostName: 'TEST-PC',
      );

      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.focusedSession?.isConnected, isTrue);

      // Simular pérdida de conexión
      client.focusedSession?.isConnected = false;
      expect(client.focusedSession?.isConnected, isFalse);

      // Limpiar tipos recibidos
      receivedTypes.clear();

      // Refrescar sesiones (como hace keep-alive o al reanudar la app)
      client.refreshSessions();
      await Future<void>.delayed(const Duration(milliseconds: 200));

      // Debe haber enviado Tipo 3 (Handshake) hacia el PC
      expect(receivedTypes.contains(3), isTrue, reason: 'Debe reenviar Tipo 3 Handshake en keepalive/refresh');
      // Al recibir Tipo 4, la conexión debe haberse restablecido automáticamente
      expect(client.focusedSession?.isConnected, isTrue, reason: 'Debe reconectarse automáticamente al recibir Tipo 4');

      mockPcSocket.close();
      await client.disconnect();
    });
  });
}
