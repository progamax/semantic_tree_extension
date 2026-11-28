import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_extension/semantic_tree_extension.dart';

void main() {
  testWidgets('captureSemanticsTree serializes live SemanticsNode tree', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('Demo Header')),
          body: Column(
            children: [
              Semantics(
                header: true,
                child: const Text('Section Title'),
              ),
              ElevatedButton(
                onPressed: () {},
                child: const Text('Submit Action'),
              ),
            ],
          ),
        ),
      ),
    );

    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await tester.pump();

      final Map<String, Object?>? tree =
          await SemanticTreeExtension.captureSemanticsTree();

      expect(tree, isNotNull);
      expect(tree!['id'], isA<int>());
      expect(tree['children'], isA<List<Object?>>());

      Map<String, Object?>? findByLabel(
        Map<String, Object?> node,
        String target,
      ) {
        if (node['label'] == target) {
          return node;
        }
        final List<Object?> children =
            (node['children'] as List<Object?>?) ?? const <Object?>[];
        for (final Object? child in children) {
          if (child is Map<String, Object?>) {
            final Map<String, Object?>? match = findByLabel(child, target);
            if (match != null) return match;
          }
        }
        return null;
      }

      final Map<String, Object?>? headerNode = findByLabel(
        tree,
        'Section Title',
      );
      expect(headerNode, isNotNull);
      expect(headerNode!['flags'], contains('isHeader'));

      final Map<String, Object?>? buttonNode = findByLabel(
        tree,
        'Submit Action',
      );
      expect(buttonNode, isNotNull);
      expect(buttonNode!['flags'], contains('isButton'));
      expect(buttonNode['actions'], contains('tap'));
      expect(buttonNode['rect'], isA<Map<String, Object?>>());
    } finally {
      SemanticTreeExtension.disposeHandle();
      handle.dispose();
    }
  });
}
