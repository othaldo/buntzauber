import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_palette.dart';
import '../../../core/models/coloring_page_data.dart';
import '../../../core/models/coloring_progress_data.dart';
import '../coloring_session_controller.dart';

class ColoringCanvas extends StatefulWidget {
  const ColoringCanvas({
    super.key,
    required this.page,
    required this.fills,
    required this.brushStrokes,
    required this.draftBrushStroke,
    required this.brushSize,
    required this.selectedTool,
    required this.onRegionTap,
    required this.onBrushStrokeStart,
    required this.onBrushStrokeUpdate,
    required this.onBrushStrokeEnd,
    required this.onBrushStrokeCancel,
    this.interactive = true,
  });

  final ColoringPageData page;
  final Map<String, Color> fills;
  final List<BrushStrokeData> brushStrokes;
  final BrushStrokeData? draftBrushStroke;
  final double brushSize;
  final PaintingTool selectedTool;
  final ValueChanged<String>? onRegionTap;
  final void Function(Offset point, double sceneStrokeWidth)?
      onBrushStrokeStart;
  final ValueChanged<Offset>? onBrushStrokeUpdate;
  final VoidCallback? onBrushStrokeEnd;
  final VoidCallback? onBrushStrokeCancel;
  final bool interactive;

  @override
  State<ColoringCanvas> createState() => ColoringCanvasState();
}

class ColoringCanvasState extends State<ColoringCanvas> {
  final TransformationController _transformationController =
      TransformationController();

  Size _lastViewportSize = Size.zero;
  Rect? _lastViewBox;
  double _fitScale = 1.0;
  bool _hasCustomTransform = false;
  int? _activeBrushPointer;

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void resetView() {
    if (_lastViewportSize == Size.zero) {
      return;
    }

    setState(() {
      _hasCustomTransform = false;
      _applyFitTransform(_lastViewportSize);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.interactive) {
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: widget.page.viewBox.width,
          height: widget.page.viewBox.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _ColoringCanvasPainter(
                  page: widget.page,
                  fills: widget.fills,
                  brushStrokes: widget.brushStrokes,
                  draftBrushStroke: widget.draftBrushStroke,
                ),
              ),
              if (widget.page.overlayAsset != null)
                IgnorePointer(
                  child: Image.asset(
                    widget.page.overlayAsset!,
                    fit: BoxFit.fill,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        _syncTransform(viewportSize);

        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: InteractiveViewer(
            transformationController: _transformationController,
            constrained: false,
            boundaryMargin: const EdgeInsets.all(120),
            minScale: math.max(_fitScale, 0.05),
            maxScale: math.max(_fitScale * 6, 6),
            panEnabled: widget.selectedTool == PaintingTool.fill,
            scaleEnabled: true,
            trackpadScrollCausesScale: true,
            onInteractionUpdate: (_) {
              _hasCustomTransform = true;
            },
            child: MouseRegion(
              cursor: widget.selectedTool == PaintingTool.brush
                  ? SystemMouseCursors.precise
                  : SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: widget.selectedTool == PaintingTool.fill
                    ? (details) {
                        final svgOffset = _toSvg(details.localPosition);
                        if (svgOffset == null) {
                          return;
                        }

                        for (final region in widget.page.regions.reversed) {
                          if (region.path.contains(svgOffset)) {
                            widget.onRegionTap?.call(region.id);
                            break;
                          }
                        }
                      }
                    : null,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: widget.selectedTool == PaintingTool.brush
                      ? _handlePointerDown
                      : null,
                  onPointerMove: widget.selectedTool == PaintingTool.brush
                      ? _handlePointerMove
                      : null,
                  onPointerUp: widget.selectedTool == PaintingTool.brush
                      ? _handlePointerUp
                      : null,
                  onPointerCancel: widget.selectedTool == PaintingTool.brush
                      ? _handlePointerCancel
                      : null,
                  child: SizedBox(
                    width: widget.page.viewBox.width,
                    height: widget.page.viewBox.height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _ColoringCanvasPainter(
                            page: widget.page,
                            fills: widget.fills,
                            brushStrokes: widget.brushStrokes,
                            draftBrushStroke: widget.draftBrushStroke,
                          ),
                        ),
                        if (widget.page.overlayAsset != null)
                          IgnorePointer(
                            child: Image.asset(
                              widget.page.overlayAsset!,
                              fit: BoxFit.fill,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _syncTransform(Size viewportSize) {
    if (viewportSize.width <= 0 || viewportSize.height <= 0) {
      return;
    }

    final viewBoxChanged = _lastViewBox != widget.page.viewBox;
    final viewportChanged =
        (_lastViewportSize.width - viewportSize.width).abs() > 0.5 ||
        (_lastViewportSize.height - viewportSize.height).abs() > 0.5;

    if (viewBoxChanged || !_hasCustomTransform || viewportChanged) {
      _hasCustomTransform = false;
      _applyFitTransform(viewportSize);
    }

    _lastViewportSize = viewportSize;
    _lastViewBox = widget.page.viewBox;
  }

  void _applyFitTransform(Size viewportSize) {
    final scale = math.min(
      viewportSize.width / math.max(widget.page.viewBox.width, 1),
      viewportSize.height / math.max(widget.page.viewBox.height, 1),
    );
    final dx = (viewportSize.width - (widget.page.viewBox.width * scale)) / 2;
    final dy = (viewportSize.height - (widget.page.viewBox.height * scale)) / 2;

    _fitScale = scale;
    _transformationController.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Offset? _toSvg(Offset localOffset) {
    if (localOffset.dx < 0 ||
        localOffset.dy < 0 ||
        localOffset.dx > widget.page.viewBox.width ||
        localOffset.dy > widget.page.viewBox.height) {
      return null;
    }

    return localOffset + widget.page.viewBox.topLeft;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activeBrushPointer != null) {
      widget.onBrushStrokeCancel?.call();
      _activeBrushPointer = null;
      return;
    }

    final svgOffset = _toSvg(event.localPosition);
    if (svgOffset == null) {
      return;
    }

    _activeBrushPointer = event.pointer;
    widget.onBrushStrokeStart?.call(svgOffset, _currentSceneStrokeWidth());
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_activeBrushPointer != event.pointer) {
      return;
    }

    final svgOffset = _toSvg(event.localPosition);
    if (svgOffset == null) {
      return;
    }

    widget.onBrushStrokeUpdate?.call(svgOffset);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_activeBrushPointer != event.pointer) {
      return;
    }

    _activeBrushPointer = null;
    widget.onBrushStrokeEnd?.call();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_activeBrushPointer != event.pointer) {
      return;
    }

    _activeBrushPointer = null;
    widget.onBrushStrokeCancel?.call();
  }

  double _currentSceneStrokeWidth() {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    final safeScale = currentScale <= 0 ? 1.0 : currentScale;
    return (widget.brushSize / safeScale).clamp(0.5, 512.0);
  }
}

class _ColoringCanvasPainter extends CustomPainter {
  _ColoringCanvasPainter({
    required this.page,
    required this.fills,
    required this.brushStrokes,
    required this.draftBrushStroke,
  });

  final ColoringPageData page;
  final Map<String, Color> fills;
  final List<BrushStrokeData> brushStrokes;
  final BrushStrokeData? draftBrushStroke;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = AppPalette.outline;

    canvas.save();
    canvas.translate(-page.viewBox.left, -page.viewBox.top);

    for (final region in page.regions) {
      fillPaint.color = fills[region.id] ?? AppPalette.unfilledRegion;
      canvas.drawPath(region.path, fillPaint);
    }

    for (final stroke in brushStrokes) {
      _paintBrushStroke(canvas, stroke);
    }
    if (draftBrushStroke != null) {
      _paintBrushStroke(canvas, draftBrushStroke!);
    }

    if (page.overlayAsset != null) {
      canvas.restore();
      return;
    }

    if (page.outlinePaths.isEmpty) {
      for (final region in page.regions) {
        canvas.drawPath(region.path, outlinePaint);
      }
    } else {
      for (final outlinePath in page.outlinePaths) {
        canvas.drawPath(outlinePath, outlinePaint);
      }
    }

    canvas.restore();
  }

  void _paintBrushStroke(Canvas canvas, BrushStrokeData stroke) {
    if (stroke.points.isEmpty) {
      return;
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke.width
      ..color = stroke.color;

    if (stroke.points.length == 1) {
      canvas.drawCircle(stroke.points.first, stroke.width / 2, paint..style = PaintingStyle.fill);
      return;
    }

    final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
    for (var index = 1; index < stroke.points.length; index++) {
      final point = stroke.points[index];
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ColoringCanvasPainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.fills != fills ||
        oldDelegate.brushStrokes != brushStrokes ||
        oldDelegate.draftBrushStroke != draftBrushStroke;
  }
}
