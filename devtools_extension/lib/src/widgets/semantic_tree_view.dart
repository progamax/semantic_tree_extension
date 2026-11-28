import 'package:flutter/material.dart';

import '../models/semantic_node.dart';

/// A flattened row representing a visible node in the interactive tree.
class _TreeRow {
  const _TreeRow({
    required this.node,
    required this.depth,
  });

  final SemanticNodeModel node;
  final int depth;
}

/// Interactive SemanticsTree list view with indentation, expand/collapse
/// toggles, node IDs, labels, and compact flag/action badges.
class SemanticTreeView extends StatelessWidget {
  const SemanticTreeView({
    super.key,
    required this.rootNode,
    required this.selectedNodeId,
    required this.expandedIds,
    required this.onSelectNode,
    required this.onToggleExpanded,
  });

  final SemanticNodeModel rootNode;
  final int? selectedNodeId;
  final Set<int> expandedIds;
  final ValueChanged<SemanticNodeModel> onSelectNode;
  final ValueChanged<int> onToggleExpanded;

  List<_TreeRow> _buildVisibleRows() {
    final List<_TreeRow> rows = <_TreeRow>[];
    void visit(SemanticNodeModel node, int depth) {
      rows.add(_TreeRow(node: node, depth: depth));
      if (node.hasChildren && expandedIds.contains(node.id)) {
        for (final SemanticNodeModel child in node.children) {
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

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: rows.length,
      itemBuilder: (BuildContext context, int index) {
        final _TreeRow row = rows[index];
        final SemanticNodeModel node = row.node;
        final bool isSelected = node.id == selectedNodeId;
        final bool isExpanded = expandedIds.contains(node.id);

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
            child: Row(
              children: [
                if (node.hasChildren)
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
                const SizedBox(width: 4),
                Text(
                  '#${node.id}',
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    node.displayTitle,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                      fontStyle: node.label.isEmpty &&
                              node.value.isEmpty &&
                              node.hint.isEmpty
                          ? FontStyle.italic
                          : FontStyle.normal,
                      color: node.isInvisible
                          ? colorScheme.onSurfaceVariant.withValues(alpha: 0.6)
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ..._buildKeyBadges(context, node),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildKeyBadges(BuildContext context, SemanticNodeModel node) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<Widget> badges = <Widget>[];

    const Set<String> highlightedFlags = <String>{
      'isButton',
      'isHeader',
      'isTextField',
      'isSlider',
      'isLink',
      'isImage',
      'isChecked',
      'isToggled',
      'isFocused',
      'isHidden',
      'isDisabled',
    };

    for (final String flag in node.flags) {
      if (badges.length >= 3) break;
      if (highlightedFlags.contains(flag)) {
        final String shortName =
            flag.startsWith('is') && flag.length > 2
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

    return badges;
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
