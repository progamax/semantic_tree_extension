import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/semantic_node.dart';
import '../services/screen_reader_simulator.dart';
import '../services/semantic_audit_engine.dart';

/// Right-hand details inspector displaying:
/// 1. Live VoiceOver / TalkBack spoken preview
/// 2. Automated Accessibility Audit & copyable Quick Fix snippets
/// 3. Full semantic properties, geometry, flags, actions, and tags
class SemanticNodeDetailsPane extends StatefulWidget {
  const SemanticNodeDetailsPane({
    super.key,
    required this.node,
    this.issues = const <SemanticAuditIssue>[],
    this.traversalIndex,
  });

  final SemanticNodeModel? node;
  final List<SemanticAuditIssue> issues;
  final int? traversalIndex;

  @override
  State<SemanticNodeDetailsPane> createState() =>
      _SemanticNodeDetailsPaneState();
}

class _SemanticNodeDetailsPaneState extends State<SemanticNodeDetailsPane> {
  ScreenReaderPlatform _platform = ScreenReaderPlatform.voiceOver;

  @override
  Widget build(BuildContext context) {
    final SemanticNodeModel? selected = widget.node;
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
    final ScreenReaderAnnouncement announcement =
        ScreenReaderSimulator.simulate(selected, platform: _platform);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ScreenReaderPreviewCard(
            platform: _platform,
            announcement: announcement,
            onPlatformChanged: (ScreenReaderPlatform value) {
              setState(() => _platform = value);
            },
          ),
          if (selected.sourceInfo != null) ...[
            const SizedBox(height: 12),
            _SourceLocationCard(sourceInfo: selected.sourceInfo!),
          ],
          if (widget.issues.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionTitle(
              title: 'Accessibility Audit (${widget.issues.length})',
            ),
            for (final SemanticAuditIssue issue in widget.issues) ...[
              _AuditIssueCard(issue: issue),
              const SizedBox(height: 8),
            ],
          ],
          const Divider(height: 20),
          _SectionTitle(title: 'Node #${selected.id}'),
          if (widget.traversalIndex != null)
            _PropertyRow(
              label: 'Traversal order',
              value: '#${widget.traversalIndex}',
            ),
          _PropertyRow(label: 'Children', value: '${selected.children.length}'),
          _PropertyRow(
            label: 'Merge descendants',
            value: selected.mergeAllDescendantsIntoThisNode ? 'true' : 'false',
          ),
          if (selected.isMergedIntoParent)
            const _PropertyRow(
              label: 'Merged into parent',
              value: 'true (absorbed by ancestor merge boundary)',
            ),
          if (selected.mergeAllDescendantsIntoThisNode &&
              selected.mergedDescendants.isNotEmpty)
            _PropertyRow(
              label: 'Merged descendants',
              value: selected.mergedDescendants
                  .map(
                    (SemanticNodeModel d) => d.sourceInfo != null
                        ? '#${d.id} ${d.sourceInfo!.widgetType}'
                        : '#${d.id}',
                  )
                  .join(', '),
              monospace: true,
            ),
          if (selected.indexInParent != null)
            _PropertyRow(
              label: 'Index in parent',
              value: '${selected.indexInParent}',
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
          if (selected.globalRect != null)
            _PropertyRow(
              label: 'Global Rect',
              value: selected.globalRect!.toFormattedString(),
              monospace: true,
            ),
          _PropertyRow(
            label: 'Local Rect',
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

class _SourceLocationCard extends StatefulWidget {
  const _SourceLocationCard({required this.sourceInfo});

  final SemanticSourceInfo sourceInfo;

  @override
  State<_SourceLocationCard> createState() => _SourceLocationCardState();
}

class _SourceLocationCardState extends State<_SourceLocationCard> {
  bool _copied = false;

  Future<void> _copyLocation() async {
    final String? loc = widget.sourceInfo.detailedLocation;
    if (loc == null) return;
    await Clipboard.setData(ClipboardData(text: loc));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final SemanticSourceInfo info = widget.sourceInfo;
    final String? locationText = info.detailedLocation;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.code, size: 16, color: colorScheme.tertiary),
              Text(
                'Widget & Source Location',
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: info.isLocalProject
                      ? colorScheme.tertiaryContainer
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  info.isLocalProject ? 'Project widget' : 'Framework widget',
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: info.isLocalProject
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _PropertyRow(
            label: 'Widget',
            value: info.widgetType,
            monospace: true,
          ),
          _PropertyRow(
            label: 'RenderObject',
            value: info.renderObjectType,
            monospace: true,
          ),
          if (locationText != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(
                      'Source',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      locationText,
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: _copyLocation,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _copied ? Icons.check : Icons.copy,
                            size: 13,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _copied ? 'Copied' : 'Copy',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ScreenReaderPreviewCard extends StatelessWidget {
  const _ScreenReaderPreviewCard({
    required this.platform,
    required this.announcement,
    required this.onPlatformChanged,
  });

  final ScreenReaderPlatform platform;
  final ScreenReaderAnnouncement announcement;
  final ValueChanged<ScreenReaderPlatform> onPlatformChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    announcement.isSkipped
                        ? Icons.volume_off_outlined
                        : Icons.record_voice_over_outlined,
                    size: 16,
                    color: announcement.isSkipped
                        ? colorScheme.onSurfaceVariant
                        : colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Screen Reader Preview',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PlatformChip(
                    label: 'VoiceOver',
                    selected: platform == ScreenReaderPlatform.voiceOver,
                    onTap: () =>
                        onPlatformChanged(ScreenReaderPlatform.voiceOver),
                  ),
                  const SizedBox(width: 4),
                  _PlatformChip(
                    label: 'TalkBack',
                    selected: platform == ScreenReaderPlatform.talkBack,
                    onTap: () =>
                        onPlatformChanged(ScreenReaderPlatform.talkBack),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (announcement.isSkipped)
            Text(
              'Skipped: ${announcement.skipReason}',
              style: textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
                color: colorScheme.onSurfaceVariant,
              ),
            )
          else
            SelectableText(
              '« ${announcement.utterance} »',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}

class _PlatformChip extends StatelessWidget {
  const _PlatformChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? colorScheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
        ),
      ),
    );
  }
}

class _AuditIssueCard extends StatefulWidget {
  const _AuditIssueCard({required this.issue});

  final SemanticAuditIssue issue;

  @override
  State<_AuditIssueCard> createState() => _AuditIssueCardState();
}

class _AuditIssueCardState extends State<_AuditIssueCard> {
  bool _copied = false;

  Future<void> _copySnippet() async {
    await Clipboard.setData(ClipboardData(text: widget.issue.fixSnippet));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final (IconData icon, Color accent) = switch (widget.issue.severity) {
      AuditSeverity.error => (Icons.error, colorScheme.error),
      AuditSeverity.warning => (Icons.warning_amber_rounded, Colors.amber.shade700),
      AuditSeverity.info => (Icons.info_outline, colorScheme.primary),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.issue.title,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            widget.issue.description,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Suggested Quick Fix',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: _copySnippet,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _copied ? Icons.check : Icons.copy,
                              size: 13,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _copied ? 'Copied' : 'Copy',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  widget.issue.fixSnippet,
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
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
