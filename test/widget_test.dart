import 'package:flutter_test/flutter_test.dart';
import 'package:input_director_mobile/main.dart';

void main() {
  testWidgets('renders native UDP Input Director navigation', (tester) async {
    await tester.pumpWidget(const InputDirectorRemoteApp());
    expect(find.text('Input Director'), findsWidgets);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(find.text('Red UDP'), findsOneWidget);
  });
}
