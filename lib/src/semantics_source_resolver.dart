// InspectorSerializationDelegate is annotated @visibleForTesting in Flutter,
// though it is the standard debug-only API for reading `--track-widget-creation`
// source locations. All call sites are guarded by `if (kReleaseMode) return`.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Resolved source metadata linking a [SemanticsNode] back to the Flutter
/// [Widget], [RenderObject], and Dart source file/line that produced it.
class ResolvedSemanticsSource {
  const ResolvedSemanticsSource({
    required this.widgetType,
    required this.renderObjectType,
    this.file,
    this.shortFile,
    this.line,
    this.column,
    this.isLocalProject = false,
  });

  final String widgetType;
  final String renderObjectType;
  final String? file;
  final String? shortFile;
  final int? line;
  final int? column;
  final bool isLocalProject;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'widgetType': widgetType,
      'renderObjectType': renderObjectType,
      'file': file,
      'shortFile': shortFile,
      'line': line,
      'column': column,
      'isLocalProject': isLocalProject,
    };
  }
}

/// Maps live [SemanticsNode.id]s to their originating [Widget] and Dart source
/// location by traversing the active [RenderObject] tree in debug mode.
abstract final class SemanticsSourceResolver {
  static const int _maxAncestorSearchDepth = 25;

  /// Builds a map of `semanticsNodeId -> ResolvedSemanticsSource` for the
  /// current render tree. Returns an empty map in release mode.
  static Map<int, ResolvedSemanticsSource> buildSourceMap() {
    if (kReleaseMode) {
      return const <int, ResolvedSemanticsSource>{};
    }

    final Map<int, RenderObject> semanticsToRenderObject =
        <int, RenderObject>{};

    void visitRenderObject(RenderObject renderObject) {
      final SemanticsNode? semantics = renderObject.debugSemantics;
      if (semantics != null) {
        final RenderObject? existing = semanticsToRenderObject[semantics.id];
        // Prefer the outermost RenderObject that has a DebugCreator with an Element.
        if (existing == null ||
            (_elementFrom(existing) == null &&
                _elementFrom(renderObject) != null)) {
          semanticsToRenderObject[semantics.id] = renderObject;
        }
      }
      renderObject.visitChildren(visitRenderObject);
    }

    for (final RenderView renderView in RendererBinding.instance.renderViews) {
      visitRenderObject(renderView);
    }

    final InspectorSerializationDelegate delegate =
        InspectorSerializationDelegate(
      service: WidgetInspectorService.instance,
      subtreeDepth: 0,
      includeProperties: false,
    );

    final Map<int, ResolvedSemanticsSource> result =
        <int, ResolvedSemanticsSource>{};

    for (final MapEntry<int, RenderObject> entry
        in semanticsToRenderObject.entries) {
      final ResolvedSemanticsSource? resolved = _resolveRenderObject(
        entry.value,
        delegate,
      );
      if (resolved != null) {
        result[entry.key] = resolved;
      }
    }

    return result;
  }

  static Element? _elementFrom(RenderObject renderObject) {
    final Object? creator = renderObject.debugCreator;
    if (creator is DebugCreator) {
      return creator.element;
    }
    return null;
  }

  static ResolvedSemanticsSource? _resolveRenderObject(
    RenderObject renderObject,
    InspectorSerializationDelegate delegate,
  ) {
    final String renderObjectType = renderObject.runtimeType.toString();
    final Element? directElement = _elementFrom(renderObject);
    if (directElement == null) {
      return ResolvedSemanticsSource(
        widgetType: renderObjectType,
        renderObjectType: renderObjectType,
      );
    }

    // Walk up from the direct Element to find the closest widget authored
    // outside the Flutter framework (so ElevatedButton / IconButton / custom
    // widgets are surfaced instead of internal RenderSemanticsAnnotations).
    _LocationCandidate? directCandidate = _inspectElement(
      directElement,
      delegate,
    );
    if (directCandidate != null && directCandidate.isLocalProject) {
      return _toSource(directCandidate, renderObjectType);
    }

    _LocationCandidate? localCandidate;
    int depth = 0;
    directElement.visitAncestorElements((Element ancestor) {
      depth++;
      if (depth > _maxAncestorSearchDepth) return false;

      final _LocationCandidate? candidate = _inspectElement(ancestor, delegate);
      if (candidate != null && candidate.isLocalProject) {
        localCandidate = candidate;
        return false;
      }
      return true;
    });

    final _LocationCandidate chosen =
        localCandidate ??
        directCandidate ??
        _LocationCandidate(
          widgetType: directElement.widget.runtimeType.toString(),
          isLocalProject: false,
        );

    return _toSource(chosen, renderObjectType);
  }

  static _LocationCandidate? _inspectElement(
    Element element,
    InspectorSerializationDelegate delegate,
  ) {
    final String widgetType = element.widget.runtimeType.toString();
    final Map<String, Object?> props = delegate.additionalNodeProperties(
      element.toDiagnosticsNode(),
      fullDetails: true,
    );

    final Object? locRaw = props['creationLocation'];
    String? file;
    int? line;
    int? column;
    if (locRaw is Map) {
      file = locRaw['file'] as String?;
      line = (locRaw['line'] as num?)?.toInt();
      column = (locRaw['column'] as num?)?.toInt();
    }

    final bool flaggedLocal = (props['createdByLocalProject'] as bool?) ?? false;
    final bool isLocal = flaggedLocal || (file != null && _isUserSourceFile(file));

    return _LocationCandidate(
      widgetType: widgetType,
      file: file,
      line: line,
      column: column,
      isLocalProject: isLocal,
    );
  }

  static bool _isUserSourceFile(String file) {
    final String normalized = file.replaceAll('\\', '/');
    if (normalized.contains('/packages/flutter/') ||
        normalized.contains('/packages/flutter_test/') ||
        normalized.startsWith('package:flutter/') ||
        normalized.startsWith('package:flutter_test/') ||
        normalized.startsWith('dart:')) {
      return false;
    }
    return true;
  }

  static ResolvedSemanticsSource _toSource(
    _LocationCandidate candidate,
    String renderObjectType,
  ) {
    final String? file = candidate.file;
    return ResolvedSemanticsSource(
      widgetType: candidate.widgetType,
      renderObjectType: renderObjectType,
      file: file,
      shortFile: file != null ? _shortenFilePath(file) : null,
      line: candidate.line,
      column: candidate.column,
      isLocalProject: candidate.isLocalProject,
    );
  }

  static String _shortenFilePath(String rawFile) {
    String path = rawFile.replaceAll('\\', '/');
    if (path.startsWith('file://')) {
      path = path.substring('file://'.length);
    }

    for (final String marker in const <String>['/lib/', '/test/']) {
      final int idx = path.lastIndexOf(marker);
      if (idx != -1) {
        return path.substring(idx + 1);
      }
    }

    final List<String> segments =
        path.split('/').where((String s) => s.isNotEmpty).toList();
    if (segments.length <= 2) {
      return segments.join('/');
    }
    return segments.sublist(segments.length - 2).join('/');
  }
}

class _LocationCandidate {
  const _LocationCandidate({
    required this.widgetType,
    this.file,
    this.line,
    this.column,
    required this.isLocalProject,
  });

  final String widgetType;
  final String? file;
  final int? line;
  final int? column;
  final bool isLocalProject;
}
