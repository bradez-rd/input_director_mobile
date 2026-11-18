import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/main.dart';

void main() {
  testWidgets('renders native UDP Input Director navigation', (tester) async {
    await tester.pumpWidget(const InputDirectorRemoteApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Input Director'), findsWidgets);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Sistemas'), findsOneWidget);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(find.text('Macros'), findsOneWidget);
    expect(find.text('Logs'), findsOneWidget);

    // Switch to Sistemas tab
    await tester.tap(find.text('Sistemas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Equipos & Red'), findsOneWidget);
    expect(find.text('Ajustes & Protocolo'), findsOneWidget);

    // Switch to Ajustes & Protocolo sub-tab
    await tester.tap(find.text('Ajustes & Protocolo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Sensibilidad de Cursor y Rueda'),
      findsOneWidget,
    );

    // Switch to Logs tab
    await tester.tap(find.text('Logs'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Eventos'), findsOneWidget);
    expect(find.text('Enviados'), findsOneWidget);
    expect(find.text('Recibidos'), findsOneWidget);
  });
}
