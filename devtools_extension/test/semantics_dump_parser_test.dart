import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_devtools_extension/src/services/semantics_dump_parser.dart';

void main() {
  group('SemanticsDumpParser', () {
    test('detects when semantics are not enabled', () {
      final result = SemanticsDumpParser.parse('Semantics not enabled.');
      expect(result.semanticsDisabled, isTrue);
      expect(result.root, isNull);
    });

    test('parses nested Flutter semantics dump into SemanticNodeModel tree', () {
      const String sampleDump = '''
SemanticsNode#0(Rect.fromLTRB(0.0, 0.0, 800.0, 600.0))
 │ flags: scopesRoute
 │
 └─SemanticsNode#1(Rect.fromLTRB(0.0, 0.0, 800.0, 600.0))
   │
   ├─SemanticsNode#2(Rect.fromLTRB(16.0, 16.0, 200.0, 48.0))
   │   flags: isHeader
   │   label: "Welcome"
   │   textDirection: ltr
   │
   └─SemanticsNode#3(Rect.fromLTRB(16.0, 64.0, 160.0, 112.0), merge boundary)
       flags: isButton, isFocusable, isEnabled
       actions: tap
       label: "Continue"
       hint: "Proceed to next screen"
''';

      final result = SemanticsDumpParser.parse(sampleDump);
      expect(result.semanticsDisabled, isFalse);
      expect(result.root, isNotNull);

      final root = result.root!;
      expect(root.id, 0);
      expect(root.flags, contains('scopesRoute'));
      expect(root.rect?.width, 800.0);
      expect(root.children.length, 1);

      final container = root.children.first;
      expect(container.id, 1);
      expect(container.children.length, 2);

      final header = container.children[0];
      expect(header.id, 2);
      expect(header.label, 'Welcome');
      expect(header.flags, contains('isHeader'));
      expect(header.textDirection, 'ltr');

      final button = container.children[1];
      expect(button.id, 3);
      expect(button.label, 'Continue');
      expect(button.hint, 'Proceed to next screen');
      expect(button.flags, containsAll(['isButton', 'isFocusable', 'isEnabled']));
      expect(button.actions, contains('tap'));
      expect(button.mergeAllDescendantsIntoThisNode, isTrue);
    });
  });
}
