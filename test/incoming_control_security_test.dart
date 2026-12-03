import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('solo un equipo vinculado con el GUID de sesión puede enviar entrada',
      () async {
    final calls = <String>[];
    const channel = MethodChannel('com.inputdirector.mobile/virtual_display');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });

    final sender = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    final client = NativeUdpClient();
    await client.startServer();

    Uint8List packet(int type, List<int> guid, {bool textEvent = false}) {
      final length = textEvent ? 124 : 140;
      final bytes = Uint8List(length);
      final data = ByteData.sublistView(bytes);
      data.setUint32(0, 0x12217, Endian.little);
      data.setUint32(4, 0xd43b8f03, Endian.little);
      data.setUint32(8, 0x12217, Endian.little);
      data.setUint32(12, textEvent ? 96 : 140, Endian.little);
      data.setUint32(16, 0x1b, Endian.little);
      data.setUint32(20, type, Endian.little);
      data.setUint32(24, length, Endian.little);
      bytes.setAll(32, guid);
      data.setUint32(52, NativeUdpClient.defaultPort, Endian.little);
      if (textEvent) {
        data.setUint32(0x44, 1, Endian.little);
        data.setUint32(96, 1, Endian.little);
        data.setUint16(102, 65, Endian.little);
        data.setUint32(104, 4, Endian.little);
      }
      return bytes;
    }

    void send(Uint8List bytes) => sender.send(
        bytes, InternetAddress.loopbackIPv4, client.localPort);

    try {
      final guid = List<int>.generate(16, (index) => index + 1);
      send(packet(3, guid));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(client.activeSessions, isEmpty);

      client.setAllowedIncomingHosts(['127.0.0.1']);
      send(packet(3, guid));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(client.activeSessions.length, 1);

      send(packet(11, List<int>.filled(16, 99), textEvent: true));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, isNot(contains('injectText')));

      send(packet(11, guid, textEvent: true));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, contains('injectText'));
    } finally {
      sender.close();
      await client.disconnect();
      messenger.setMockMethodCallHandler(channel, null);
    }
  });
}
