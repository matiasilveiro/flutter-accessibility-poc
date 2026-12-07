import 'package:accessibility_poc/demos.dart';
import 'package:accessibility_poc/main.dart';
import 'package:accessibility_tools/accessibility_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AccessibilityTools.debugRunCheckersInTests = true;
  });

  tearDown(() {
    AccessibilityTools.debugRunCheckersInTests = false;
  });

  testWidgets('HomePage displays app title and accessibility demos',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Accessibility Samples'), findsOneWidget);

    for (final demo in demos) {
      expect(find.text(demo.name), findsOneWidget);
    }
  });
}
