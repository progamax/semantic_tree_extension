/// Bounding rectangle of a [SemanticNodeModel] in local/global coordinates.
class SemanticRect {
  const SemanticRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  factory SemanticRect.fromJson(Map<String, Object?> json) {
    return SemanticRect(
      left: (json['left'] as num?)?.toDouble() ?? 0,
      top: (json['top'] as num?)?.toDouble() ?? 0,
      right: (json['right'] as num?)?.toDouble() ?? 0,
      bottom: (json['bottom'] as num?)?.toDouble() ?? 0,
    );
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  String toFormattedString() {
    return 'LTRB(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, '
        '${right.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)}) '
        '(${width.toStringAsFixed(1)} × ${height.toStringAsFixed(1)})';
  }
}

/// Immutable representation of a node in Flutter's SemanticsTree.
class SemanticNodeModel {
  const SemanticNodeModel({
    required this.id,
    this.label = '',
    this.value = '',
    this.increasedValue = '',
    this.decreasedValue = '',
    this.hint = '',
    this.tooltip = '',
    this.rect,
    this.flags = const <String>[],
    this.actions = const <String>[],
    this.tags = const <String>[],
    this.textDirection,
    this.mergeAllDescendantsIntoThisNode = false,
    this.isInvisible = false,
    this.children = const <SemanticNodeModel>[],
  });

  factory SemanticNodeModel.fromJson(Map<String, Object?> json) {
    final Object? rectRaw = json['rect'];
    final List<Object?> childrenRaw =
        (json['children'] as List<Object?>?) ?? const <Object?>[];

    return SemanticNodeModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      label: (json['label'] as String?) ?? '',
      value: (json['value'] as String?) ?? '',
      increasedValue: (json['increasedValue'] as String?) ?? '',
      decreasedValue: (json['decreasedValue'] as String?) ?? '',
      hint: (json['hint'] as String?) ?? '',
      tooltip: (json['tooltip'] as String?) ?? '',
      rect: rectRaw is Map<String, Object?>
          ? SemanticRect.fromJson(rectRaw)
          : rectRaw is Map
              ? SemanticRect.fromJson(Map<String, Object?>.from(rectRaw))
              : null,
      flags: _stringList(json['flags']),
      actions: _stringList(json['actions']),
      tags: _stringList(json['tags']),
      textDirection: json['textDirection'] as String?,
      mergeAllDescendantsIntoThisNode:
          (json['mergeAllDescendantsIntoThisNode'] as bool?) ?? false,
      isInvisible: (json['isInvisible'] as bool?) ?? false,
      children: childrenRaw
          .whereType<Map>()
          .map(
            (child) =>
                SemanticNodeModel.fromJson(Map<String, Object?>.from(child)),
          )
          .toList(),
    );
  }

  final int id;
  final String label;
  final String value;
  final String increasedValue;
  final String decreasedValue;
  final String hint;
  final String tooltip;
  final SemanticRect? rect;
  final List<String> flags;
  final List<String> actions;
  final List<String> tags;
  final String? textDirection;
  final bool mergeAllDescendantsIntoThisNode;
  final bool isInvisible;
  final List<SemanticNodeModel> children;

  bool get hasChildren => children.isNotEmpty;

  /// Human-friendly title shown in the tree row.
  String get displayTitle {
    if (label.isNotEmpty) return '"$label"';
    if (value.isNotEmpty) return 'value: "$value"';
    if (hint.isNotEmpty) return 'hint: "$hint"';
    if (tooltip.isNotEmpty) return 'tooltip: "$tooltip"';
    return 'SemanticsNode';
  }

  /// Total number of nodes in this subtree (including this node).
  int get totalNodeCount {
    int count = 1;
    for (final SemanticNodeModel child in children) {
      count += child.totalNodeCount;
    }
    return count;
  }

  /// Finds a node by its [id] in this subtree.
  SemanticNodeModel? findById(int targetId) {
    if (id == targetId) return this;
    for (final SemanticNodeModel child in children) {
      final SemanticNodeModel? match = child.findById(targetId);
      if (match != null) return match;
    }
    return null;
  }

  /// Collects all node IDs in this subtree.
  void collectAllIds(Set<int> target) {
    target.add(id);
    for (final SemanticNodeModel child in children) {
      child.collectAllIds(target);
    }
  }

  static List<String> _stringList(Object? raw) {
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const <String>[];
  }
}
