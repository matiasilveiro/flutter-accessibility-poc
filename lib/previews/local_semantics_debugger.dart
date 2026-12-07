import 'dart:math' as math;
import 'dart:ui' show CheckedState;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widget_previews.dart';

import 'accessibility_previews.dart';

/// Formats a human-readable semantics summary for [node], matching the
/// conventions of Flutter's built-in [SemanticsDebugger].
String formatSemanticsMessage(SemanticsNode node) {
  final SemanticsData data = node.getSemanticsData();
  final annotations = <String>[];

  var wantsTap = false;
  if (data.flagsCollection.isChecked != CheckedState.none) {
    annotations.add(
      data.flagsCollection.isChecked == CheckedState.isTrue
          ? 'checked'
          : 'unchecked',
    );
    wantsTap = true;
  }
  if (data.flagsCollection.isTextField) {
    annotations.add('textfield');
    wantsTap = true;
  }

  if (data.hasAction(SemanticsAction.tap)) {
    if (!wantsTap) {
      annotations.add('button');
    }
  } else {
    if (wantsTap) {
      annotations.add('disabled');
    }
  }

  if (data.hasAction(SemanticsAction.longPress)) {
    annotations.add('long-pressable');
  }

  final bool isScrollable =
      data.hasAction(SemanticsAction.scrollLeft) ||
      data.hasAction(SemanticsAction.scrollRight) ||
      data.hasAction(SemanticsAction.scrollUp) ||
      data.hasAction(SemanticsAction.scrollDown);
  if (isScrollable) {
    annotations.add('scrollable');
  }

  final bool isAdjustable =
      data.hasAction(SemanticsAction.increase) ||
      data.hasAction(SemanticsAction.decrease);
  if (isAdjustable) {
    annotations.add('adjustable');
  }

  final bool shouldIgnoreDuplicatedLabel =
      defaultTargetPlatform == TargetPlatform.android &&
      data.attributedLabel.string == data.tooltip;
  final String tooltipAndLabel = <String>[
    if (data.tooltip.isNotEmpty) data.tooltip,
    if (data.attributedLabel.string.isNotEmpty && !shouldIgnoreDuplicatedLabel)
      data.attributedLabel.string,
  ].join('\n');

  if (tooltipAndLabel.isEmpty) {
    return annotations.join('; ').trim();
  }
  if (annotations.isEmpty) {
    return tooltipAndLabel.trim();
  }
  return '$tooltipAndLabel (${annotations.join('; ')})'.trim();
}

/// Collects all non-empty formatted semantics messages within [boundaryNode]'s
/// descendant subtree in traversal order.
@visibleForTesting
List<String> collectLocalSemanticsMessages(SemanticsNode boundaryNode) {
  final messages = <String>[];

  void visit(SemanticsNode node) {
    if (node.traversalChildIdentifier != null || node.isInvisible) {
      return;
    }
    final message = formatSemanticsMessage(node);
    if (message.isNotEmpty) {
      messages.add(message);
    }
    if (!node.mergeAllDescendantsIntoThisNode) {
      node.visitChildren((SemanticsNode child) {
        visit(child);
        return true;
      });
    }
  }

  boundaryNode.visitChildren((SemanticsNode child) {
    visit(child);
    return true;
  });

  return messages;
}

/// A subtree-scoped semantics visualizer safe to use inside isolated widget
/// previews without painting the outer previewer scaffold's semantics tree.
class LocalSemanticsDebugger extends StatefulWidget {
  const LocalSemanticsDebugger({
    super.key,
    required this.child,
    this.labelStyle = const TextStyle(
      color: Color(0xFF000000),
      fontSize: 10.0,
      height: 0.9,
    ),
    this.backgroundOpacity = 0.88,
  });

  final Widget child;
  final TextStyle labelStyle;
  final double backgroundOpacity;

  @override
  State<LocalSemanticsDebugger> createState() => _LocalSemanticsDebuggerState();
}

class _LocalSemanticsDebuggerState extends State<LocalSemanticsDebugger> {
  final GlobalKey _boundaryKey = GlobalKey();
  SemanticsHandle? _semanticsHandle;
  PipelineOwner? _pipelineOwner;
  int _generation = 0;
  bool _updateScheduled = false;

  @override
  void initState() {
    super.initState();
    _semanticsHandle = SemanticsBinding.instance.ensureSemantics();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final PipelineOwner newOwner = View.pipelineOwnerOf(context);
    if (newOwner != _pipelineOwner) {
      _pipelineOwner?.semanticsOwner?.removeListener(_onSemanticsUpdate);
      newOwner.semanticsOwner?.addListener(_onSemanticsUpdate);
      _pipelineOwner = newOwner;
    }
  }

  @override
  void dispose() {
    _pipelineOwner?.semanticsOwner?.removeListener(_onSemanticsUpdate);
    _semanticsHandle?.dispose();
    super.dispose();
  }

  void _onSemanticsUpdate() {
    _generation++;
    if (_updateScheduled) {
      return;
    }
    _updateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      if (mounted) {
        setState(() {});
      }
    }, debugLabel: 'LocalSemanticsDebugger.update');
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: CustomPaint(
        foregroundPainter: _LocalSemanticsPainter(
          boundaryKey: _boundaryKey,
          generation: _generation,
          labelStyle: widget.labelStyle,
          backgroundOpacity: widget.backgroundOpacity,
        ),
        child: Semantics(
          key: _boundaryKey,
          container: true,
          explicitChildNodes: true,
          child: widget.child,
        ),
      ),
    );
  }
}

class _LocalSemanticsPainter extends CustomPainter {
  const _LocalSemanticsPainter({
    required this.boundaryKey,
    required this.generation,
    required this.labelStyle,
    required this.backgroundOpacity,
  });

  final GlobalKey boundaryKey;
  final int generation;
  final TextStyle labelStyle;
  final double backgroundOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final RenderObject? renderObject = boundaryKey.currentContext
        ?.findRenderObject();
    final SemanticsNode? boundaryNode = renderObject?.debugSemantics;
    if (boundaryNode == null) {
      return;
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final int depth = _findDepth(boundaryNode);
    var childIndex = 0;
    boundaryNode.visitChildren((SemanticsNode child) {
      _paintNode(canvas, child, math.max(1, depth - 1), childIndex, 0);
      childIndex += 1;
      return true;
    });

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LocalSemanticsPainter oldDelegate) {
    return boundaryKey != oldDelegate.boundaryKey ||
        generation != oldDelegate.generation ||
        labelStyle != oldDelegate.labelStyle ||
        backgroundOpacity != oldDelegate.backgroundOpacity;
  }

  int _findDepth(SemanticsNode node) {
    if (!node.hasChildren || node.mergeAllDescendantsIntoThisNode) {
      return 1;
    }
    var childrenDepth = 0;
    node.visitChildren((SemanticsNode child) {
      childrenDepth = math.max(childrenDepth, _findDepth(child));
      return true;
    });
    return childrenDepth + 1;
  }

  void _paintNode(
    Canvas canvas,
    SemanticsNode node,
    int rank,
    int indexInParent,
    int level,
  ) {
    if (node.traversalChildIdentifier != null || node.isInvisible) {
      return;
    }

    canvas.save();
    if (node.transform != null) {
      canvas.transform(node.transform!.storage);
    }

    final Rect rect = node.rect;
    if (!rect.isEmpty) {
      final Color lineColor = _colorForNode(indexInParent, level);
      final double strokeWidth = math.max(1.0, rank * 1.5);
      final Rect innerRect = rect.deflate(strokeWidth * 0.5);

      if (innerRect.isEmpty) {
        final fill = Paint()
          ..color = lineColor.withValues(alpha: backgroundOpacity)
          ..style = PaintingStyle.fill;
        canvas.drawRect(rect, fill);
      } else {
        final fill = Paint()
          ..color = Colors.white.withValues(alpha: backgroundOpacity)
          ..style = PaintingStyle.fill;
        canvas.drawRect(rect, fill);

        final line = Paint()
          ..strokeWidth = strokeWidth
          ..color = lineColor
          ..style = PaintingStyle.stroke;
        canvas.drawRect(innerRect, line);
      }

      _paintMessage(canvas, node, rect);
    }

    if (!node.mergeAllDescendantsIntoThisNode) {
      final int childRank = math.max(1, rank - 1);
      final int childLevel = level + 1;
      var childIndex = 0;
      node.visitChildren((SemanticsNode child) {
        _paintNode(canvas, child, childRank, childIndex, childLevel);
        childIndex += 1;
        return true;
      });
    }

    canvas.restore();
  }

  void _paintMessage(Canvas canvas, SemanticsNode node, Rect rect) {
    final String message = formatSemanticsMessage(node);
    if (message.isEmpty) {
      return;
    }
    canvas.save();
    canvas.clipRect(rect);
    final textPainter = TextPainter()
      ..text = TextSpan(style: labelStyle, text: message)
      ..textDirection = TextDirection.ltr
      ..textAlign = TextAlign.center
      ..layout(maxWidth: rect.width);
    textPainter.paint(
      canvas,
      Alignment.center.inscribe(textPainter.size, rect).topLeft,
    );
    textPainter.dispose();
    canvas.restore();
  }

  static Color _colorForNode(int index, int level) {
    return HSLColor.fromAHSL(
      1.0,
      360.0 * math.Random(level * 10000 + index).nextDouble(),
      1.0,
      0.7,
    ).toColor();
  }
}

/// Public preview wrapper that overlays local subtree semantics visualization.
Widget localSemanticsWrapper(Widget child) =>
    LocalSemanticsDebugger(child: child);

/// Reusable [MultiPreview] showing a widget side by side with its local
/// semantics overlay.
final class SemanticsPreviews extends MultiPreview {
  const SemanticsPreviews({
    this.group = 'Semantics',
    this.size = const Size(390, 640),
  });

  final String group;
  final Size size;

  static PreviewThemeData _defaultTheme() => const AppPreviewThemeData();

  @override
  List<Preview> get previews => <Preview>[
    Preview(
      group: group,
      name: 'Visual',
      size: size,
      brightness: Brightness.light,
      theme: _defaultTheme,
    ),
    Preview(
      group: group,
      name: 'Semantics Overlay',
      size: size,
      brightness: Brightness.light,
      theme: _defaultTheme,
      wrapper: localSemanticsWrapper,
    ),
  ];
}
