// InspectorSerializationDelegate is annotated @visibleForTesting in Flutter,
// though it is the standard debug-only API for reading `--track-widget-creation`
// source locations. All call sites are guarded by `if (kReleaseMode) return`.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Resolved source metadata linking a [SemanticsNode] back to the Flutter
/// [Widget], [RenderObject], and Dart source file/line that produced it.
///
/// When a widget comes from an external package or Design System, [widgetType]
/// and [shortFile] point to the call site in the host app while [packageSource]
/// points to the underlying implementation inside the package.
class ResolvedSemanticsSource {
  const ResolvedSemanticsSource({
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

  final String widgetType;
  final String renderObjectType;
  final String? file;
  final String? shortFile;
  final String? packageName;
  final int? line;
  final int? column;
  final bool isLocalProject;
  final ResolvedSemanticsSource? packageSource;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'widgetType': widgetType,
      'renderObjectType': renderObjectType,
      'file': file,
      'shortFile': shortFile,
      'packageName': packageName,
      'line': line,
      'column': column,
      'isLocalProject': isLocalProject,
      if (packageSource != null) 'packageSource': packageSource!.toJson(),
    };
  }
}

/// Maps live [SemanticsNode.id]s to their originating [Widget] and Dart source
/// location by traversing the active [RenderObject] tree in debug mode.
abstract final class SemanticsSourceResolver {
  static const int _maxAncestorSearchDepth = 30;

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

    _LocationCandidate? firstNonFlutter;
    _LocationCandidate? localAppCandidate;

    void evaluate(_LocationCandidate candidate) {
      if (candidate.isFlutterFramework) return;
      firstNonFlutter ??= candidate;
      if (candidate.flaggedLocalProject) {
        localAppCandidate ??= candidate;
      }
    }

    final _LocationCandidate directCandidate = _inspectElement(
      directElement,
      delegate,
    );
    evaluate(directCandidate);

    if (localAppCandidate == null) {
      int depth = 0;
      directElement.visitAncestorElements((Element ancestor) {
        depth++;
        if (depth > _maxAncestorSearchDepth) return false;

        final _LocationCandidate candidate = _inspectElement(
          ancestor,
          delegate,
        );
        evaluate(candidate);

        // Stop as soon as we reach the host app call site.
        if (localAppCandidate != null) return false;

        // If pubRootDirectories wasn't registered (e.g. standalone run/tests),
        // detect a transition from a pub-cache/external package to a different
        // package folder.
        if (firstNonFlutter != null &&
            !candidate.isFlutterFramework &&
            firstNonFlutter!.isExternalCache &&
            !candidate.isExternalCache) {
          localAppCandidate = candidate;
          return false;
        }
        return true;
      });
    }

    // Case 1: Found a local app call site AND an intermediate external/design-system
    // package implementation. Surface both!
    if (localAppCandidate != null &&
        firstNonFlutter != null &&
        firstNonFlutter!.file != null &&
        firstNonFlutter!.file != localAppCandidate!.file &&
        !firstNonFlutter!.flaggedLocalProject) {
      final ResolvedSemanticsSource pkgSource = _toSource(
        firstNonFlutter!,
        renderObjectType,
        isLocal: false,
      );
      return _toSource(
        localAppCandidate!,
        renderObjectType,
        isLocal: true,
        packageSource: pkgSource,
      );
    }

    // Case 2: Local app widget directly (or single-project run without pub roots).
    if (localAppCandidate != null) {
      return _toSource(localAppCandidate!, renderObjectType, isLocal: true);
    }

    if (firstNonFlutter != null) {
      final bool treatAsLocal = !firstNonFlutter!.isExternalCache;
      return _toSource(
        firstNonFlutter!,
        renderObjectType,
        isLocal: treatAsLocal,
      );
    }

    // Case 3: Pure Flutter framework node.
    return _toSource(directCandidate, renderObjectType, isLocal: false);
  }

  static _LocationCandidate _inspectElement(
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
    final bool isFramework = file == null || isFlutterFrameworkFile(file);
    final bool isExternalCache = file != null && _isPubCachePath(file);

    return _LocationCandidate(
      widgetType: widgetType,
      file: file,
      line: line,
      column: column,
      flaggedLocalProject: flaggedLocal,
      isFlutterFramework: isFramework,
      isExternalCache: isExternalCache,
    );
  }

  /// Returns `true` if [file] belongs to the Flutter or Dart SDK.
  @visibleForTesting
  static bool isFlutterFrameworkFile(String file) {
    final String normalized = file.replaceAll('\\', '/');
    return normalized.contains('/packages/flutter/') ||
        normalized.contains('/packages/flutter_test/') ||
        normalized.startsWith('package:flutter/') ||
        normalized.startsWith('package:flutter_test/') ||
        normalized.startsWith('dart:');
  }

  static bool _isPubCachePath(String file) {
    final String normalized = file.replaceAll('\\', '/');
    return normalized.contains('/.pub-cache/') ||
        normalized.contains('/Pub/Cache/');
  }

  static ResolvedSemanticsSource _toSource(
    _LocationCandidate candidate,
    String renderObjectType, {
    required bool isLocal,
    ResolvedSemanticsSource? packageSource,
  }) {
    final String? file = candidate.file;
    final String? pkgName = file != null ? extractPackageName(file) : null;
    return ResolvedSemanticsSource(
      widgetType: candidate.widgetType,
      renderObjectType: renderObjectType,
      file: file,
      shortFile: file != null
          ? shortenFilePath(file, includePackagePrefix: !isLocal)
          : null,
      packageName: pkgName,
      line: candidate.line,
      column: candidate.column,
      isLocalProject: isLocal,
      packageSource: packageSource,
    );
  }

  /// Extracts a clean package name from a Dart file URI/path when available
  /// (e.g. `my_design_system` from `.../my_design_system-1.2.0/lib/button.dart`
  /// or `.../packages/my_design_system/lib/button.dart`).
  @visibleForTesting
  static String? extractPackageName(String rawFile) {
    String path = rawFile.replaceAll('\\', '/');
    if (path.startsWith('package:')) {
      final int slash = path.indexOf('/');
      if (slash != -1) {
        return path.substring('package:'.length, slash);
      }
      return null;
    }
    if (path.startsWith('file://')) {
      path = path.substring('file://'.length);
    }

    final int libIdx = path.lastIndexOf('/lib/');
    if (libIdx <= 0) return null;

    final String beforeLib = path.substring(0, libIdx);
    final int lastSlash = beforeLib.lastIndexOf('/');
    if (lastSlash == -1) return null;

    String folder = beforeLib.substring(lastSlash + 1);
    if (folder.isEmpty) return null;

    // Strip pub-cache version suffix, e.g. `my_design_system-1.2.0` -> `my_design_system`.
    final RegExpMatch? versionMatch =
        RegExp(r'^([a-zA-Z0-9_]+)-\d+\.\d+').firstMatch(folder);
    if (versionMatch != null) {
      folder = versionMatch.group(1)!;
    }
    return folder;
  }

  /// Formats a concise display path for [rawFile].
  ///
  /// When [includePackagePrefix] is `true`, prefixes external package files
  /// with their package name (e.g. `my_design_system/lib/src/ds_button.dart`).
  @visibleForTesting
  static String shortenFilePath(
    String rawFile, {
    bool includePackagePrefix = false,
  }) {
    String path = rawFile.replaceAll('\\', '/');
    if (path.startsWith('file://')) {
      path = path.substring('file://'.length);
    }

    for (final String marker in const <String>['/lib/', '/test/']) {
      final int idx = path.lastIndexOf(marker);
      if (idx != -1) {
        final String relative = path.substring(idx + 1);
        if (includePackagePrefix && marker == '/lib/') {
          final String? pkg = extractPackageName(rawFile);
          if (pkg != null) {
            return '$pkg/$relative';
          }
        }
        return relative;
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
    required this.flaggedLocalProject,
    required this.isFlutterFramework,
    required this.isExternalCache,
  });

  final String widgetType;
  final String? file;
  final int? line;
  final int? column;
  final bool flaggedLocalProject;
  final bool isFlutterFramework;
  final bool isExternalCache;
}
