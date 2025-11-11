import 'package:flutter_test/flutter_test.dart';
import 'package:untitled/main.dart'; // păstrează numele pachetului exact

void main() {
  testWidgets('App loads login screen', (WidgetTester tester) async {
    // Construim aplicația
    await tester.pumpWidget(const AttendanceApp());

    // Verificăm dacă apare textul de autentificare
    expect(find.textContaining('Autentificare'), findsOneWidget);
  });
}
