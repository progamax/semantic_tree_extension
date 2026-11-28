# semantic_tree_extension

A Flutter DevTools extension to inspect and visualize the **SemanticsTree** of a running Flutter application in real time.

## Features

- **Hybrid data source**:
  - **Structured JSON mode (recommended)**: Call `SemanticTreeExtension.ensureInitialized()` in `main()` to register `ext.semantic_tree_extension.getSemanticsTree`, automatically enable semantics on demand, and stream the full structured `SemanticsNode` tree.
  - **Zero-config fallback mode**: If `ensureInitialized()` is not called, the extension automatically falls back to Flutter's built-in `ext.flutter.debugDumpSemanticsTreeInTraversalOrder` service extension and parses the output.
- **Interactive Split-View UI**:
  - Left pane: collapsible SemanticsTree with node IDs, widget names, labels, and compact flag/action badges.
  - Right pane: detailed property inspector (`label`, `value`, `hint`, `tooltip`, `rect`, `flags`, `actions`, `tags`, `textDirection`).
- **Accessibility Audit & Quick Fixes**:
  - Automatic detection of common accessibility issues with actionable Flutter quick-fix snippets.
- **Screen Reader Simulator**:
  - Live VoiceOver / TalkBack announcement preview for the selected semantic node.
- **Live Highlight Overlay & Traversal Order**:
  - Highlight semantic nodes directly on the running app and visualize traversal order.

## Usage

Add `semantic_tree_extension` to your app's `pubspec.yaml`:

```yaml
dependencies:
  semantic_tree_extension: ^1.0.0
```

Optionally initialize the structured JSON service extension in `main()`:

```dart
import 'package:flutter/material.dart';
import 'package:semantic_tree_extension/semantic_tree_extension.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticTreeExtension.ensureInitialized();
  runApp(const MyApp());
}
```

Then run your app in debug/profile mode and open the **`semantic_tree_extension`** tab in Flutter DevTools.

## Development

Rebuild and copy the DevTools extension web assets into `extension/devtools/build/`:

```bash
cd devtools_extension
dart run devtools_extensions build_and_copy --source=. --dest=../extension/devtools
dart run devtools_extensions validate --package=..
```
