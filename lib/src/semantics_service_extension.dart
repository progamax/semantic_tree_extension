import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' show CheckedState, SemanticsFlags, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Entry point to enable the structured JSON VM Service Extension for
/// the `semantic_tree_extension` Flutter DevTools Extension.
///
/// Calling [ensureInitialized] in `main()` is optional: if omitted, the
/// DevTools extension automatically falls back to Flutter's built-in
/// `ext.flutter.debugDumpSemanticsTreeInTraversalOrder` service extension.
///
/// Calling [ensureInitialized] enables:
/// - Automatic on-demand semantics activation (`ensureSemantics()`)
/// - Full structured JSON serialization of every [SemanticsNode]
abstract final class SemanticTreeExtension {
  /// The VM Service Extension method name registered by this package.
  static const String serviceExtensionName =
      'ext.semantic_tree_extension.getSemanticsTree';

  static bool _isRegistered = false;
  static SemanticsHandle? _semanticsHandle;

  /// Registers the VM Service Extension in debug and profile modes.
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
          final order = parameters['order'] ?? 'traversal';
          final tree = await captureSemanticsTree(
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

    if (roots.length == 1) {
      return serializeSemanticsNode(roots.first, sortOrder: sortOrder);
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
      'flags': const <String>[],
      'actions': const <String>[],
      'tags': const <String>[],
      'textDirection': null,
      'mergeAllDescendantsIntoThisNode': false,
      'isInvisible': false,
      'children': roots
          .map((node) => serializeSemanticsNode(node, sortOrder: sortOrder))
          .toList(),
    };
  }

  /// Releases the internal [SemanticsHandle], if any.
  @visibleForTesting
  static void disposeHandle() {
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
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
  }) {
    final SemanticsData data = node.getSemanticsData();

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
      'rect': <String, double>{
        'left': data.rect.left,
        'top': data.rect.top,
        'right': data.rect.right,
        'bottom': data.rect.bottom,
        'width': data.rect.width,
        'height': data.rect.height,
      },
      'flags': flags,
      'actions': actions,
      'tags': tags,
      'textDirection': data.textDirection?.name,
      'mergeAllDescendantsIntoThisNode': node.mergeAllDescendantsIntoThisNode,
      'isInvisible': node.isInvisible,
      'children': sortedChildren
          .map((child) => serializeSemanticsNode(child, sortOrder: sortOrder))
          .toList(),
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
    if (collection.isChecked == CheckedState.isTrue) flags.add('isChecked');
    if (collection.isChecked == CheckedState.mixed) flags.add('isMixed');
    if (collection.isSelected == Tristate.isTrue) flags.add('isSelected');
    if (collection.isToggled == Tristate.isTrue) flags.add('isToggled');
    if (collection.isExpanded == Tristate.isTrue) flags.add('isExpanded');
    if (collection.isRequired == Tristate.isTrue) flags.add('isRequired');
    if (collection.scopesRoute) flags.add('scopesRoute');
    if (collection.namesRoute) flags.add('namesRoute');
    if (collection.hasImplicitScrolling) flags.add('hasImplicitScrolling');
    return flags;
  }
}
