import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' show CheckedState, SemanticsFlags, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'semantics_highlight_overlay.dart';
import 'semantics_source_resolver.dart';

/// Entry point to enable the structured JSON VM Service Extensions for
/// the `semantic_tree_extension` Flutter DevTools Extension.
///
/// Calling [ensureInitialized] in `main()` is optional: if omitted, the
/// DevTools extension automatically falls back to Flutter's built-in
/// `ext.flutter.debugDumpSemanticsTreeInTraversalOrder` service extension.
///
/// Calling [ensureInitialized] enables:
/// - Automatic on-demand semantics activation (`ensureSemantics()`)
/// - Full structured JSON serialization of every [SemanticsNode] with logical
///   `globalRect` coordinates
/// - Live on-device node highlighting via `ext.semantic_tree_extension.highlightNode`
abstract final class SemanticTreeExtension {
  /// The VM Service Extension method name for fetching the SemanticsTree.
  static const String serviceExtensionName =
      'ext.semantic_tree_extension.getSemanticsTree';

  /// The VM Service Extension method name for highlighting a SemanticsNode
  /// directly on the running application.
  static const String highlightExtensionName =
      'ext.semantic_tree_extension.highlightNode';

  static bool _isRegistered = false;
  static SemanticsHandle? _semanticsHandle;

  /// Registers the VM Service Extensions in debug and profile modes.
  ///
  /// Safe to call multiple times; subsequent calls are no-ops.
  /// In release mode (`kReleaseMode`), this method does nothing.
  static void ensureInitialized() {
    if (kReleaseMode || _isRegistered) {
      return;
    }
    _isRegistered = true;

    developer.registerExtension(
      serviceExtensionName,
      (String method, Map<String, String> parameters) async {
        try {
          final String order = parameters['order'] ?? 'traversal';
          final Map<String, Object?>? tree = await captureSemanticsTree(
            sortOrder: order == 'inverseHitTest'
                ? DebugSemanticsDumpOrder.inverseHitTest
                : DebugSemanticsDumpOrder.traversalOrder,
          );
          return developer.ServiceExtensionResponse.result(
            jsonEncode(<String, Object?>{
              'type': 'SemanticsTree',
              'order': order,
              'root': tree,
            }),
          );
        } catch (error, stackTrace) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.extensionError,
            'Failed to capture semantics tree: $error\n$stackTrace',
          );
        }
      },
    );

    developer.registerExtension(
      highlightExtensionName,
      (String method, Map<String, String> parameters) async {
        try {
          if (parameters['clear'] == 'true' || parameters['nodeId'] == null) {
            SemanticsHighlightOverlay.clear();
            return developer.ServiceExtensionResponse.result(
              jsonEncode(<String, Object?>{'highlighted': false}),
            );
          }

          final int? nodeId = int.tryParse(parameters['nodeId'] ?? '');
          final int? traversalIndex =
              int.tryParse(parameters['traversalIndex'] ?? '');
          if (nodeId == null) {
            SemanticsHighlightOverlay.clear();
            return developer.ServiceExtensionResponse.result(
              jsonEncode(<String, Object?>{'highlighted': false}),
            );
          }

          final bool highlighted = highlightNodeById(
            nodeId,
            traversalIndex: traversalIndex,
          );
          return developer.ServiceExtensionResponse.result(
            jsonEncode(<String, Object?>{
              'highlighted': highlighted,
              'nodeId': nodeId,
            }),
          );
        } catch (error, stackTrace) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.extensionError,
            'Failed to highlight semantics node: $error\n$stackTrace',
          );
        }
      },
    );
  }

  /// Highlights the [SemanticsNode] with [nodeId] on the running app overlay.
  @visibleForTesting
  static bool highlightNodeById(int nodeId, {int? traversalIndex}) {
    final List<SemanticsNode> roots = _collectRootSemanticsNodes();
    final double dpr = _currentDevicePixelRatio();

    for (final SemanticsNode root in roots) {
      final _LocatedNode? found = _locateNode(
        root,
        targetId: nodeId,
        parentTransform: Matrix4.identity(),
      );
      if (found != null) {
        final Rect logicalRect = _toLogicalRect(found.physicalRect, dpr);
        return SemanticsHighlightOverlay.show(
          globalRect: logicalRect,
          nodeId: found.node.id,
          label: found.node.getSemanticsData().label,
          traversalIndex: traversalIndex,
        );
      }
    }

    SemanticsHighlightOverlay.clear();
    return false;
  }

  /// Clears any active highlight overlay.
  @visibleForTesting
  static void clearHighlight() {
    SemanticsHighlightOverlay.clear();
  }

  /// Ensures semantics are enabled and returns the serialized root
  /// [SemanticsNode] map, or `null` if no semantics tree is currently attached.
  @visibleForTesting
  static Future<Map<String, Object?>?> captureSemanticsTree({
    DebugSemanticsDumpOrder sortOrder = DebugSemanticsDumpOrder.traversalOrder,
  }) async {
    final bool wasEnabled = SemanticsBinding.instance.semanticsEnabled;
    _semanticsHandle ??= SemanticsBinding.instance.ensureSemantics();

    if (!wasEnabled) {
      SchedulerBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
    }

    final List<SemanticsNode> roots = _collectRootSemanticsNodes();
    if (roots.isEmpty) {
      return null;
    }

    final double dpr = _currentDevicePixelRatio();
    final Map<int, ResolvedSemanticsSource> sourceMap =
        SemanticsSourceResolver.buildSourceMap();

    if (roots.length == 1) {
      return serializeSemanticsNode(
        roots.first,
        sortOrder: sortOrder,
        devicePixelRatio: dpr,
        sourceMap: sourceMap,
      );
    }

    return <String, Object?>{
      'id': -1,
      'label': 'Views (${roots.length})',
      'value': '',
      'increasedValue': '',
      'decreasedValue': '',
      'hint': '',
      'tooltip': '',
      'rect': null,
      'globalRect': null,
      'sourceInfo': null,
      'flags': const <String>[],
      'actions': const <String>[],
      'tags': const <String>[],
      'textDirection': null,
      'mergeAllDescendantsIntoThisNode': false,
      'isMergedIntoParent': false,
      'indexInParent': null,
      'isInvisible': false,
      'children': roots
          .map(
            (node) => serializeSemanticsNode(
              node,
              sortOrder: sortOrder,
              devicePixelRatio: dpr,
              sourceMap: sourceMap,
            ),
          )
          .toList(),
    };
  }

  /// Releases the internal [SemanticsHandle] and clears any overlay.
  @visibleForTesting
  static void disposeHandle() {
    SemanticsHighlightOverlay.clear();
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
  }

  static double _currentDevicePixelRatio() {
    final Iterable<dynamic> views =
        WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return 1.0;
    final double dpr =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    return dpr > 0 ? dpr : 1.0;
  }

  static Rect _toLogicalRect(Rect physicalRect, double dpr) {
    if (dpr == 1.0) return physicalRect;
    return Rect.fromLTRB(
      physicalRect.left / dpr,
      physicalRect.top / dpr,
      physicalRect.right / dpr,
      physicalRect.bottom / dpr,
    );
  }

  static _LocatedNode? _locateNode(
    SemanticsNode node, {
    required int targetId,
    required Matrix4 parentTransform,
  }) {
    final Matrix4 effectiveTransform = parentTransform.clone();
    if (node.transform != null) {
      effectiveTransform.multiply(node.transform!);
    }

    if (node.id == targetId) {
      final Rect physicalRect = MatrixUtils.transformRect(
        effectiveTransform,
        node.rect,
      );
      return _LocatedNode(node: node, physicalRect: physicalRect);
    }

    final List<SemanticsNode> children = node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    );
    for (final SemanticsNode child in children) {
      final _LocatedNode? match = _locateNode(
        child,
        targetId: targetId,
        parentTransform: effectiveTransform,
      );
      if (match != null) return match;
    }
    return null;
  }

  static List<SemanticsNode> _collectRootSemanticsNodes() {
    final List<SemanticsNode> roots = <SemanticsNode>[];

    void collectFromOwner(PipelineOwner owner) {
      final SemanticsNode? rootNode = owner.semanticsOwner?.rootSemanticsNode;
      if (rootNode != null) {
        roots.add(rootNode);
      }
      owner.visitChildren(collectFromOwner);
    }

    collectFromOwner(RendererBinding.instance.rootPipelineOwner);
    return roots;
  }

  /// Serializes a [SemanticsNode] and its descendants into a JSON-compatible map.
  @visibleForTesting
  static Map<String, Object?> serializeSemanticsNode(
    SemanticsNode node, {
    DebugSemanticsDumpOrder sortOrder = DebugSemanticsDumpOrder.traversalOrder,
    Matrix4? parentTransform,
    double devicePixelRatio = 1.0,
    Map<int, ResolvedSemanticsSource> sourceMap =
        const <int, ResolvedSemanticsSource>{},
  }) {
    final SemanticsData data = node.getSemanticsData();

    final Matrix4 effectiveTransform =
        (parentTransform ?? Matrix4.identity()).clone();
    if (node.transform != null) {
      effectiveTransform.multiply(node.transform!);
    }
    final Rect physicalGlobalRect = MatrixUtils.transformRect(
      effectiveTransform,
      data.rect,
    );
    final Rect logicalGlobalRect = _toLogicalRect(
      physicalGlobalRect,
      devicePixelRatio,
    );

    final List<String> flags = _extractFlags(data);
    final List<String> actions = <String>[
      for (final SemanticsAction action in SemanticsAction.values)
        if (data.hasAction(action)) action.name,
    ];
    final List<String> tags = <String>[
      if (data.tags != null)
        for (final SemanticsTag tag in data.tags!) tag.name,
    ];

    final List<SemanticsNode> sortedChildren = node.debugListChildrenInOrder(
      sortOrder,
    );

    return <String, Object?>{
      'id': node.id,
      'label': data.label,
      'value': data.value,
      'increasedValue': data.increasedValue,
      'decreasedValue': data.decreasedValue,
      'hint': data.hint,
      'tooltip': data.tooltip,
      'rect': _rectToJson(data.rect),
      'globalRect': _rectToJson(logicalGlobalRect),
      'sourceInfo': sourceMap[node.id]?.toJson(),
      'flags': flags,
      'actions': actions,
      'tags': tags,
      'textDirection': data.textDirection?.name,
      'mergeAllDescendantsIntoThisNode': node.mergeAllDescendantsIntoThisNode,
      'isMergedIntoParent': node.isMergedIntoParent,
      'indexInParent': node.indexInParent,
      'isInvisible': node.isInvisible,
      'children': sortedChildren
          .map(
            (child) => serializeSemanticsNode(
              child,
              sortOrder: sortOrder,
              parentTransform: effectiveTransform,
              devicePixelRatio: devicePixelRatio,
              sourceMap: sourceMap,
            ),
          )
          .toList(),
    };
  }

  static Map<String, double> _rectToJson(Rect rect) {
    return <String, double>{
      'left': rect.left,
      'top': rect.top,
      'right': rect.right,
      'bottom': rect.bottom,
      'width': rect.width,
      'height': rect.height,
    };
  }

  static List<String> _extractFlags(SemanticsData data) {
    final List<String> flags = <String>[];
    final SemanticsFlags collection = data.flagsCollection;
    if (collection.isButton) flags.add('isButton');
    if (collection.isLink) flags.add('isLink');
    if (collection.isTextField) flags.add('isTextField');
    if (collection.isReadOnly) flags.add('isReadOnly');
    if (collection.isFocused != Tristate.none) flags.add('isFocusable');
    if (collection.isFocused == Tristate.isTrue) flags.add('isFocused');
    if (collection.isHeader) flags.add('isHeader');
    if (collection.isHidden) flags.add('isHidden');
    if (collection.isImage) flags.add('isImage');
    if (collection.isLiveRegion) flags.add('isLiveRegion');
    if (collection.isSlider) flags.add('isSlider');
    if (collection.isKeyboardKey) flags.add('isKeyboardKey');
    if (collection.isObscured) flags.add('isObscured');
    if (collection.isMultiline) flags.add('isMultiline');
    if (collection.isInMutuallyExclusiveGroup) {
      flags.add('isInMutuallyExclusiveGroup');
    }
    if (collection.isEnabled == Tristate.isTrue) flags.add('isEnabled');
    if (collection.isEnabled == Tristate.isFalse) flags.add('isDisabled');
    if (collection.isChecked != CheckedState.none) flags.add('hasCheckedState');
    if (collection.isChecked == CheckedState.isTrue) flags.add('isChecked');
    if (collection.isChecked == CheckedState.mixed) flags.add('isMixed');
    if (collection.isSelected == Tristate.isTrue) flags.add('isSelected');
    if (collection.isToggled != Tristate.none) flags.add('hasToggledState');
    if (collection.isToggled == Tristate.isTrue) flags.add('isToggled');
    if (collection.isExpanded == Tristate.isTrue) flags.add('isExpanded');
    if (collection.isRequired == Tristate.isTrue) flags.add('isRequired');
    if (collection.scopesRoute) flags.add('scopesRoute');
    if (collection.namesRoute) flags.add('namesRoute');
    if (collection.hasImplicitScrolling) flags.add('hasImplicitScrolling');
    return flags;
  }
}

class _LocatedNode {
  const _LocatedNode({
    required this.node,
    required this.physicalRect,
  });

  final SemanticsNode node;
  final Rect physicalRect;
}
