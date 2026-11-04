import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/main.dart';

void main() {
  testWidgets('renders native UDP Input Director navigation', (tester) async {
    await tester.pumpWidget(const InputDirectorRemoteApp());
    expect(find.text('Input Director'), findsWidgets);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(find.text('Macros'), findsOneWidget);
    expect(find.text('Seguridad'), findsOneWidget);
    expect(find.text('Logs'), findsOneWidget);
    expect(find.text('Config'), findsOneWidget);

    // Switch to Config tab
    await tester.tap(find.text('Config'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.text('Permitir control del PC hacia Android'),
      findsOneWidget,
    );

    // Switch to Logs tab
    await tester.tap(find.text('Logs'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Eventos'), findsOneWidget);
    expect(find.text('Enviados'), findsOneWidget);
    expect(find.text('Recibidos'), findsOneWidget);
  });
}
