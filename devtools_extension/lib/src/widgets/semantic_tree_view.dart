import 'package:flutter/material.dart';

import '../controllers/semantic_tree_controller.dart';
import '../models/semantic_node.dart';
import '../services/semantic_audit_engine.dart';

/// A flattened row representing a visible node in the interactive tree.
class _TreeRow {
  const _TreeRow({
    required this.node,
    required this.depth,
    required this.visibleChildren,
  });

  final SemanticNodeModel node;
  final int depth;
  final List<SemanticNodeModel> visibleChildren;

  bool get hasVisibleChildren => visibleChildren.isNotEmpty;
}

/// Interactive SemanticsTree list view with indentation, expand/collapse
/// toggles, traversal order pills, audit severity icons, and flag/action badges.
class SemanticTreeView extends StatelessWidget {
  const SemanticTreeView({
    super.key,
    required this.rootNode,
    required this.selectedNodeId,
    required this.expandedIds,
    required this.issuesByNodeId,
    required this.traversalIndices,
    required this.showIssuesOnly,
    this.viewMode = SemanticsTreeViewMode.effective,
    required this.onSelectNode,
    required this.onToggleExpanded,
  });

  final SemanticNodeModel rootNode;
  final int? selectedNodeId;
  final Set<int> expandedIds;
  final Map<int, List<SemanticAuditIssue>> issuesByNodeId;
  final Map<int, int> traversalIndices;
  final bool showIssuesOnly;
  final SemanticsTreeViewMode viewMode;
  final ValueChanged<SemanticNodeModel> onSelectNode;
  final ValueChanged<int> onToggleExpanded;

  List<SemanticNodeModel> _childrenFor(SemanticNodeModel node) {
    return viewMode == SemanticsTreeViewMode.effective
        ? node.effectiveChildren
        : node.children;
  }

  bool _subtreeHasIssue(SemanticNodeModel node) {
    if ((issuesByNodeId[node.id]?.isNotEmpty) ?? false) return true;
    for (final SemanticNodeModel child in _childrenFor(node)) {
      if (_subtreeHasIssue(child)) return true;
    }
    return false;
  }

  List<_TreeRow> _buildVisibleRows() {
    final List<_TreeRow> rows = <_TreeRow>[];
    void visit(SemanticNodeModel node, int depth) {
      if (showIssuesOnly && !_subtreeHasIssue(node)) return;
      final List<SemanticNodeModel> visibleChildren = _childrenFor(node);
      rows.add(
        _TreeRow(
          node: node,
          depth: depth,
          visibleChildren: visibleChildren,
        ),
      );
      if (visibleChildren.isNotEmpty && expandedIds.contains(node.id)) {
        for (final SemanticNodeModel child in visibleChildren) {
          visit(child, depth + 1);
        }
      }
    }

    visit(rootNode, 0);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final List<_TreeRow> rows = _buildVisibleRows();
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (rows.isEmpty && showIssuesOnly) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 36,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                'No accessibility issues detected!',
                style: textTheme.titleSmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: rows.length,
      itemBuilder: (BuildContext context, int index) {
        final _TreeRow row = rows[index];
        final SemanticNodeModel node = row.node;
        final bool isSelected = node.id == selectedNodeId;
        final bool isExpanded = expandedIds.contains(node.id);
        final int? traversalIndex = traversalIndices[node.id];
        final List<SemanticAuditIssue> nodeIssues =
            issuesByNodeId[node.id] ?? const <SemanticAuditIssue>[];
        final bool isDimmed =
            node.isInvisible || node.isMergedIntoParent || node.isStructuralWrapper;

        return InkWell(
          onTap: () => onSelectNode(node),
          child: Container(
            color: isSelected
                ? colorScheme.primaryContainer.withValues(alpha: 0.55)
                : null,
            padding: EdgeInsets.only(
              left: 8.0 + row.depth * 18.0,
              right: 12.0,
              top: 4.0,
              bottom: 4.0,
            ),
            child: Opacity(
              opacity: node.isMergedIntoParent ? 0.6 : 1.0,
              child: Row(
                children: [
                  if (row.hasVisibleChildren)
                    InkWell(
                      onTap: () => onToggleExpanded(node.id),
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_right,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 20),
                  if (traversalIndex != null) ...[
                    const SizedBox(width: 2),
                    Tooltip(
                      message: 'Screen reader traversal order #$traversalIndex',
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: colorScheme.outlineVariant,
                          ),
                        ),
                        child: Text(
                          '$traversalIndex',
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Text(
                    '#${node.id}',
                    style: textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      color: isDimmed
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.primary,
                    ),
                  ),
                  if (node.sourceInfo != null) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: node.sourceInfo!.shortLocation != null
                          ? '${node.sourceInfo!.widgetType} (${node.sourceInfo!.shortLocation})'
                          : node.sourceInfo!.widgetType,
                      child: Text(
                        node.sourceInfo!.widgetType,
                        style: textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: node.sourceInfo!.isLocalProject
                              ? colorScheme.tertiary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      node.displayTitle,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                        fontStyle: (node.label.isEmpty &&
                                    node.value.isEmpty &&
                                    node.hint.isEmpty) ||
                                node.isMergedIntoParent
                            ? FontStyle.italic
                            : FontStyle.normal,
                        color: isDimmed
                            ? colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.7)
                            : colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (nodeIssues.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    _AuditIndicator(issues: nodeIssues),
                  ],
                  const SizedBox(width: 6),
                  ..._buildKeyBadges(context, node),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildKeyBadges(BuildContext context, SemanticNodeModel node) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<Widget> badges = <Widget>[];

    if (node.isMergedIntoParent) {
      badges.add(
        _InlineBadge(
          label: 'merged up',
          backgroundColor: colorScheme.surfaceContainerHighest,
          foregroundColor: colorScheme.onSurfaceVariant,
        ),
      );
    }

    // Tri-state checkbox / switch badges (including unchecked & off states)
    if (node.flags.contains('isMixed')) {
      badges.add(
        _InlineBadge(
          label: 'mixed',
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
        ),
      );
    } else if (node.flags.contains('isChecked')) {
      badges.add(
        _InlineBadge(
          label: 'checked',
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
        ),
      );
    } else if (node.flags.contains('hasCheckedState')) {
      badges.add(
        _InlineBadge(
          label: 'unchecked',
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
        ),
      );
    }

    if (node.flags.contains('isToggled')) {
      badges.add(
        _InlineBadge(
          label: 'on',
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
        ),
      );
    } else if (node.flags.contains('hasToggledState')) {
      badges.add(
        _InlineBadge(
          label: 'off',
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
        ),
      );
    }

    const Set<String> highlightedFlags = <String>{
      'isButton',
      'isHeader',
      'isTextField',
      'isSlider',
      'isLink',
      'isImage',
      'isFocused',
      'isHidden',
      'isDisabled',
    };

    for (final String flag in node.flags) {
      if (badges.length >= 3) break;
      if (highlightedFlags.contains(flag)) {
        final String shortName = flag.startsWith('is') && flag.length > 2
            ? flag[2].toLowerCase() + flag.substring(3)
            : flag;
        badges.add(
          _InlineBadge(
            label: shortName,
            backgroundColor: colorScheme.secondaryContainer,
            foregroundColor: colorScheme.onSecondaryContainer,
          ),
        );
      }
    }

    if (node.actions.isNotEmpty && badges.length < 4) {
      badges.add(
        _InlineBadge(
          label: node.actions.length == 1
              ? node.actions.first
              : '${node.actions.length} actions',
          backgroundColor: colorScheme.tertiaryContainer,
          foregroundColor: colorScheme.onTertiaryContainer,
        ),
      );
    }

    if (node.mergeAllDescendantsIntoThisNode &&
        node.mergedDescendants.isNotEmpty &&
        badges.length < 5) {
      badges.add(
        _InlineBadge(
          label: 'merged',
          backgroundColor: colorScheme.surfaceContainerHighest,
          foregroundColor: colorScheme.onSurfaceVariant,
        ),
      );
    }

    return badges;
  }
}

class _AuditIndicator extends StatelessWidget {
  const _AuditIndicator({required this.issues});

  final List<SemanticAuditIssue> issues;

  @override
  Widget build(BuildContext context) {
    final bool hasError =
        issues.any((issue) => issue.severity == AuditSeverity.error);
    final bool hasWarning =
        issues.any((issue) => issue.severity == AuditSeverity.warning);

    final IconData icon;
    final Color color;
    if (hasError) {
      icon = Icons.error;
      color = Theme.of(context).colorScheme.error;
    } else if (hasWarning) {
      icon = Icons.warning_amber_rounded;
      color = Colors.amber.shade700;
    } else {
      icon = Icons.info_outline;
      color = Theme.of(context).colorScheme.primary;
    }

    final String tooltip = issues.map((e) => '• ${e.title}').join('\n');

    return Tooltip(
      message: tooltip,
      child: Icon(icon, size: 15, color: color),
    );
  }
}

class _InlineBadge extends StatelessWidget {
  const _InlineBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontSize: 10,
            ),
      ),
    );
  }
}
