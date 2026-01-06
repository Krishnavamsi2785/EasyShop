import 'package:flutter_test/flutter_test.dart';
import 'package:easyshop/main.dart';

void main() {
  testWidgets('Welcome Screen smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const EasyShopApp());

    // Verify that our title and buttons are present.
    expect(find.text('Easy Shop'), findsOneWidget);
    expect(find.text('Business'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
  });
}
