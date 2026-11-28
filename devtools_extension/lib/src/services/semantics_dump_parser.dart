import '../models/semantic_node.dart';

/// Result of parsing a textual semantics dump from Flutter's built-in
/// `ext.flutter.debugDumpSemanticsTreeInTraversalOrder` extension.
class SemanticsDumpParseResult {
  const SemanticsDumpParseResult({
    this.root,
    this.semanticsDisabled = false,
  });

  final SemanticNodeModel? root;
  final bool semanticsDisabled;
}

/// Parses Flutter's ASCII diagnostics dump of the SemanticsTree into a
/// structured [SemanticNodeModel] hierarchy.
class SemanticsDumpParser {
  static final RegExp _nodeHeaderRegex = RegExp(
    r'SemanticsNode#(\d+)\((.*)\)$',
  );
  static final RegExp _rectRegex = RegExp(
    r'Rect\.fromLTRB\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)',
  );
  static final RegExp _quotedValueRegex = RegExp(r'^"((?:[^"\\]|\\.)*)"$');

  static SemanticsDumpParseResult parse(String rawDump) {
    final String trimmed = rawDump.trim();
    if (trimmed.isEmpty) {
      return const SemanticsDumpParseResult();
    }
    if (trimmed.toLowerCase().contains('semantics not enabled')) {
      return const SemanticsDumpParseResult(semanticsDisabled: true);
    }

    final List<String> lines = trimmed.split('\n');
    final List<_MutableNode> stack = <_MutableNode>[];
    _MutableNode? root;

    for (final String rawLine in lines) {
      if (rawLine.trim().isEmpty) continue;

      final int nodeIdx = rawLine.indexOf('SemanticsNode#');
      if (nodeIdx != -1) {
        final int depth = nodeIdx;
        final String headerPart = rawLine.substring(nodeIdx).trim();
        final RegExpMatch? match = _nodeHeaderRegex.firstMatch(headerPart);
        if (match == null) continue;

        final int id = int.parse(match.group(1)!);
        final String summary = match.group(2) ?? '';
        final _MutableNode node = _MutableNode(id: id, depth: depth);
        _parseSummaryInline(node, summary);

        while (stack.isNotEmpty && stack.last.depth >= depth) {
          stack.removeLast();
        }
        if (stack.isEmpty) {
          root = node;
        } else {
          stack.last.children.add(node);
        }
        stack.add(node);
      } else if (stack.isNotEmpty) {
        final String content = _stripTreePrefix(rawLine).trim();
        if (content.isNotEmpty) {
          _parsePropertyLine(stack.last, content);
        }
      }
    }

    return SemanticsDumpParseResult(root: root?.build());
  }

  static String _stripTreePrefix(String line) {
    int i = 0;
    while (i < line.length) {
      final String ch = line[i];
      if (ch == ' ' ||
          ch == '│' ||
          ch == '├' ||
          ch == '└' ||
          ch == '─' ||
          ch == '┆' ||
          ch == '╎' ||
          ch == '|') {
        i++;
      } else {
        break;
      }
    }
    return line.substring(i);
  }

  static void _parseSummaryInline(_MutableNode node, String summary) {
    final RegExpMatch? rectMatch = _rectRegex.firstMatch(summary);
    if (rectMatch != null) {
      node.rect = SemanticRect(
        left: double.parse(rectMatch.group(1)!),
        top: double.parse(rectMatch.group(2)!),
        right: double.parse(rectMatch.group(3)!),
        bottom: double.parse(rectMatch.group(4)!),
      );
    }
    if (summary.contains('merge boundary')) {
      node.mergeAllDescendantsIntoThisNode = true;
    }
    if (summary.contains('merged up')) {
      node.isMergedIntoParent = true;
    }
    if (summary.contains('invisible')) {
      node.isInvisible = true;
    }
  }

  static void _parsePropertyLine(_MutableNode node, String line) {
    if (line.startsWith('flags:')) {
      node.flags.addAll(_splitCommaList(line.substring('flags:'.length)));
    } else if (line.startsWith('actions:')) {
      node.actions.addAll(_splitCommaList(line.substring('actions:'.length)));
    } else if (line.startsWith('tags:')) {
      node.tags.addAll(_splitCommaList(line.substring('tags:'.length)));
    } else if (line.startsWith('label:')) {
      node.label = _unquote(line.substring('label:'.length));
    } else if (line.startsWith('value:')) {
      node.value = _unquote(line.substring('value:'.length));
    } else if (line.startsWith('increasedValue:')) {
      node.increasedValue = _unquote(line.substring('increasedValue:'.length));
    } else if (line.startsWith('decreasedValue:')) {
      node.decreasedValue = _unquote(line.substring('decreasedValue:'.length));
    } else if (line.startsWith('hint:')) {
      node.hint = _unquote(line.substring('hint:'.length));
    } else if (line.startsWith('tooltip:')) {
      node.tooltip = _unquote(line.substring('tooltip:'.length));
    } else if (line.startsWith('textDirection:')) {
      node.textDirection = line.substring('textDirection:'.length).trim();
    } else if (line.startsWith('mergeAllDescendantsIntoThisNode:')) {
      node.mergeAllDescendantsIntoThisNode =
          line.substring('mergeAllDescendantsIntoThisNode:'.length).trim() ==
              'true';
    } else if (line.startsWith('indexInParent:')) {
      node.indexInParent =
          int.tryParse(line.substring('indexInParent:'.length).trim());
    }
  }

  static List<String> _splitCommaList(String raw) {
    final String cleaned = raw.trim().replaceAll(RegExp(r'^\[|\]$'), '');
    if (cleaned.isEmpty) return const <String>[];
    return cleaned
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static String _unquote(String raw) {
    final String trimmed = raw.trim();
    final RegExpMatch? match = _quotedValueRegex.firstMatch(trimmed);
    if (match != null) {
      return match.group(1)!.replaceAll(r'\"', '"').replaceAll(r'\n', '\n');
    }
    return trimmed;
  }
}

class _MutableNode {
  _MutableNode({required this.id, required this.depth});

  final int id;
  final int depth;
  String label = '';
  String value = '';
  String increasedValue = '';
  String decreasedValue = '';
  String hint = '';
  String tooltip = '';
  SemanticRect? rect;
  final List<String> flags = <String>[];
  final List<String> actions = <String>[];
  final List<String> tags = <String>[];
  String? textDirection;
  bool mergeAllDescendantsIntoThisNode = false;
  bool isMergedIntoParent = false;
  int? indexInParent;
  bool isInvisible = false;
  final List<_MutableNode> children = <_MutableNode>[];

  SemanticNodeModel build({bool ancestorMergesDescendants = false}) {
    final bool effectiveMergedIntoParent =
        isMergedIntoParent || ancestorMergesDescendants;
    final bool childrenMerged =
        ancestorMergesDescendants || mergeAllDescendantsIntoThisNode;

    final List<SemanticNodeModel> builtChildren = children
        .map((child) => child.build(ancestorMergesDescendants: childrenMerged))
        .toList();

    String mergedLabel = label;
    String mergedValue = value;
    String mergedIncreasedValue = increasedValue;
    String mergedDecreasedValue = decreasedValue;
    String mergedHint = hint;
    String mergedTooltip = tooltip;
    String? mergedTextDirection = textDirection;
    final Set<String> mergedFlags = Set<String>.of(flags);
    final Set<String> mergedActions = Set<String>.of(actions);
    final Set<String> mergedTags = Set<String>.of(tags);

    if (mergeAllDescendantsIntoThisNode && builtChildren.isNotEmpty) {
      void absorb(SemanticNodeModel descendant) {
        if (descendant.label.isNotEmpty) {
          mergedLabel = mergedLabel.isEmpty
              ? descendant.label
              : '$mergedLabel\n${descendant.label}';
        }
        if (descendant.hint.isNotEmpty) {
          mergedHint = mergedHint.isEmpty
              ? descendant.hint
              : '$mergedHint\n${descendant.hint}';
        }
        if (mergedValue.isEmpty && descendant.value.isNotEmpty) {
          mergedValue = descendant.value;
        }
        if (mergedIncreasedValue.isEmpty &&
            descendant.increasedValue.isNotEmpty) {
          mergedIncreasedValue = descendant.increasedValue;
        }
        if (mergedDecreasedValue.isEmpty &&
            descendant.decreasedValue.isNotEmpty) {
          mergedDecreasedValue = descendant.decreasedValue;
        }
        if (mergedTooltip.isEmpty && descendant.tooltip.isNotEmpty) {
          mergedTooltip = descendant.tooltip;
        }
        mergedTextDirection ??= descendant.textDirection;
        mergedFlags.addAll(descendant.flags);
        mergedActions.addAll(descendant.actions);
        mergedTags.addAll(descendant.tags);
        for (final SemanticNodeModel nested in descendant.children) {
          absorb(nested);
        }
      }

      for (final SemanticNodeModel child in builtChildren) {
        absorb(child);
      }
    }

    return SemanticNodeModel(
      id: id,
      label: mergedLabel,
      value: mergedValue,
      increasedValue: mergedIncreasedValue,
      decreasedValue: mergedDecreasedValue,
      hint: mergedHint,
      tooltip: mergedTooltip,
      rect: rect,
      flags: List<String>.unmodifiable(mergedFlags),
      actions: List<String>.unmodifiable(mergedActions),
      tags: List<String>.unmodifiable(mergedTags),
      textDirection: mergedTextDirection,
      mergeAllDescendantsIntoThisNode: mergeAllDescendantsIntoThisNode,
      isMergedIntoParent: effectiveMergedIntoParent,
      indexInParent: indexInParent,
      isInvisible: isInvisible,
      children: builtChildren,
    );
  }
}
