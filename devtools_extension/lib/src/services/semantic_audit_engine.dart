import '../models/semantic_node.dart';

/// Severity of an automated accessibility audit finding.
enum AuditSeverity {
  error,
  warning,
  info,
}

/// Actionable accessibility issue detected on a specific [SemanticNodeModel].
class SemanticAuditIssue {
  const SemanticAuditIssue({
    required this.nodeId,
    required this.ruleId,
    required this.severity,
    required this.title,
    required this.description,
    required this.fixSnippet,
  });

  final int nodeId;
  final String ruleId;
  final AuditSeverity severity;
  final String title;
  final String description;
  final String fixSnippet;
}

/// Runs automated accessibility checks across a [SemanticNodeModel] tree
/// and generates actionable Flutter code snippets to fix each issue.
abstract final class SemanticAuditEngine {
  /// Minimum recommended touch target size in logical pixels (WCAG / Material).
  static const double minTouchTargetSize = 48.0;

  static final RegExp _buttonWordRegex = RegExp(
    r'\b(button|bouton|btn)\b',
    caseSensitive: false,
  );
  static final RegExp _headerWordRegex = RegExp(
    r'\b(header|heading|en-tête|entête)\b',
    caseSensitive: false,
  );
  static final RegExp _imageWordRegex = RegExp(
    r'\b(image|icon|icône|photo)\b',
    caseSensitive: false,
  );

  /// Audits the entire tree rooted at [root] and returns issues grouped by node ID.
  static Map<int, List<SemanticAuditIssue>> audit(SemanticNodeModel root) {
    final Map<int, List<SemanticAuditIssue>> issuesByNode =
        <int, List<SemanticAuditIssue>>{};
    final Map<String, List<SemanticNodeModel>> interactiveByLabel =
        <String, List<SemanticNodeModel>>{};

    void addIssue(SemanticAuditIssue issue) {
      issuesByNode
          .putIfAbsent(issue.nodeId, () => <SemanticAuditIssue>[])
          .add(issue);
    }

    void visit(SemanticNodeModel node) {
      // Descendants merged into an ancestor are never exposed individually to
      // VoiceOver, TalkBack, or semantics debuggers.
      if (node.isMergedIntoParent) {
        return;
      }

      // Audit all reachable nodes, including `isHidden` nodes (which Flutter
      // uses for off-screen items inside a scrollable's cacheExtent that
      // screen readers can still scroll to and focus).
      if (!node.isInvisible) {
        _checkMissingInteractiveLabel(node, addIssue);
        _checkSmallTouchTarget(node, addIssue);
        _checkMissingImageLabel(node, addIssue);
        _checkRedundantRoleInLabel(node, addIssue);

        if (node.isInteractive && node.label.trim().isNotEmpty) {
          final String normalized = node.label.trim().toLowerCase();
          interactiveByLabel
              .putIfAbsent(normalized, () => <SemanticNodeModel>[])
              .add(node);
        }
      }

      // Stop descending at a merge boundary: Flutter absorbs all descendants
      // into this node and sends an empty child list to assistive tech.
      if (node.mergeAllDescendantsIntoThisNode) {
        return;
      }

      for (final SemanticNodeModel child in node.children) {
        visit(child);
      }
    }

    visit(root);

    // Check duplicate interactive labels across the tree.
    for (final MapEntry<String, List<SemanticNodeModel>> entry
        in interactiveByLabel.entries) {
      if (entry.value.length > 1) {
        for (final SemanticNodeModel node in entry.value) {
          addIssue(
            SemanticAuditIssue(
              nodeId: node.id,
              ruleId: 'duplicate_interactive_label',
              severity: AuditSeverity.warning,
              title: 'Duplicate interactive label ("${node.label}")',
              description:
                  '${entry.value.length} interactive elements share the exact '
                  'same label "${node.label}". Screen reader users navigating '
                  'by controls cannot tell them apart.',
              fixSnippet: '''Semantics(
  label: '${node.label} for <specific item>',
  child: yourWidget,
)''',
            ),
          );
        }
      }
    }

    return issuesByNode;
  }

  static void _checkMissingInteractiveLabel(
    SemanticNodeModel node,
    void Function(SemanticAuditIssue) addIssue,
  ) {
    if (!node.isInteractive || node.hasSpokenText) return;
    // Skip container nodes whose children carry spoken labels.
    if (node.children.any((c) => c.hasSpokenText)) return;

    final String snippet = node.flags.contains('isTextField')
        ? '''TextField(
  decoration: const InputDecoration(
    labelText: 'Field label',
    hintText: 'Enter value',
  ),
)'''
        : '''Semantics(
  label: 'Describe this action',
  button: true,
  child: yourWidget,
)
// Or for IconButton:
IconButton(
  tooltip: 'Describe this action',
  icon: const Icon(Icons.edit),
  onPressed: onPressed,
)''';

    addIssue(
      SemanticAuditIssue(
        nodeId: node.id,
        ruleId: 'missing_label_interactive',
        severity: AuditSeverity.error,
        title: 'Interactive element has no accessible label',
        description:
            'This node is interactive (${_interactiveSummary(node)}) but has '
            'no label, value, hint, or tooltip. Screen readers will announce '
            'an unlabeled control.',
        fixSnippet: snippet,
      ),
    );
  }

  static void _checkSmallTouchTarget(
    SemanticNodeModel node,
    void Function(SemanticAuditIssue) addIssue,
  ) {
    final bool hasTap =
        node.actions.contains('tap') || node.actions.contains('longPress');
    final SemanticRect? rect = node.effectiveRect;
    if (!hasTap || rect == null) return;
    if (rect.width <= 0 || rect.height <= 0) return;

    if (rect.width < minTouchTargetSize || rect.height < minTouchTargetSize) {
      addIssue(
        SemanticAuditIssue(
          nodeId: node.id,
          ruleId: 'small_touch_target',
          severity: AuditSeverity.warning,
          title:
              'Touch target too small (${rect.width.toStringAsFixed(0)} × ${rect.height.toStringAsFixed(0)} dp)',
          description:
              'Interactive targets should be at least 48 × 48 dp to remain '
              'easy to tap for users with motor impairments.',
          fixSnippet: '''ConstrainedBox(
  constraints: const BoxConstraints(
    minWidth: 48,
    minHeight: 48,
  ),
  child: yourTappableWidget,
)''',
        ),
      );
    }
  }

  static void _checkMissingImageLabel(
    SemanticNodeModel node,
    void Function(SemanticAuditIssue) addIssue,
  ) {
    if (!node.flags.contains('isImage')) return;
    if (node.label.trim().isNotEmpty || node.tooltip.trim().isNotEmpty) return;

    addIssue(
      SemanticAuditIssue(
        nodeId: node.id,
        ruleId: 'missing_image_label',
        severity: AuditSeverity.warning,
        title: 'Image missing semantic description',
        description:
            'Informative images need a semanticLabel. If this image is purely '
            'decorative, exclude it from the SemanticsTree.',
        fixSnippet: '''// Informative image:
Image.asset(
  'assets/photo.png',
  semanticLabel: 'Description of the image',
)
// Or decorative image:
ExcludeSemantics(
  child: Image.asset('assets/decorative.png'),
)''',
      ),
    );
  }

  static void _checkRedundantRoleInLabel(
    SemanticNodeModel node,
    void Function(SemanticAuditIssue) addIssue,
  ) {
    final String label = node.label.trim();
    if (label.isEmpty) return;

    if (node.flags.contains('isButton') && _buttonWordRegex.hasMatch(label)) {
      final String cleaned = label
          .replaceAll(_buttonWordRegex, '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      addIssue(
        SemanticAuditIssue(
          nodeId: node.id,
          ruleId: 'redundant_role_in_label',
          severity: AuditSeverity.info,
          title: 'Label repeats "button" role',
          description:
              'VoiceOver and TalkBack already announce "button" because '
              '`isButton` is set. Repeating it causes announcements like '
              '"$label, button".',
          fixSnippet: '''Semantics(
  label: '${cleaned.isEmpty ? 'Action name' : cleaned}',
  button: true,
  child: yourButton,
)''',
        ),
      );
    } else if (node.flags.contains('isHeader') &&
        _headerWordRegex.hasMatch(label)) {
      final String cleaned = label
          .replaceAll(_headerWordRegex, '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      addIssue(
        SemanticAuditIssue(
          nodeId: node.id,
          ruleId: 'redundant_role_in_label',
          severity: AuditSeverity.info,
          title: 'Label repeats "header" role',
          description:
              'Screen readers already announce the heading role when '
              '`isHeader` is enabled.',
          fixSnippet: '''Semantics(
  header: true,
  child: Text('${cleaned.isEmpty ? 'Section title' : cleaned}'),
)''',
        ),
      );
    } else if (node.flags.contains('isImage') &&
        _imageWordRegex.hasMatch(label)) {
      final String cleaned = label
          .replaceAll(_imageWordRegex, '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      addIssue(
        SemanticAuditIssue(
          nodeId: node.id,
          ruleId: 'redundant_role_in_label',
          severity: AuditSeverity.info,
          title: 'Label repeats "image" role',
          description:
              'Screen readers already announce "image" when `isImage` is set.',
          fixSnippet: '''Image.asset(
  'assets/photo.png',
  semanticLabel: '${cleaned.isEmpty ? 'Subject description' : cleaned}',
)''',
        ),
      );
    }
  }

  static String _interactiveSummary(SemanticNodeModel node) {
    final List<String> traits = <String>[
      ...node.flags.where(
        (f) =>
            f == 'isButton' ||
            f == 'isLink' ||
            f == 'isTextField' ||
            f == 'isSlider',
      ),
      ...node.actions.where(
        (a) =>
            a == 'tap' ||
            a == 'longPress' ||
            a == 'increase' ||
            a == 'decrease' ||
            a == 'setText',
      ),
    ];
    return traits.isEmpty ? 'interactive' : traits.join(', ');
  }
}
