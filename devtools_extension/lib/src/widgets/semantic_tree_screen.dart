import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/material.dart';

import '../controllers/semantic_tree_controller.dart';
import '../services/semantics_tree_service.dart';
import 'semantic_node_details_pane.dart';
import 'semantic_tree_view.dart';

/// Main DevTools screen presenting the SemanticsTree on the left and the
/// selected node's property inspector on the right.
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
                                ? 'Semantics Tree (${_controller.rootNode!.totalNodeCount} nodes)'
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
                            _controller.selectedNode != null
                                ? 'Node Details (#${_controller.selectedNode!.id})'
                                : 'Node Details',
                          ),
                          includeTopBorder: false,
                        ),
                        Expanded(
                          child: SemanticNodeDetailsPane(
                            node: _controller.selectedNode,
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
    return Row(
      children: [
        DevToolsButton(
          icon: Icons.refresh,
          label: 'Refresh',
          onPressed: _controller.isLoading ? null : _controller.refresh,
        ),
        const SizedBox(width: denseSpacing),
        DevToolsButton(
          icon: Icons.unfold_more,
          label: 'Expand All',
          onPressed:
              _controller.rootNode == null ? null : _controller.expandAll,
        ),
        const SizedBox(width: denseSpacing),
        DevToolsButton(
          icon: Icons.unfold_less,
          label: 'Collapse All',
          onPressed:
              _controller.rootNode == null ? null : _controller.collapseAll,
        ),
        const Spacer(),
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
      onSelectNode: _controller.selectNode,
      onToggleExpanded: _controller.toggleExpanded,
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
          : 'Using fallback ext.flutter.debugDumpSemanticsTreeInTraversalOrder',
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
