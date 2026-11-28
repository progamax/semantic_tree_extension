import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

import 'src/controllers/semantic_tree_controller.dart';
import 'src/services/vm_semantics_tree_service.dart';
import 'src/widgets/semantic_tree_screen.dart';

void main() {
  runApp(const SemanticTreeDevToolsExtensionApp());
}

class SemanticTreeDevToolsExtensionApp extends StatefulWidget {
  const SemanticTreeDevToolsExtensionApp({super.key});

  @override
  State<SemanticTreeDevToolsExtensionApp> createState() =>
      _SemanticTreeDevToolsExtensionAppState();
}

class _SemanticTreeDevToolsExtensionAppState
    extends State<SemanticTreeDevToolsExtensionApp> {
  late final SemanticTreeController _controller = SemanticTreeController(
    service: const VmSemanticsTreeService(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DevToolsExtension(
      child: SemanticTreeScreen(controller: _controller),
    );
  }
}
