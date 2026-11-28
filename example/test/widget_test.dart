import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_example/main.dart';

void main() {
  testWidgets('DemoHomePage renders and increments counter', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SemanticTreeExampleApp());

    expect(find.text('Counter value: 0'), findsOneWidget);
    await tester.tap(find.text('Increment'));
    await tester.pump();
    expect(find.text('Counter value: 1'), findsOneWidget);
  });
}
