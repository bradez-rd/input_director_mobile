// ignore_for_file: avoid_print

import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Manual handshake with Input Director', () async {
    const host = String.fromEnvironment('INPUT_DIRECTOR_TEST_HOST');
    final client = NativeUdpClient();

    client.logStream.listen((log) {
      print('[LOG ${log.level.name.toUpperCase()}] ${log.message}');
    });

    client.stateStream.listen((state) {
      print('[ESTADO] Conectado: ${state.isConnected} | ${state.statusMessage}');
    });

    await client.connect(
      host,
      clientName: 'TABLET-ID',
    );

    await Future<void>.delayed(const Duration(seconds: 3));

    print('\nTotal paquetes enviados: ${client.packetsSent}');
    print('Total paquetes recibidos: ${client.packetsReceived}');

    expect(client.packetsReceived, greaterThan(0));
    expect(client.connected, isTrue);

    await client.disconnect();
  },
      skip: const String.fromEnvironment('INPUT_DIRECTOR_TEST_HOST').isEmpty,
      timeout: const Timeout(Duration(seconds: 10)));
}
