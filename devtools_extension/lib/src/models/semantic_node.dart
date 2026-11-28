/// Bounding rectangle of a [SemanticNodeModel] in local or global coordinates.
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

/// Source widget and file location metadata linked to a [SemanticNodeModel].
class SemanticSourceInfo {
  const SemanticSourceInfo({
    required this.widgetType,
    required this.renderObjectType,
    this.file,
    this.shortFile,
    this.packageName,
    this.line,
    this.column,
    this.isLocalProject = false,
    this.packageSource,
  });

  factory SemanticSourceInfo.fromJson(Map<String, Object?> json) {
    final Object? pkgRaw = json['packageSource'];
    return SemanticSourceInfo(
      widgetType: (json['widgetType'] as String?) ?? 'Unknown',
      renderObjectType: (json['renderObjectType'] as String?) ?? 'RenderObject',
      file: json['file'] as String?,
      shortFile: json['shortFile'] as String?,
      packageName: json['packageName'] as String?,
      line: (json['line'] as num?)?.toInt(),
      column: (json['column'] as num?)?.toInt(),
      isLocalProject: (json['isLocalProject'] as bool?) ?? false,
      packageSource: pkgRaw is Map<String, Object?>
          ? SemanticSourceInfo.fromJson(pkgRaw)
          : pkgRaw is Map
              ? SemanticSourceInfo.fromJson(Map<String, Object?>.from(pkgRaw))
              : null,
    );
  }

  final String widgetType;
  final String renderObjectType;
  final String? file;
  final String? shortFile;
  final String? packageName;
  final int? line;
  final int? column;
  final bool isLocalProject;

  /// When this node is created by a widget from an external package or Design
  /// System, [packageSource] points to the underlying implementation inside
  /// that package while this instance points to the host app call site.
  final SemanticSourceInfo? packageSource;

  /// Compact display string such as `lib/main.dart:84`.
  String? get shortLocation {
    final String? path = shortFile ?? file;
    if (path == null || path.isEmpty) return null;
    if (line != null) return '$path:$line';
    return path;
  }

  /// Detailed location string such as `lib/main.dart:84:19`.
  String? get detailedLocation {
    final String? path = shortFile ?? file;
    if (path == null || path.isEmpty) return null;
    if (line != null && column != null) return '$path:$line:$column';
    if (line != null) return '$path:$line';
    return path;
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
    this.globalRect,
    this.sourceInfo,
    this.flags = const <String>[],
    this.actions = const <String>[],
    this.tags = const <String>[],
    this.textDirection,
    this.mergeAllDescendantsIntoThisNode = false,
    this.isMergedIntoParent = false,
    this.indexInParent,
    this.isInvisible = false,
    this.children = const <SemanticNodeModel>[],
  });

  factory SemanticNodeModel.fromJson(Map<String, Object?> json) {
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
      rect: _parseRect(json['rect']),
      globalRect: _parseRect(json['globalRect']),
      sourceInfo: _parseSourceInfo(json['sourceInfo']),
      flags: _stringList(json['flags']),
      actions: _stringList(json['actions']),
      tags: _stringList(json['tags']),
      textDirection: json['textDirection'] as String?,
      mergeAllDescendantsIntoThisNode:
          (json['mergeAllDescendantsIntoThisNode'] as bool?) ?? false,
      isMergedIntoParent: (json['isMergedIntoParent'] as bool?) ?? false,
      indexInParent: (json['indexInParent'] as num?)?.toInt(),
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
  final SemanticRect? globalRect;
  final SemanticSourceInfo? sourceInfo;
  final List<String> flags;
  final List<String> actions;
  final List<String> tags;
  final String? textDirection;
  final bool mergeAllDescendantsIntoThisNode;
  final bool isMergedIntoParent;
  final int? indexInParent;
  final bool isInvisible;
  final List<SemanticNodeModel> children;

  static const Set<String> _meaningfulContainerFlags = <String>{
    'scopesRoute',
    'namesRoute',
    'hasImplicitScrolling',
    'isLiveRegion',
  };

  bool get hasChildren => children.isNotEmpty;

  /// Prefers logical [globalRect] when available, falling back to local [rect].
  SemanticRect? get effectiveRect => globalRect ?? rect;

  bool get hasSpokenText =>
      label.trim().isNotEmpty ||
      value.trim().isNotEmpty ||
      hint.trim().isNotEmpty ||
      tooltip.trim().isNotEmpty;

  /// Whether this node exposes an interactive role or user action.
  bool get isInteractive {
    const Set<String> interactiveFlags = <String>{
      'isButton',
      'isLink',
      'isTextField',
      'isSlider',
      'hasCheckedState',
      'isChecked',
      'isMixed',
      'hasToggledState',
      'isToggled',
    };
    const Set<String> interactiveActions = <String>{
      'tap',
      'longPress',
      'increase',
      'decrease',
      'setText',
    };
    return flags.any(interactiveFlags.contains) ||
        actions.any(interactiveActions.contains);
  }

  /// Whether a screen reader would stop on this node during traversal.
  ///
  /// Note: `isHidden` is intentionally NOT excluded here because Flutter marks
  /// off-screen items in a scrollable's `cacheExtent` as `isHidden` even though
  /// assistive technologies can scroll to and focus them.
  bool get isSpokenOrFocusable {
    if (isMergedIntoParent || isInvisible) {
      return false;
    }
    return hasSpokenText ||
        isInteractive ||
        flags.contains('isImage') ||
        flags.contains('isHeader');
  }

  /// Whether this node is a pure pass-through structural wrapper (such as
  /// `ListView`'s `IndexedSemantics`, which carries internal tags like
  /// `RenderViewport.twoPane`) with no spoken content, interactive controls,
  /// actions, or meaningful container semantics.
  bool get isStructuralWrapper {
    if (isMergedIntoParent || isInvisible) return false;
    if (isSpokenOrFocusable) return false;
    if (actions.isNotEmpty) return false;
    if (flags.any(_meaningfulContainerFlags.contains)) return false;
    return true;
  }

  /// All descendants absorbed into this node when
  /// [mergeAllDescendantsIntoThisNode] is `true`.
  List<SemanticNodeModel> get mergedDescendants {
    if (!mergeAllDescendantsIntoThisNode || children.isEmpty) {
      return const <SemanticNodeModel>[];
    }
    final List<SemanticNodeModel> result = <SemanticNodeModel>[];
    void collect(SemanticNodeModel node) {
      for (final SemanticNodeModel child in node.children) {
        result.add(child);
        collect(child);
      }
    }

    collect(this);
    return result;
  }

  /// Children visible in Effective (Screen Reader) mode:
  /// - Returns empty if [mergeAllDescendantsIntoThisNode] is `true`.
  /// - Flattens pure pass-through [isStructuralWrapper] nodes, lifting their
  ///   effective children up.
  List<SemanticNodeModel> get effectiveChildren {
    if (mergeAllDescendantsIntoThisNode) {
      return const <SemanticNodeModel>[];
    }
    final List<SemanticNodeModel> result = <SemanticNodeModel>[];
    for (final SemanticNodeModel child in children) {
      if (child.isMergedIntoParent) continue;
      if (child.isStructuralWrapper) {
        result.addAll(child.effectiveChildren);
      } else {
        result.add(child);
      }
    }
    return result;
  }

  /// Total number of nodes visible in Effective (Screen Reader) mode
  /// (always counting this node as the root).
  int get effectiveNodeCount {
    int count = 1;
    for (final SemanticNodeModel child in effectiveChildren) {
      count += child.effectiveNodeCount;
    }
    return count;
  }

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

  static SemanticRect? _parseRect(Object? raw) {
    if (raw is Map<String, Object?>) {
      return SemanticRect.fromJson(raw);
    }
    if (raw is Map) {
      return SemanticRect.fromJson(Map<String, Object?>.from(raw));
    }
    return null;
  }

  static SemanticSourceInfo? _parseSourceInfo(Object? raw) {
    if (raw is Map<String, Object?>) {
      return SemanticSourceInfo.fromJson(raw);
    }
    if (raw is Map) {
      return SemanticSourceInfo.fromJson(Map<String, Object?>.from(raw));
    }
    return null;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const <String>[];
  }
}
