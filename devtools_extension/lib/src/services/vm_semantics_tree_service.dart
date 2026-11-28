import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:vm_service/vm_service.dart';

import '../models/semantic_node.dart';
import 'semantics_dump_parser.dart';
import 'semantics_tree_service.dart';

/// Hybrid VM Service implementation:
/// 1. Tries `ext.semantic_tree_extension.getSemanticsTree` (structured JSON).
/// 2. Automatically falls back to `ext.flutter.debugDumpSemanticsTreeInTraversalOrder`.
class VmSemanticsTreeService implements SemanticsTreeService {
  const VmSemanticsTreeService();

  static const String _customExtension =
      'ext.semantic_tree_extension.getSemanticsTree';
  static const String _nativeDumpExtension =
      'ext.flutter.debugDumpSemanticsTreeInTraversalOrder';

  @override
  Future<SemanticsFetchResult> fetchSemanticsTree() async {
    final VmService? service = serviceManager.service;
    final String? isolateId =
        serviceManager.isolateManager.selectedIsolate.value?.id;

    if (service == null || isolateId == null) {
      return const SemanticsFetchResult(notConnected: true);
    }

    // 1. Try the dedicated structured JSON service extension first.
    try {
      final Response response = await service.callServiceExtension(
        _customExtension,
        isolateId: isolateId,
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
    final Response nativeResponse = await service.callServiceExtension(
      _nativeDumpExtension,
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
}
