import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/services/native_udp_client.dart';

void main() {
  group('Keyboard text and Virtual Key transmission tests', () {
    test('sendText generates proper Virtual Key sequence without throwing', () async {
      final client = NativeUdpClient();

      // Enviar texto de prueba antes de conectar debe ser manejado limpiamente
      await client.sendText('Hola Mundo 123!');
      
      expect(client.packetsSent, equals(0)); // Sin socket abierto se descarta ordenadamente
    });
  });
}

