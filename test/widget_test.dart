import 'package:flutter_test/flutter_test.dart';
import 'package:microfintech/app/app.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    // Basic test to ensure app loads
    expect(find.byType(App), findsOneWidget);
  });
}
