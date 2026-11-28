import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_extension/semantic_tree_extension.dart';
import 'package:semantic_tree_extension/src/semantics_highlight_overlay.dart';
import 'package:semantic_tree_extension/src/semantics_source_resolver.dart';

void main() {
  group('SemanticsSourceResolver path helpers', () {
    test('extracts package names and formats design system paths', () {
      expect(
        SemanticsSourceResolver.extractPackageName(
          'file:///Users/dev/.pub-cache/hosted/pub.dev/my_design_system-2.1.0/lib/src/ds_button.dart',
        ),
        'my_design_system',
      );
      expect(
        SemanticsSourceResolver.shortenFilePath(
          'file:///Users/dev/monorepo/packages/my_design_system/lib/src/ds_button.dart',
          includePackagePrefix: true,
        ),
        'my_design_system/lib/src/ds_button.dart',
      );
      expect(
        SemanticsSourceResolver.shortenFilePath(
          'file:///Users/dev/app/lib/pages/checkout.dart',
          includePackagePrefix: false,
        ),
        'lib/pages/checkout.dart',
      );
    });
  });

  testWidgets(
    'captureSemanticsTree serializes globalRect and supports live highlight overlay',
    (WidgetTester tester) async {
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

        final Map<String, Object?>? globalRect =
            buttonNode['globalRect'] as Map<String, Object?>?;
        expect(globalRect, isNotNull);
        expect((globalRect!['width'] as num).toDouble(), greaterThan(0));
        expect((globalRect['height'] as num).toDouble(), greaterThan(0));

        final Map<String, Object?>? sourceInfo =
            buttonNode['sourceInfo'] as Map<String, Object?>?;
        expect(sourceInfo, isNotNull);
        expect(sourceInfo!['widgetType'], 'ElevatedButton');
        expect(sourceInfo['renderObjectType'], isA<String>());
        expect(
          sourceInfo['shortFile'],
          'test/semantics_service_extension_test.dart',
        );
        expect(sourceInfo['line'], isA<int>());
        expect(sourceInfo['isLocalProject'], isTrue);

        // Highlight the button live on the app's Overlay
        final int buttonId = buttonNode['id']! as int;
        final bool highlighted = SemanticTreeExtension.highlightNodeById(
          buttonId,
          traversalIndex: 2,
        );
        expect(highlighted, isTrue);
        expect(SemanticsHighlightOverlay.isShowing, isTrue);

        await tester.pump();
        expect(find.textContaining('Node #$buttonId'), findsOneWidget);

        SemanticTreeExtension.clearHighlight();
        await tester.pump();
        expect(SemanticsHighlightOverlay.isShowing, isFalse);
      } finally {
        SemanticTreeExtension.disposeHandle();
        handle.dispose();
      }
    },
  );

  testWidgets(
    'captureSemanticsTree serializes merge flags, isMergedIntoParent, and tri-state checked/toggled flags',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SwitchListTile(
                  title: const Text('Enable notifications'),
                  value: true,
                  onChanged: (_) {},
                ),
                CheckboxListTile(
                  title: const Text('Accept terms & conditions'),
                  value: false,
                  onChanged: (_) {},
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

        Map<String, Object?>? findByLabelContains(
          Map<String, Object?> node,
          String needle,
        ) {
          final String label = (node['label'] as String?) ?? '';
          if (label.contains(needle)) return node;
          final List<Object?> children =
              (node['children'] as List<Object?>?) ?? const <Object?>[];
          for (final Object? child in children) {
            if (child is Map<String, Object?>) {
              final Map<String, Object?>? match =
                  findByLabelContains(child, needle);
              if (match != null) return match;
            }
          }
          return null;
        }

        final Map<String, Object?>? checkboxTile = findByLabelContains(
          tree!,
          'Accept terms & conditions',
        );
        expect(checkboxTile, isNotNull);
        expect(checkboxTile!['mergeAllDescendantsIntoThisNode'], isTrue);
        expect(checkboxTile['isMergedIntoParent'], isFalse);
        expect(checkboxTile['flags'], contains('hasCheckedState'));
        expect(checkboxTile['flags'], isNot(contains('isChecked')));

        final List<Object?> checkboxChildren =
            (checkboxTile['children'] as List<Object?>?) ?? const <Object?>[];
        for (final Object? child in checkboxChildren) {
          expect((child! as Map<String, Object?>)['isMergedIntoParent'], isTrue);
        }

        final Map<String, Object?>? switchTile = findByLabelContains(
          tree,
          'Enable notifications',
        );
        expect(switchTile, isNotNull);
        expect(switchTile!['mergeAllDescendantsIntoThisNode'], isTrue);
        expect(switchTile['flags'], contains('hasToggledState'));
        expect(switchTile['flags'], contains('isToggled'));
      } finally {
        SemanticTreeExtension.disposeHandle();
        handle.dispose();
      }
    },
  );
}
