import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_devtools_extension/src/controllers/semantic_tree_controller.dart';
import 'package:semantic_tree_devtools_extension/src/models/semantic_node.dart';
import 'package:semantic_tree_devtools_extension/src/services/semantics_tree_service.dart';
import 'package:semantic_tree_devtools_extension/src/widgets/semantic_tree_screen.dart';
import 'package:semantic_tree_devtools_extension/src/widgets/semantic_tree_view.dart';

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
    'renders tree, audit quick fixes, source location, order toggle, and live highlight',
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
              widgetType: 'DsPrimaryButton',
              renderObjectType: 'RenderSemanticsAnnotations',
              file: 'file:///app/lib/main.dart',
              shortFile: 'lib/main.dart',
              line: 84,
              column: 19,
              isLocalProject: true,
              packageSource: SemanticSourceInfo(
                widgetType: 'Semantics',
                renderObjectType: 'RenderSemanticsAnnotations',
                file: 'file:///packages/my_design_system/lib/src/ds_button.dart',
                shortFile: 'my_design_system/lib/src/ds_button.dart',
                packageName: 'my_design_system',
                line: 42,
                column: 12,
                isLocalProject: false,
              ),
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

      // Select node #4 -> verifies Widget & Source Location & live highlight RPC
      await tester.tap(find.text('#4'));
      await tester.pump();

      expect(find.text('Node Details (#4)'), findsOneWidget);
      expect(find.text('Widget & Source Location'), findsOneWidget);
      expect(find.text('lib/main.dart:84:19'), findsOneWidget);
      expect(
        find.text('my_design_system/lib/src/ds_button.dart:42:12'),
        findsOneWidget,
      );
      expect(fakeService.lastHighlightedNodeId, 4);
      expect(fakeService.lastHighlightedTraversalIndex, 2);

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

  testWidgets(
    'Effective mode hides merged children and structural wrappers while Raw mode reveals them without false positives',
    (WidgetTester tester) async {
      const SemanticNodeModel mockTree = SemanticNodeModel(
        id: 0,
        label: 'Root App',
        globalRect: SemanticRect(left: 0, top: 0, right: 400, bottom: 800),
        children: [
          SemanticNodeModel(
            id: 14,
            indexInParent: 3,
            tags: ['RenderViewport.twoPane'],
            children: [
              SemanticNodeModel(
                id: 15,
                label: 'Accept terms & conditions',
                flags: ['hasCheckedState', 'isEnabled'],
                actions: ['tap'],
                mergeAllDescendantsIntoThisNode: true,
                globalRect:
                    SemanticRect(left: 0, top: 100, right: 400, bottom: 156),
                children: [
                  SemanticNodeModel(
                    id: 16,
                    flags: ['hasCheckedState', 'isEnabled'],
                    actions: ['tap'],
                    isMergedIntoParent: true,
                    globalRect:
                        SemanticRect(left: 344, top: 108, right: 384, bottom: 148),
                  ),
                ],
              ),
            ],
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

      // Effective mode is active by default: only #0 and #15 are shown, 0 issues
      expect(find.text('Semantics Tree (2 nodes)'), findsOneWidget);
      expect(find.text('No issues'), findsOneWidget);
      expect(find.text('#15'), findsOneWidget);
      expect(find.text('unchecked'), findsOneWidget);
      expect(find.text('merged'), findsOneWidget);
      expect(find.text('#14'), findsNothing);
      expect(find.text('#16'), findsNothing);

      // Switch to Raw mode: #14 and #16 become visible, still 0 audit issues
      await tester.tap(find.text('Raw'));
      await tester.pumpAndSettle();

      expect(find.text('Semantics Tree (4 raw nodes)'), findsOneWidget);
      expect(find.text('#14'), findsOneWidget);
      expect(find.text('#16'), findsOneWidget);
      expect(find.text('merged up'), findsOneWidget);
      expect(find.text('No issues'), findsOneWidget);

      // Select merged child #16 -> verify merged-into-parent metadata & switch back to Effective re-selects #15
      await tester.tap(find.text('#16'));
      await tester.pump();
      expect(find.text('Node Details (#16)'), findsOneWidget);
      expect(find.text('Merged into parent'), findsOneWidget);

      await tester.tap(find.text('Effective'));
      await tester.pumpAndSettle();
      expect(find.text('Node Details (#15)'), findsOneWidget);
      expect(find.text('Merged descendants'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SemanticTreeView),
          matching: find.text('#16'),
        ),
        findsNothing,
      );
    },
  );
}
