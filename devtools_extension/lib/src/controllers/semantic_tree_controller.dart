import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/semantic_node.dart';
import '../services/semantic_audit_engine.dart';
import '../services/semantics_tree_service.dart';

/// Controls whether the tree displays the effective screen-reader hierarchy
/// (matching VoiceOver, TalkBack, and `showSemanticsDebugger`) or Flutter's
/// full internal raw `SemanticsNode` hierarchy.
enum SemanticsTreeViewMode {
  effective,
  raw,
}

/// Holds state and interactions for the SemanticsTree viewer, audit engine,
/// traversal order numbering, and live on-device highlight.
class SemanticTreeController extends ChangeNotifier {
  SemanticTreeController({required this.service});

  final SemanticsTreeService service;

  SemanticNodeModel? _rootNode;
  SemanticNodeModel? _selectedNode;
  SemanticsDataSource? _dataSource;
  SemanticsTraversalOrder _traversalOrder = SemanticsTraversalOrder.traversal;
  SemanticsTreeViewMode _viewMode = SemanticsTreeViewMode.effective;
  final Set<int> _expandedIds = <int>{};
  Map<int, List<SemanticAuditIssue>> _issuesByNodeId =
      const <int, List<SemanticAuditIssue>>{};
  Map<int, int> _traversalIndices = const <int, int>{};

  bool _isLoading = false;
  bool _semanticsDisabled = false;
  bool _notConnected = false;
  bool _showIssuesOnly = false;
  bool _highlightEnabled = true;
  String? _errorMessage;

  SemanticNodeModel? get rootNode => _rootNode;
  SemanticNodeModel? get selectedNode => _selectedNode;
  SemanticsDataSource? get dataSource => _dataSource;
  SemanticsTraversalOrder get traversalOrder => _traversalOrder;
  SemanticsTreeViewMode get viewMode => _viewMode;
  Set<int> get expandedIds => _expandedIds;
  Map<int, List<SemanticAuditIssue>> get issuesByNodeId => _issuesByNodeId;
  Map<int, int> get traversalIndices => _traversalIndices;
  bool get isLoading => _isLoading;
  bool get semanticsDisabled => _semanticsDisabled;
  bool get notConnected => _notConnected;
  bool get showIssuesOnly => _showIssuesOnly;
  bool get highlightEnabled => _highlightEnabled;
  String? get errorMessage => _errorMessage;

  bool get canHighlightOnDevice =>
      _dataSource == SemanticsDataSource.extensionJson;

  int get errorCount => _countBySeverity(AuditSeverity.error);
  int get warningCount => _countBySeverity(AuditSeverity.warning);
  int get infoCount => _countBySeverity(AuditSeverity.info);
  int get totalIssueCount => errorCount + warningCount + infoCount;

  List<SemanticAuditIssue> issuesForNode(int nodeId) =>
      _issuesByNodeId[nodeId] ?? const <SemanticAuditIssue>[];

  int? traversalIndexForNode(int nodeId) => _traversalIndices[nodeId];

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final SemanticsFetchResult result = await service.fetchSemanticsTree(
        order: _traversalOrder,
      );
      _notConnected = result.notConnected;
      _semanticsDisabled = result.semanticsDisabled;
      _dataSource = result.source;
      _rootNode = result.root;

      if (_rootNode != null) {
        if (_expandedIds.isEmpty) {
          _rootNode!.collectAllIds(_expandedIds);
        }
        _issuesByNodeId = SemanticAuditEngine.audit(_rootNode!);
        _traversalIndices = _computeTraversalIndices(_rootNode!);

        final int? previousId = _selectedNode?.id;
        if (previousId != null) {
          _selectedNode = _viewMode == SemanticsTreeViewMode.effective
              ? _resolveEffectiveSelection(_rootNode!, previousId)
              : (_rootNode!.findById(previousId) ?? _rootNode);
        } else {
          _selectedNode = _rootNode;
        }
      } else {
        _selectedNode = null;
        _issuesByNodeId = const <int, List<SemanticAuditIssue>>{};
        _traversalIndices = const <int, int>{};
      }
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectNode(SemanticNodeModel node) {
    final bool changed = _selectedNode?.id != node.id;
    _selectedNode = node;
    if (changed) {
      notifyListeners();
    }
    if (_highlightEnabled && canHighlightOnDevice) {
      unawaited(
        service.highlightNode(
          nodeId: node.id,
          traversalIndex: _traversalIndices[node.id],
        ),
      );
    }
  }

  void setViewMode(SemanticsTreeViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    if (_rootNode != null && _selectedNode != null &&
        mode == SemanticsTreeViewMode.effective) {
      _selectedNode = _resolveEffectiveSelection(_rootNode!, _selectedNode!.id);
    }
    notifyListeners();
  }

  Future<void> setTraversalOrder(SemanticsTraversalOrder order) async {
    if (_traversalOrder == order) return;
    _traversalOrder = order;
    notifyListeners();
    await refresh();
  }

  void toggleShowIssuesOnly() {
    _showIssuesOnly = !_showIssuesOnly;
    if (_showIssuesOnly && _rootNode != null) {
      // Expand all so every matching issue is immediately visible.
      _rootNode!.collectAllIds(_expandedIds);
    }
    notifyListeners();
  }

  void toggleHighlight() {
    _highlightEnabled = !_highlightEnabled;
    notifyListeners();
    if (!canHighlightOnDevice) return;

    if (_highlightEnabled && _selectedNode != null) {
      unawaited(
        service.highlightNode(
          nodeId: _selectedNode!.id,
          traversalIndex: _traversalIndices[_selectedNode!.id],
        ),
      );
    } else {
      unawaited(service.highlightNode(nodeId: null));
    }
  }

  void toggleExpanded(int nodeId) {
    if (_expandedIds.contains(nodeId)) {
      _expandedIds.remove(nodeId);
    } else {
      _expandedIds.add(nodeId);
    }
    notifyListeners();
  }

  void expandAll() {
    if (_rootNode == null) return;
    _expandedIds.clear();
    _rootNode!.collectAllIds(_expandedIds);
    notifyListeners();
  }

  void collapseAll() {
    _expandedIds.clear();
    if (_rootNode != null) {
      _expandedIds.add(_rootNode!.id);
    }
    notifyListeners();
  }

  int _countBySeverity(AuditSeverity severity) {
    int count = 0;
    for (final List<SemanticAuditIssue> list in _issuesByNodeId.values) {
      for (final SemanticAuditIssue issue in list) {
        if (issue.severity == severity) count++;
      }
    }
    return count;
  }

  static SemanticNodeModel _resolveEffectiveSelection(
    SemanticNodeModel root,
    int targetId,
  ) {
    // Check if targetId is already visible in the effective tree.
    SemanticNodeModel? findInEffective(SemanticNodeModel node) {
      if (node.id == targetId) return node;
      for (final SemanticNodeModel child in node.effectiveChildren) {
        final SemanticNodeModel? match = findInEffective(child);
        if (match != null) return match;
      }
      return null;
    }

    final SemanticNodeModel? direct = findInEffective(root);
    if (direct != null) return direct;

    // Otherwise locate the nearest visible ancestor (e.g. merge boundary for a
    // merged child) or first effective child (for a collapsed structural wrapper).
    SemanticNodeModel? locateNearest(
      SemanticNodeModel node,
      SemanticNodeModel nearestVisible,
    ) {
      final bool isVisible =
          identical(node, root) ||
          (!node.isMergedIntoParent && !node.isStructuralWrapper);
      final SemanticNodeModel currentVisible =
          isVisible ? node : nearestVisible;

      if (node.id == targetId) {
        if (!isVisible && node.isStructuralWrapper) {
          final List<SemanticNodeModel> lifted = node.effectiveChildren;
          if (lifted.isNotEmpty) return lifted.first;
        }
        return currentVisible;
      }

      for (final SemanticNodeModel child in node.children) {
        final SemanticNodeModel? found = locateNearest(child, currentVisible);
        if (found != null) return found;
      }
      return null;
    }

    return locateNearest(root, root) ?? root;
  }

  static Map<int, int> _computeTraversalIndices(SemanticNodeModel root) {
    final Map<int, int> indices = <int, int>{};
    int nextIndex = 1;

    void visit(SemanticNodeModel node) {
      if (node.isMergedIntoParent) {
        return;
      }
      if (node.isSpokenOrFocusable) {
        indices[node.id] = nextIndex++;
      }
      if (node.mergeAllDescendantsIntoThisNode) {
        return;
      }
      for (final SemanticNodeModel child in node.children) {
        visit(child);
      }
    }

    visit(root);
    return indices;
  }
}
