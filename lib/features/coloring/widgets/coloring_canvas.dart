import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_palette.dart';
import '../../../core/models/coloring_page_data.dart';

class ColoringCanvas extends StatelessWidget {
  const ColoringCanvas({
    super.key,
    required this.page,
    required this.fills,
    required this.onRegionTap,
  });

  final ColoringPageData page;
  final Map<String, Color> fills;
  final ValueChanged<String>? onRegionTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: page.viewBox.width / page.viewBox.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final viewport = _CanvasViewport.resolve(page.viewBox, size);

          return GestureDetector(
            onTapUp: onRegionTap == null
                ? null
                : (details) {
                    final svgOffset = viewport.toSvg(details.localPosition);
                    if (svgOffset == null) {
                      return;
                    }

                    for (final region in page.regions.reversed) {
                      if (region.path.contains(svgOffset)) {
                        onRegionTap!(region.id);
                        break;
                      }
                    }
                  },
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _ColoringCanvasPainter(
                    page: page,
                    fills: fills,
                    viewport: viewport,
                  ),
                  size: size,
                ),
                if (page.overlayAsset != null || page.overlayBytes != null)
                  IgnorePointer(
                    child: page.overlayBytes != null
                        ? Image.memory(
                            page.overlayBytes!,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          )
                        : Image.asset(
                            page.overlayAsset!,
                            fit: BoxFit.contain,
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ColoringCanvasPainter extends CustomPainter {
  _ColoringCanvasPainter({
    required this.page,
    required this.fills,
    required this.viewport,
  });

  final ColoringPageData page;
  final Map<String, Color> fills;
  final _CanvasViewport viewport;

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
    canvas.translate(viewport.destination.left, viewport.destination.top);
    canvas.scale(viewport.scaleX, viewport.scaleY);
    canvas.translate(-page.viewBox.left, -page.viewBox.top);

    for (final region in page.regions) {
      fillPaint.color = fills[region.id] ?? AppPalette.unfilledRegion;
      canvas.drawPath(region.path, fillPaint);
    }

    if (page.overlayAsset != null || page.overlayBytes != null) {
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

  @override
  bool shouldRepaint(covariant _ColoringCanvasPainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.viewport != viewport ||
        oldDelegate.fills != fills;
  }
}

class _CanvasViewport {
  const _CanvasViewport({
    required this.destination,
    required this.scaleX,
    required this.scaleY,
    required this.viewBox,
  });

  final Rect destination;
  final double scaleX;
  final double scaleY;
  final Rect viewBox;

  static _CanvasViewport resolve(Rect viewBox, Size availableSize) {
    final viewBoxRatio = viewBox.width / viewBox.height;
    final availableRatio = availableSize.width / availableSize.height;

    late final double width;
    late final double height;

    if (availableRatio > viewBoxRatio) {
      height = availableSize.height;
      width = height * viewBoxRatio;
    } else {
      width = availableSize.width;
      height = width / viewBoxRatio;
    }

    final dx = (availableSize.width - width) / 2;
    final dy = (availableSize.height - height) / 2;
    final destination = Rect.fromLTWH(dx, dy, width, height);

    return _CanvasViewport(
      destination: destination,
      scaleX: width / math.max(viewBox.width, 1),
      scaleY: height / math.max(viewBox.height, 1),
      viewBox: viewBox,
    );
  }

  Offset? toSvg(Offset localOffset) {
    if (!destination.contains(localOffset)) {
      return null;
    }

    final relativeDx = (localOffset.dx - destination.left) / destination.width;
    final relativeDy = (localOffset.dy - destination.top) / destination.height;

    return Offset(
      viewBox.left + (relativeDx * viewBox.width),
      viewBox.top + (relativeDy * viewBox.height),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _CanvasViewport &&
        other.destination == destination &&
        other.scaleX == scaleX &&
        other.scaleY == scaleY &&
        other.viewBox == viewBox;
  }

  @override
  int get hashCode => Object.hash(destination, scaleX, scaleY, viewBox);
}
