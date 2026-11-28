import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_devtools_extension/src/controllers/semantic_tree_controller.dart';
import 'package:semantic_tree_devtools_extension/src/models/semantic_node.dart';
import 'package:semantic_tree_devtools_extension/src/services/semantics_tree_service.dart';
import 'package:semantic_tree_devtools_extension/src/widgets/semantic_tree_screen.dart';

class _FakeSemanticsTreeService implements SemanticsTreeService {
  _FakeSemanticsTreeService(this.result);

  final SemanticsFetchResult result;

  @override
  Future<SemanticsFetchResult> fetchSemanticsTree() async => result;
}

void main() {
  testWidgets('renders SemanticsTree and updates details pane on selection', (
    WidgetTester tester,
  ) async {
    const SemanticNodeModel mockTree = SemanticNodeModel(
      id: 0,
      label: 'Root App',
      rect: SemanticRect(left: 0, top: 0, right: 400, bottom: 800),
      children: [
        SemanticNodeModel(
          id: 4,
          label: 'Increment',
          hint: 'Adds 1 to counter',
          flags: ['isButton', 'isFocusable'],
          actions: ['tap'],
          rect: SemanticRect(left: 20, top: 100, right: 160, bottom: 148),
        ),
      ],
    );

    final controller = SemanticTreeController(
      service: _FakeSemanticsTreeService(
        const SemanticsFetchResult(
          root: mockTree,
          source: SemanticsDataSource.extensionJson,
        ),
      ),
    );
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SemanticTreeScreen(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Semantics Tree (2 nodes)'), findsOneWidget);
    expect(find.text('JSON Extension'), findsOneWidget);
    expect(find.text('#4'), findsOneWidget);

    await tester.tap(find.text('#4'));
    await tester.pump();

    expect(find.text('Node Details (#4)'), findsOneWidget);
    expect(find.text('Adds 1 to counter'), findsOneWidget);
    expect(find.text('isButton'), findsOneWidget);
  });
}
