import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_devtools_extension/src/controllers/semantic_tree_controller.dart';
import 'package:semantic_tree_devtools_extension/src/models/semantic_node.dart';
import 'package:semantic_tree_devtools_extension/src/services/semantics_tree_service.dart';
import 'package:semantic_tree_devtools_extension/src/widgets/semantic_tree_screen.dart';

class _FakeSemanticsTreeService implements SemanticsTreeService {
  _FakeSemanticsTreeService(this.result);

  final SemanticsFetchResult result;
  SemanticsTraversalOrder? lastOrder;
  int? lastHighlightedNodeId;
  int? lastHighlightedTraversalIndex;

  @override
  Future<SemanticsFetchResult> fetchSemanticsTree({
    SemanticsTraversalOrder order = SemanticsTraversalOrder.traversal,
  }) async {
    lastOrder = order;
    return result;
  }

  @override
  Future<void> highlightNode({int? nodeId, int? traversalIndex}) async {
    lastHighlightedNodeId = nodeId;
    lastHighlightedTraversalIndex = traversalIndex;
  }
}

void main() {
  testWidgets(
    'renders tree, audit quick fixes, screen reader preview, order toggle, and live highlight',
    (WidgetTester tester) async {
      const SemanticNodeModel mockTree = SemanticNodeModel(
        id: 0,
        label: 'Root App',
        globalRect: SemanticRect(left: 0, top: 0, right: 400, bottom: 800),
        children: [
          SemanticNodeModel(
            id: 4,
            label: 'Increment',
            hint: 'Adds 1 to counter',
            flags: ['isButton', 'isFocusable'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 20, top: 100, right: 160, bottom: 148),
            sourceInfo: SemanticSourceInfo(
              widgetType: 'ElevatedButton',
              renderObjectType: 'RenderSemanticsAnnotations',
              file: 'file:///app/lib/main.dart',
              shortFile: 'lib/main.dart',
              line: 84,
              column: 19,
              isLocalProject: true,
            ),
          ),
          SemanticNodeModel(
            id: 5,
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 20, top: 180, right: 44, bottom: 204),
          ),
        ],
      );

      final fakeService = _FakeSemanticsTreeService(
        const SemanticsFetchResult(
          root: mockTree,
          source: SemanticsDataSource.extensionJson,
        ),
      );
      final controller = SemanticTreeController(service: fakeService);
      addTearDown(controller.dispose);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SemanticTreeScreen(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Semantics Tree (3 nodes)'), findsOneWidget);
      expect(find.text('JSON Extension'), findsOneWidget);
      // Audit summary button should detect 1 error + 1 warning on node #5
      expect(find.text('1 err · 1 warn'), findsOneWidget);

      // Select node #4 -> verifies Screen Reader preview & live highlight RPC
      await tester.tap(find.text('#4'));
      await tester.pump();

      expect(find.text('Node Details (#4)'), findsOneWidget);
      expect(find.text('Widget & Source Location'), findsOneWidget);
      expect(find.text('lib/main.dart:84:19'), findsOneWidget);
      expect(
        find.text('« Increment, button — Adds 1 to counter »'),
        findsOneWidget,
      );
      expect(fakeService.lastHighlightedNodeId, 4);
      expect(fakeService.lastHighlightedTraversalIndex, 2);

      // Switch Screen Reader Preview to TalkBack
      await tester.tap(find.text('TalkBack'));
      await tester.pump();
      expect(
        find.text('« Increment, button. Adds 1 to counter »'),
        findsOneWidget,
      );

      // Select node #5 -> verifies Audit Quick Fix cards
      await tester.tap(find.text('#5'));
      await tester.pump();
      expect(find.text('Accessibility Audit (2)'), findsOneWidget);
      expect(
        find.text('Interactive element has no accessible label'),
        findsOneWidget,
      );

      // Switch Traversal Order to Hit Test
      await tester.tap(find.text('Hit Test'));
      await tester.pumpAndSettle();
      expect(fakeService.lastOrder, SemanticsTraversalOrder.inverseHitTest);
    },
  );
}
