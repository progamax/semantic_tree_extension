import 'package:flutter/material.dart';

import '../models/semantic_node.dart';

/// Right-hand details inspector displaying all semantic properties of the
/// currently selected [SemanticNodeModel].
class SemanticNodeDetailsPane extends StatelessWidget {
  const SemanticNodeDetailsPane({
    super.key,
    required this.node,
  });

  final SemanticNodeModel? node;

  @override
  Widget build(BuildContext context) {
    final SemanticNodeModel? selected = node;
    if (selected == null) {
      return Center(
        child: Text(
          'Select a SemanticsNode in the tree to inspect its properties.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }

    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: 'Node #${selected.id}'),
          _PropertyRow(label: 'Children', value: '${selected.children.length}'),
          _PropertyRow(
            label: 'Merge descendants',
            value: selected.mergeAllDescendantsIntoThisNode ? 'true' : 'false',
          ),
          if (selected.isInvisible)
            const _PropertyRow(label: 'Invisible', value: 'true'),
          const Divider(height: 20),
          const _SectionTitle(title: 'Text & Semantics'),
          _PropertyRow(label: 'Label', value: selected.label),
          _PropertyRow(label: 'Value', value: selected.value),
          _PropertyRow(label: 'Hint', value: selected.hint),
          _PropertyRow(label: 'Tooltip', value: selected.tooltip),
          if (selected.increasedValue.isNotEmpty)
            _PropertyRow(
              label: 'Increased value',
              value: selected.increasedValue,
            ),
          if (selected.decreasedValue.isNotEmpty)
            _PropertyRow(
              label: 'Decreased value',
              value: selected.decreasedValue,
            ),
          if (selected.textDirection != null)
            _PropertyRow(
              label: 'Text direction',
              value: selected.textDirection!,
            ),
          const Divider(height: 20),
          const _SectionTitle(title: 'Geometry'),
          _PropertyRow(
            label: 'Rect',
            value: selected.rect?.toFormattedString() ?? '—',
            monospace: true,
          ),
          const Divider(height: 20),
          _SectionTitle(title: 'Flags (${selected.flags.length})'),
          if (selected.flags.isEmpty)
            const _EmptyHint('No flags')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selected.flags
                  .map(
                    (flag) => _DetailChip(
                      label: flag,
                      backgroundColor: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                    ),
                  )
                  .toList(),
            ),
          const Divider(height: 20),
          _SectionTitle(title: 'Actions (${selected.actions.length})'),
          if (selected.actions.isEmpty)
            const _EmptyHint('No actions')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selected.actions
                  .map(
                    (action) => _DetailChip(
                      label: action,
                      backgroundColor: colorScheme.tertiaryContainer,
                      foregroundColor: colorScheme.onTertiaryContainer,
                    ),
                  )
                  .toList(),
            ),
          if (selected.tags.isNotEmpty) ...[
            const Divider(height: 20),
            _SectionTitle(title: 'Tags (${selected.tags.length})'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selected.tags
                  .map(
                    (tag) => _DetailChip(
                      label: tag,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      foregroundColor: colorScheme.onSurface,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final bool isEmpty = value.isEmpty;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          Expanded(
            child: SelectableText(
              isEmpty ? '—' : value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFamily: monospace ? 'monospace' : null,
                    color: isEmpty
                        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                        : colorScheme.onSurface,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontFamily: 'monospace',
            ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
    );
  }
}
