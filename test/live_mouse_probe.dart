// ignore_for_file: avoid_print

import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Prueba manual de movimiento del ratón', () async {
    const host = String.fromEnvironment('INPUT_DIRECTOR_TEST_HOST');
    const clientName = String.fromEnvironment('INPUT_DIRECTOR_TEST_CLIENT_NAME',
        defaultValue: 'TABLET-ID');
    print('====================================================');
    print('PRUEBA DE MOVIMIENTO NORMALIZADO (0x8001)');
    print('====================================================');

    final client = NativeUdpClient();

    client.logStream.listen((log) {
      print('[LOG ${log.level.name.toUpperCase()}] ${log.message}');
    });

    client.stateStream.listen((state) {
      print('[ESTADO] Conectado: ${state.isConnected} | ${state.statusMessage}');
    });

    await client.connect(
      host,
      clientName: clientName,
    );

    await Future<void>.delayed(const Duration(milliseconds: 600));

    print('\n>>> ETAPA 1: Moviendo cursor hacia la DERECHA (+30 px x 40 = +1200 px) <<<');
    for (int i = 0; i < 40; i++) {
      client.mouseMove(30, 0);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    await Future<void>.delayed(const Duration(milliseconds: 600));

    print('\n>>> ETAPA 2: Moviendo cursor hacia ABAJO (+25 px x 40 = +1000 px) <<<');
    for (int i = 0; i < 40; i++) {
      client.mouseMove(0, 25);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    await Future<void>.delayed(const Duration(milliseconds: 600));

    print('\n>>> ETAPA 3: Moviendo cursor hacia la IZQUIERDA (-30 px x 40 = -1200 px) <<<');
    for (int i = 0; i < 40; i++) {
      client.mouseMove(-30, 0);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    await Future<void>.delayed(const Duration(milliseconds: 600));

    print('\n>>> ETAPA 4: Moviendo cursor hacia ARRIBA (-25 px x 40 = -1000 px) <<<');
    for (int i = 0; i < 40; i++) {
      client.mouseMove(0, -25);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    await Future<void>.delayed(const Duration(milliseconds: 600));

    print('\n>>> ETAPA 5: Movimiento diagonal circular rápido <<<');
    for (int i = 0; i < 60; i++) {
      client.mouseMove(15, 15);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    print('\nTotal paquetes enviados por la app: ${client.packetsSent}');
    print('Total paquetes recibidos: ${client.packetsReceived}');

    await Future<void>.delayed(const Duration(seconds: 1));
    await client.disconnect();
    print('Prueba finalizada exitosamente.');
  },
      skip: const String.fromEnvironment('INPUT_DIRECTOR_TEST_HOST').isEmpty,
      timeout: const Timeout(Duration(seconds: 25)));
}
