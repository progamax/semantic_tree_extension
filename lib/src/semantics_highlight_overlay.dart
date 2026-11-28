import 'package:flutter/material.dart';

/// Draws a non-interactive highlight bounding box over the running Flutter app
/// for the currently selected [SemanticsNode] in DevTools.
///
/// Automatically locates the active [OverlayState] from
/// [WidgetsBinding.instance.rootElement] so the host app does not need any
/// wrapper widget.
abstract final class SemanticsHighlightOverlay {
  static OverlayEntry? _entry;

  /// Whether a highlight overlay is currently displayed.
  static bool get isShowing => _entry != null;

  /// Displays (or updates) a highlight box at [globalRect] (in logical pixels).
  static bool show({
    required Rect globalRect,
    required int nodeId,
    String? label,
    int? traversalIndex,
  }) {
    clear();

    final OverlayState? overlayState = _findOverlayState();
    if (overlayState == null) {
      return false;
    }

    final OverlayEntry entry = OverlayEntry(
      builder: (BuildContext context) {
        return _HighlightOverlayWidget(
          rect: globalRect,
          nodeId: nodeId,
          label: label,
          traversalIndex: traversalIndex,
        );
      },
    );

    overlayState.insert(entry);
    _entry = entry;
    return true;
  }

  /// Removes any active highlight overlay.
  static void clear() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }

  static OverlayState? _findOverlayState() {
    final Element? root = WidgetsBinding.instance.rootElement;
    if (root == null) return null;

    OverlayState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is OverlayState) {
        found = element.state as OverlayState;
        return;
      }
      element.visitChildElements(visit);
    }

    visit(root);
    return found;
  }
}

class _HighlightOverlayWidget extends StatelessWidget {
  const _HighlightOverlayWidget({
    required this.rect,
    required this.nodeId,
    this.label,
    this.traversalIndex,
  });

  final Rect rect;
  final int nodeId;
  final String? label;
  final int? traversalIndex;

  @override
  Widget build(BuildContext context) {
    final String badgeText = <String>[
      if (traversalIndex != null) '#$traversalIndex',
      'Node #$nodeId',
      if (label != null && label!.isNotEmpty) '"$label"',
    ].join(' · ');

    final double badgeTop = rect.top >= 28 ? rect.top - 24 : rect.bottom + 4;

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: rect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x334F46E5),
                border: Border.all(
                  color: const Color(0xFF4F46E5),
                  width: 2.5,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            left: rect.left.clamp(4.0, double.infinity),
            top: badgeTop.clamp(4.0, double.infinity),
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xEE312E81),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
