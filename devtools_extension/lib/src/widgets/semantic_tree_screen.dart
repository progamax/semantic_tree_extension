import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/material.dart';

import '../controllers/semantic_tree_controller.dart';
import '../services/semantics_tree_service.dart';
import 'semantic_node_details_pane.dart';
import 'semantic_tree_view.dart';

/// Main DevTools screen presenting the SemanticsTree on the left and the
/// selected node's source location, audit quick fixes, and semantic properties
/// on the right.
class SemanticTreeScreen extends StatefulWidget {
  const SemanticTreeScreen({
    super.key,
    required this.controller,
  });

  final SemanticTreeController controller;

  @override
  State<SemanticTreeScreen> createState() => _SemanticTreeScreenState();
}

class _SemanticTreeScreenState extends State<SemanticTreeScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.refresh();
  }

  SemanticTreeController get _controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        final int? selectedId = _controller.selectedNode?.id;
        return Column(
          children: [
            _buildToolbar(context),
            const SizedBox(height: denseSpacing),
            Expanded(
              child: SplitPane(
                axis: Axis.horizontal,
                initialFractions: const <double>[0.55, 0.45],
                children: [
                  RoundedOutlinedBorder(
                    clip: true,
                    child: Column(
                      children: [
                        AreaPaneHeader(
                          title: Text(
                            _controller.rootNode != null
                                ? _controller.viewMode ==
                                        SemanticsTreeViewMode.effective
                                    ? 'Semantics Tree (${_controller.rootNode!.effectiveNodeCount} nodes)'
                                    : 'Semantics Tree (${_controller.rootNode!.totalNodeCount} raw nodes)'
                                : 'Semantics Tree',
                          ),
                          includeTopBorder: false,
                        ),
                        Expanded(child: _buildTreeContent(context)),
                      ],
                    ),
                  ),
                  RoundedOutlinedBorder(
                    clip: true,
                    child: Column(
                      children: [
                        AreaPaneHeader(
                          title: Text(
                            selectedId != null
                                ? 'Node Details (#$selectedId)'
                                : 'Node Details',
                          ),
                          includeTopBorder: false,
                        ),
                        Expanded(
                          child: SemanticNodeDetailsPane(
                            node: _controller.selectedNode,
                            issues: selectedId != null
                                ? _controller.issuesForNode(selectedId)
                                : const [],
                            traversalIndex: selectedId != null
                                ? _controller.traversalIndexForNode(selectedId)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Wrap(
      spacing: denseSpacing,
      runSpacing: denseSpacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DevToolsButton(
          icon: Icons.refresh,
          label: 'Refresh',
          onPressed: _controller.isLoading ? null : _controller.refresh,
        ),
        DevToolsButton(
          icon: Icons.unfold_more,
          label: 'Expand All',
          onPressed:
              _controller.rootNode == null ? null : _controller.expandAll,
        ),
        DevToolsButton(
          icon: Icons.unfold_less,
          label: 'Collapse All',
          onPressed:
              _controller.rootNode == null ? null : _controller.collapseAll,
        ),
        _ViewModeToggle(
          mode: _controller.viewMode,
          onChanged: _controller.setViewMode,
        ),
        _TraversalOrderToggle(
          order: _controller.traversalOrder,
          onChanged: _controller.isLoading
              ? null
              : (SemanticsTraversalOrder order) =>
                  _controller.setTraversalOrder(order),
        ),
        Tooltip(
          message: _controller.canHighlightOnDevice
              ? 'Highlight selected SemanticsNode directly on the running app'
              : 'Requires SemanticTreeExtension.ensureInitialized() in the target app',
          child: Opacity(
            opacity: _controller.canHighlightOnDevice ? 1.0 : 0.45,
            child: IgnorePointer(
              ignoring: !_controller.canHighlightOnDevice,
              child: DevToolsToggleButton(
                icon: Icons.highlight_alt,
                message: 'Highlight on device',
                isSelected: _controller.canHighlightOnDevice &&
                    _controller.highlightEnabled,
                onPressed: _controller.toggleHighlight,
              ),
            ),
          ),
        ),
        if (_controller.rootNode != null)
          _AuditSummaryButton(
            errorCount: _controller.errorCount,
            warningCount: _controller.warningCount,
            infoCount: _controller.infoCount,
            showIssuesOnly: _controller.showIssuesOnly,
            onTap: _controller.toggleShowIssuesOnly,
          ),
        if (_controller.dataSource != null)
          _DataSourceBadge(source: _controller.dataSource!),
      ],
    );
  }

  Widget _buildTreeContent(BuildContext context) {
    if (_controller.isLoading && _controller.rootNode == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_controller.errorMessage != null) {
      return _StatusMessage(
        icon: Icons.error_outline,
        title: 'Failed to load SemanticsTree',
        subtitle: _controller.errorMessage!,
      );
    }

    if (_controller.notConnected) {
      return const _StatusMessage(
        icon: Icons.link_off,
        title: 'No Flutter app connected',
        subtitle:
            'Run a Flutter application in debug or profile mode and connect DevTools.',
      );
    }

    if (_controller.semanticsDisabled) {
      return const _StatusMessage(
        icon: Icons.accessibility_new,
        title: 'Semantics are not enabled in the target app',
        subtitle:
            'Call SemanticTreeExtension.ensureInitialized() in main(), '
            'enable SemanticsBinding.instance.ensureSemantics(), '
            'or turn on VoiceOver / TalkBack, then click Refresh.',
      );
    }

    if (_controller.rootNode == null) {
      return const _StatusMessage(
        icon: Icons.account_tree_outlined,
        title: 'No SemanticsNode found',
        subtitle: 'Click Refresh once the application has rendered a frame.',
      );
    }

    return SemanticTreeView(
      rootNode: _controller.rootNode!,
      selectedNodeId: _controller.selectedNode?.id,
      expandedIds: _controller.expandedIds,
      issuesByNodeId: _controller.issuesByNodeId,
      traversalIndices: _controller.traversalIndices,
      showIssuesOnly: _controller.showIssuesOnly,
      viewMode: _controller.viewMode,
      onSelectNode: _controller.selectNode,
      onToggleExpanded: _controller.toggleExpanded,
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({
    required this.mode,
    required this.onChanged,
  });

  final SemanticsTreeViewMode mode;
  final ValueChanged<SemanticsTreeViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message:
          'Effective: matches VoiceOver, TalkBack & showSemanticsDebugger\n'
          'Raw: full internal Flutter SemanticsNode hierarchy',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OrderSegment(
              label: 'Effective',
              selected: mode == SemanticsTreeViewMode.effective,
              onTap: () => onChanged(SemanticsTreeViewMode.effective),
            ),
            _OrderSegment(
              label: 'Raw',
              selected: mode == SemanticsTreeViewMode.raw,
              onTap: () => onChanged(SemanticsTreeViewMode.raw),
            ),
          ],
        ),
      ),
    );
  }
}

class _TraversalOrderToggle extends StatelessWidget {
  const _TraversalOrderToggle({
    required this.order,
    required this.onChanged,
  });

  final SemanticsTraversalOrder order;
  final ValueChanged<SemanticsTraversalOrder>? onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _OrderSegment(
            label: 'Traversal',
            selected: order == SemanticsTraversalOrder.traversal,
            onTap: onChanged == null
                ? null
                : () => onChanged!(SemanticsTraversalOrder.traversal),
          ),
          _OrderSegment(
            label: 'Hit Test',
            selected: order == SemanticsTraversalOrder.inverseHitTest,
            onTap: onChanged == null
                ? null
                : () => onChanged!(SemanticsTraversalOrder.inverseHitTest),
          ),
        ],
      ),
    );
  }
}

class _OrderSegment extends StatelessWidget {
  const _OrderSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colorScheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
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

class _AuditSummaryButton extends StatelessWidget {
  const _AuditSummaryButton({
    required this.errorCount,
    required this.warningCount,
    required this.infoCount,
    required this.showIssuesOnly,
    required this.onTap,
  });

  final int errorCount;
  final int warningCount;
  final int infoCount;
  final bool showIssuesOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final int total = errorCount + warningCount + infoCount;

    final Color accent;
    final IconData icon;
    if (errorCount > 0) {
      accent = colorScheme.error;
      icon = Icons.error_outline;
    } else if (warningCount > 0) {
      accent = Colors.amber.shade700;
      icon = Icons.warning_amber_rounded;
    } else {
      accent = colorScheme.primary;
      icon = Icons.check_circle_outline;
    }

    final String label = total == 0
        ? 'No issues'
        : <String>[
            if (errorCount > 0) '$errorCount err',
            if (warningCount > 0) '$warningCount warn',
            if (infoCount > 0) '$infoCount info',
          ].join(' · ');

    return Tooltip(
      message: showIssuesOnly
          ? 'Showing issues only — click to show full tree'
          : 'Click to filter tree to accessibility issues only',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: showIssuesOnly
                ? accent.withValues(alpha: 0.2)
                : accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: showIssuesOnly ? accent : accent.withValues(alpha: 0.45),
              width: showIssuesOnly ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 4),
              Text(
                showIssuesOnly ? 'Issues only ($label)' : label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DataSourceBadge extends StatelessWidget {
  const _DataSourceBadge({required this.source});

  final SemanticsDataSource source;

  @override
  Widget build(BuildContext context) {
    final bool isJson = source == SemanticsDataSource.extensionJson;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: isJson
          ? 'Connected to ext.semantic_tree_extension.getSemanticsTree (JSON)'
          : 'Using fallback ext.flutter.debugDumpSemanticsTreeIn*',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isJson
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isJson ? Icons.bolt : Icons.text_snippet_outlined,
              size: 14,
              color: isJson
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              isJson ? 'JSON Extension' : 'Native Fallback',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isJson
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 36, color: colorScheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
