import 'package:flutter_test/flutter_test.dart';
import 'package:semantic_tree_devtools_extension/src/models/semantic_node.dart';
import 'package:semantic_tree_devtools_extension/src/services/semantic_audit_engine.dart';

void main() {
  group('SemanticAuditEngine', () {
    test('detects missing label on interactive element', () {
      const SemanticNodeModel root = SemanticNodeModel(
        id: 0,
        children: [
          SemanticNodeModel(
            id: 1,
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 0, top: 0, right: 48, bottom: 48),
          ),
        ],
      );

      final issues = SemanticAuditEngine.audit(root);
      expect(issues[1], isNotNull);
      expect(
        issues[1]!.any((i) => i.ruleId == 'missing_label_interactive'),
        isTrue,
      );
      expect(issues[1]!.first.severity, AuditSeverity.error);
      expect(issues[1]!.first.fixSnippet, contains('Semantics('));
    });

    test('detects touch target smaller than 48x48 dp', () {
      const SemanticNodeModel root = SemanticNodeModel(
        id: 0,
        children: [
          SemanticNodeModel(
            id: 2,
            label: 'Close',
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 0, top: 0, right: 24, bottom: 24),
          ),
        ],
      );

      final issues = SemanticAuditEngine.audit(root);
      expect(
        issues[2]!.any((i) => i.ruleId == 'small_touch_target'),
        isTrue,
      );
      expect(issues[2]!.first.severity, AuditSeverity.warning);
      expect(issues[2]!.first.fixSnippet, contains('minWidth: 48'));
    });

    test('detects missing image semanticLabel', () {
      const SemanticNodeModel root = SemanticNodeModel(
        id: 0,
        children: [
          SemanticNodeModel(
            id: 3,
            flags: ['isImage'],
          ),
        ],
      );

      final issues = SemanticAuditEngine.audit(root);
      expect(
        issues[3]!.any((i) => i.ruleId == 'missing_image_label'),
        isTrue,
      );
    });

    test('detects redundant role word in label', () {
      const SemanticNodeModel root = SemanticNodeModel(
        id: 0,
        children: [
          SemanticNodeModel(
            id: 4,
            label: 'Save button',
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 0, top: 0, right: 120, bottom: 48),
          ),
        ],
      );

      final issues = SemanticAuditEngine.audit(root);
      final redundant = issues[4]!.firstWhere(
        (i) => i.ruleId == 'redundant_role_in_label',
      );
      expect(redundant.severity, AuditSeverity.info);
      expect(redundant.fixSnippet, contains("label: 'Save'"));
    });

    test('detects duplicate interactive labels across the tree', () {
      const SemanticNodeModel root = SemanticNodeModel(
        id: 0,
        children: [
          SemanticNodeModel(
            id: 5,
            label: 'Details',
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 0, top: 0, right: 100, bottom: 48),
          ),
          SemanticNodeModel(
            id: 6,
            label: 'Details',
            flags: ['isButton'],
            actions: ['tap'],
            globalRect: SemanticRect(left: 0, top: 60, right: 100, bottom: 108),
          ),
        ],
      );

      final issues = SemanticAuditEngine.audit(root);
      expect(
        issues[5]!.any((i) => i.ruleId == 'duplicate_interactive_label'),
        isTrue,
      );
      expect(
        issues[6]!.any((i) => i.ruleId == 'duplicate_interactive_label'),
        isTrue,
      );
    });

    test(
      'ignores merged descendants under a mergeAllDescendantsIntoThisNode boundary',
      () {
        const SemanticNodeModel root = SemanticNodeModel(
          id: 0,
          children: [
            SemanticNodeModel(
              id: 14,
              indexInParent: 1,
              children: [
                SemanticNodeModel(
                  id: 15,
                  label: 'Accept terms & conditions',
                  flags: ['hasCheckedState', 'isEnabled'],
                  actions: ['tap'],
                  mergeAllDescendantsIntoThisNode: true,
                  globalRect:
                      SemanticRect(left: 0, top: 0, right: 360, bottom: 56),
                  children: [
                    SemanticNodeModel(
                      id: 16,
                      flags: ['hasCheckedState', 'isEnabled'],
                      actions: ['tap'],
                      isMergedIntoParent: true,
                      globalRect: SemanticRect(
                        left: 310,
                        top: 8,
                        right: 350,
                        bottom: 48,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final issues = SemanticAuditEngine.audit(root);
        expect(issues[15], isNull);
        expect(issues[16], isNull);
        expect(issues, isEmpty);
      },
    );

    test(
      'audits off-screen scrollable items marked isHidden (ListView cacheExtent)',
      () {
        const SemanticNodeModel root = SemanticNodeModel(
          id: 0,
          children: [
            SemanticNodeModel(
              id: 35,
              flags: ['isButton', 'isHidden'],
              actions: ['tap'],
              globalRect:
                  SemanticRect(left: 16, top: 900, right: 64, bottom: 948),
            ),
            SemanticNodeModel(
              id: 34,
              label: 'Tiny action',
              flags: ['isButton', 'isHidden'],
              actions: ['tap'],
              globalRect:
                  SemanticRect(left: 72, top: 900, right: 100, bottom: 928),
            ),
          ],
        );

        final issues = SemanticAuditEngine.audit(root);
        expect(
          issues[35]!.any((i) => i.ruleId == 'missing_label_interactive'),
          isTrue,
        );
        expect(
          issues[34]!.any((i) => i.ruleId == 'small_touch_target'),
          isTrue,
        );
      },
    );
  });
}
