// ignore_for_file: avoid_print

import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Local Handshake Test to Input Director on 10.0.0.9', () async {
    final client = NativeUdpClient();

    client.logStream.listen((log) {
      print('[LOG ${log.level.name.toUpperCase()}] ${log.message}');
    });

    client.stateStream.listen((state) {
      print('[ESTADO] Conectado: ${state.isConnected} | ${state.statusMessage}');
    });

    await client.connect(
      '10.0.0.9',
      clientName: 'TABLET-ID',
    );

    await Future<void>.delayed(const Duration(seconds: 3));

    print('\nTotal paquetes enviados: ${client.packetsSent}');
    print('Total paquetes recibidos: ${client.packetsReceived}');

    await client.disconnect();
  }, timeout: const Timeout(Duration(seconds: 10)));
}
