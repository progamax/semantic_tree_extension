import 'package:flutter/foundation.dart';

import '../models/semantic_node.dart';
import '../services/semantics_tree_service.dart';

/// Holds state and interactions for the SemanticsTree viewer.
class SemanticTreeController extends ChangeNotifier {
  SemanticTreeController({required this.service});

  final SemanticsTreeService service;

  SemanticNodeModel? _rootNode;
  SemanticNodeModel? _selectedNode;
  SemanticsDataSource? _dataSource;
  final Set<int> _expandedIds = <int>{};
  bool _isLoading = false;
  bool _semanticsDisabled = false;
  bool _notConnected = false;
  String? _errorMessage;

  SemanticNodeModel? get rootNode => _rootNode;
  SemanticNodeModel? get selectedNode => _selectedNode;
  SemanticsDataSource? get dataSource => _dataSource;
  Set<int> get expandedIds => _expandedIds;
  bool get isLoading => _isLoading;
  bool get semanticsDisabled => _semanticsDisabled;
  bool get notConnected => _notConnected;
  String? get errorMessage => _errorMessage;

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final SemanticsFetchResult result = await service.fetchSemanticsTree();
      _notConnected = result.notConnected;
      _semanticsDisabled = result.semanticsDisabled;
      _dataSource = result.source;
      _rootNode = result.root;

      if (_rootNode != null) {
        if (_expandedIds.isEmpty) {
          // Expand all nodes on first load for immediate visibility.
          _rootNode!.collectAllIds(_expandedIds);
        }
        // Preserve previous selection if the node ID still exists.
        final int? previousId = _selectedNode?.id;
        _selectedNode = previousId != null
            ? (_rootNode!.findById(previousId) ?? _rootNode)
            : _rootNode;
      } else {
        _selectedNode = null;
      }
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectNode(SemanticNodeModel node) {
    if (_selectedNode?.id == node.id) return;
    _selectedNode = node;
    notifyListeners();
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
}
