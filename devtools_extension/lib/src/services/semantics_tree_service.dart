import '../models/semantic_node.dart';

/// Indicates how the SemanticsTree data was retrieved from the connected app.
enum SemanticsDataSource {
  /// Retrieved as structured JSON from `ext.semantic_tree_extension.getSemanticsTree`.
  extensionJson,

  /// Retrieved by parsing Flutter's built-in `ext.flutter.debugDumpSemanticsTreeIn*`.
  nativeDumpFallback,
}

/// Traversal order used to query the SemanticsTree from Flutter.
enum SemanticsTraversalOrder {
  traversal,
  inverseHitTest,
}

/// Result of a semantics tree fetch attempt.
class SemanticsFetchResult {
  const SemanticsFetchResult({
    this.root,
    this.source,
    this.semanticsDisabled = false,
    this.notConnected = false,
  });

  final SemanticNodeModel? root;
  final SemanticsDataSource? source;
  final bool semanticsDisabled;
  final bool notConnected;
}

/// Abstract service interface to allow testing without a live VM Service.
abstract class SemanticsTreeService {
  Future<SemanticsFetchResult> fetchSemanticsTree({
    SemanticsTraversalOrder order = SemanticsTraversalOrder.traversal,
  });

  /// Highlights the given [nodeId] on the running target app, or clears the
  /// highlight when [nodeId] is `null`.
  Future<void> highlightNode({int? nodeId, int? traversalIndex});
}
