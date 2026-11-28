import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:vm_service/vm_service.dart';

import '../models/semantic_node.dart';
import 'semantics_dump_parser.dart';
import 'semantics_tree_service.dart';

/// Hybrid VM Service implementation:
/// 1. Tries `ext.semantic_tree_extension.getSemanticsTree` (structured JSON).
/// 2. Automatically falls back to Flutter's built-in semantics dump extensions.
class VmSemanticsTreeService implements SemanticsTreeService {
  const VmSemanticsTreeService();

  static const String _customExtension =
      'ext.semantic_tree_extension.getSemanticsTree';
  static const String _highlightExtension =
      'ext.semantic_tree_extension.highlightNode';
  static const String _nativeTraversalDumpExtension =
      'ext.flutter.debugDumpSemanticsTreeInTraversalOrder';
  static const String _nativeHitTestDumpExtension =
      'ext.flutter.debugDumpSemanticsTreeInInverseHitTestOrder';

  @override
  Future<SemanticsFetchResult> fetchSemanticsTree({
    SemanticsTraversalOrder order = SemanticsTraversalOrder.traversal,
  }) async {
    final VmService? service = serviceManager.service;
    final String? isolateId =
        serviceManager.isolateManager.selectedIsolate.value?.id;

    if (service == null || isolateId == null) {
      return const SemanticsFetchResult(notConnected: true);
    }

    final String orderArg =
        order == SemanticsTraversalOrder.inverseHitTest
            ? 'inverseHitTest'
            : 'traversal';

    // 1. Try the dedicated structured JSON service extension first.
    try {
      final Response response = await service.callServiceExtension(
        _customExtension,
        isolateId: isolateId,
        args: <String, Object?>{'order': orderArg},
      );
      final Object? rootRaw = response.json?['root'];
      if (rootRaw is Map) {
        return SemanticsFetchResult(
          root: SemanticNodeModel.fromJson(Map<String, Object?>.from(rootRaw)),
          source: SemanticsDataSource.extensionJson,
        );
      }
      return const SemanticsFetchResult(
        source: SemanticsDataSource.extensionJson,
      );
    } on RPCError {
      // Custom extension is not registered in the target app; fall back below.
    }

    // 2. Fallback to Flutter's built-in textual semantics dump.
    final String nativeMethod =
        order == SemanticsTraversalOrder.inverseHitTest
            ? _nativeHitTestDumpExtension
            : _nativeTraversalDumpExtension;

    final Response nativeResponse = await service.callServiceExtension(
      nativeMethod,
      isolateId: isolateId,
    );
    final String dump = (nativeResponse.json?['data'] as String?) ?? '';
    final SemanticsDumpParseResult parsed = SemanticsDumpParser.parse(dump);

    return SemanticsFetchResult(
      root: parsed.root,
      source: SemanticsDataSource.nativeDumpFallback,
      semanticsDisabled: parsed.semanticsDisabled,
    );
  }

  @override
  Future<void> highlightNode({int? nodeId, int? traversalIndex}) async {
    final VmService? service = serviceManager.service;
    final String? isolateId =
        serviceManager.isolateManager.selectedIsolate.value?.id;
    if (service == null || isolateId == null) return;

    try {
      await service.callServiceExtension(
        _highlightExtension,
        isolateId: isolateId,
        args: nodeId == null
            ? const <String, Object?>{'clear': 'true'}
            : <String, Object?>{
                'nodeId': '$nodeId',
                if (traversalIndex != null) 'traversalIndex': '$traversalIndex',
              },
      );
    } on RPCError {
      // Ignore gracefully when running in fallback mode without the helper.
    }
  }
}
