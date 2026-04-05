import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum BorderRegionMode {
  keep,
  discardAll,
  discardLargest,
}

typedef LineArtTimingCallback = void Function(String label, Duration duration);

class LineArtToSvgConfig {
  const LineArtToSvgConfig({
    this.threshold = 200,
    this.alphaThreshold = 16,
    this.outlineGrow = 1,
    this.gapBridgeDistance = 0,
    this.borderSnapDistance = 0,
    this.canvasInset = 2,
    this.minRegionPixels = 300,
    this.simplifyTolerance = 1.0,
    this.borderRegionMode = BorderRegionMode.keep,
    this.autoCropToInk = true,
    this.cropPadding = 4,
    this.sealCanvasFrame = true,
  });

  final int threshold;
  final int alphaThreshold;
  final int outlineGrow;
  final int gapBridgeDistance;
  final int borderSnapDistance;
  final int canvasInset;
  final int minRegionPixels;
  final double simplifyTolerance;
  final BorderRegionMode borderRegionMode;
  final bool autoCropToInk;
  final int cropPadding;
  final bool sealCanvasFrame;

  LineArtToSvgConfig copyWith({
    int? threshold,
    int? alphaThreshold,
    int? outlineGrow,
    int? gapBridgeDistance,
    int? borderSnapDistance,
    int? canvasInset,
    int? minRegionPixels,
    double? simplifyTolerance,
    BorderRegionMode? borderRegionMode,
    bool? autoCropToInk,
    int? cropPadding,
    bool? sealCanvasFrame,
  }) {
    return LineArtToSvgConfig(
      threshold: threshold ?? this.threshold,
      alphaThreshold: alphaThreshold ?? this.alphaThreshold,
      outlineGrow: outlineGrow ?? this.outlineGrow,
      gapBridgeDistance: gapBridgeDistance ?? this.gapBridgeDistance,
      borderSnapDistance: borderSnapDistance ?? this.borderSnapDistance,
      canvasInset: canvasInset ?? this.canvasInset,
      minRegionPixels: minRegionPixels ?? this.minRegionPixels,
      simplifyTolerance: simplifyTolerance ?? this.simplifyTolerance,
      borderRegionMode: borderRegionMode ?? this.borderRegionMode,
      autoCropToInk: autoCropToInk ?? this.autoCropToInk,
      cropPadding: cropPadding ?? this.cropPadding,
      sealCanvasFrame: sealCanvasFrame ?? this.sealCanvasFrame,
    );
  }
}

class LineArtToSvgResult {
  const LineArtToSvgResult({
    required this.svg,
    required this.regionCount,
  });

  final String svg;
  final int regionCount;
}

img.Image decodeLineArtImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Could not decode input image.');
  }

  return decoded.convert(numChannels: 4);
}

img.Image prepareLineArtSourceImage(
  Uint8List bytes, {
  int maxDimension = 1400,
  LineArtTimingCallback? onTiming,
}) {
  final decodeStopwatch = Stopwatch()..start();
  final decoded = decodeLineArtImage(bytes);
  decodeStopwatch.stop();
  onTiming?.call('decode image', decodeStopwatch.elapsed);

  final resizeStopwatch = Stopwatch()..start();
  final resized = _resizeForProcessing(
    decoded,
    maxDimension: maxDimension,
  );
  resizeStopwatch.stop();
  onTiming?.call('resize image', resizeStopwatch.elapsed);

  return resized;
}

img.Image prepareLineArtSourceImageFromImage(
  img.Image source, {
  int maxDimension = 1400,
  LineArtTimingCallback? onTiming,
}) {
  onTiming?.call('decode image', Duration.zero);

  final resizeStopwatch = Stopwatch()..start();
  final resized = _resizeForProcessing(
    source,
    maxDimension: maxDimension,
  );
  resizeStopwatch.stop();
  onTiming?.call('resize image', resizeStopwatch.elapsed);

  return resized;
}

Uint8List createTransparentLineArtOverlayPng(
  Uint8List bytes, {
  int alphaThreshold = 16,
  int fadeStartThreshold = 232,
  int fullInkThreshold = 170,
  int threshold = 200,
  bool autoCropToInk = true,
  int cropPadding = 4,
}) {
  final overlay = createTransparentLineArtOverlayImage(
    decodeLineArtImage(bytes),
    alphaThreshold: alphaThreshold,
    fadeStartThreshold: fadeStartThreshold,
    fullInkThreshold: fullInkThreshold,
    threshold: threshold,
    autoCropToInk: autoCropToInk,
    cropPadding: cropPadding,
  );

  return Uint8List.fromList(img.encodePng(overlay));
}

img.Image createTransparentLineArtOverlayImage(
  img.Image source, {
  int alphaThreshold = 16,
  int fadeStartThreshold = 232,
  int fullInkThreshold = 170,
  int threshold = 200,
  bool autoCropToInk = true,
  int cropPadding = 4,
  LineArtTimingCallback? onTiming,
}) {
  var preparedSource = source;
  if (autoCropToInk) {
    final cropStopwatch = Stopwatch()..start();
    preparedSource = _cropToInkBounds(
      preparedSource,
      threshold: threshold,
      alphaThreshold: alphaThreshold,
      padding: cropPadding,
    );
    cropStopwatch.stop();
    onTiming?.call('crop overlay bounds', cropStopwatch.elapsed);
  }

  final overlayStopwatch = Stopwatch()..start();
  final overlay = img.Image(
    width: preparedSource.width,
    height: preparedSource.height,
    numChannels: 4,
  );

  for (var y = 0; y < preparedSource.height; y++) {
    for (var x = 0; x < preparedSource.width; x++) {
      final pixel = preparedSource.getPixel(x, y);
      final inputAlpha = pixel.a.toInt();
      if (inputAlpha < alphaThreshold) {
        overlay.setPixelRgba(x, y, 0, 0, 0, 0);
        continue;
      }

      final luminance =
          (0.299 * pixel.r) + (0.587 * pixel.g) + (0.114 * pixel.b);
      final overlayAlpha = luminance <= fullInkThreshold
          ? inputAlpha
          : (((fadeStartThreshold - luminance) /
                          (fadeStartThreshold - fullInkThreshold))
                      .clamp(0.0, 1.0) *
                  inputAlpha)
              .round()
              .clamp(0, 255);

      overlay.setPixelRgba(x, y, 0, 0, 0, overlayAlpha);
    }
  }

  overlayStopwatch.stop();
  onTiming?.call('render overlay', overlayStopwatch.elapsed);
  return overlay;
}

Uint8List normalizeLineArtPng(
  Uint8List bytes, {
  int threshold = 210,
  int alphaThreshold = 16,
  int maxDimension = 1400,
}) {
  final normalized = normalizeLineArtImage(
    prepareLineArtSourceImage(
      bytes,
      maxDimension: maxDimension,
    ),
    threshold: threshold,
    alphaThreshold: alphaThreshold,
  );

  return Uint8List.fromList(img.encodePng(normalized));
}

img.Image normalizeLineArtImage(
  img.Image source, {
  int threshold = 210,
  int alphaThreshold = 16,
  LineArtTimingCallback? onTiming,
}) {
  final stopwatch = Stopwatch()..start();
  final normalized = img.Image(
    width: source.width,
    height: source.height,
    numChannels: 4,
  );

  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final pixel = source.getPixel(x, y);
      final alpha = pixel.a.toInt();
      if (alpha < alphaThreshold) {
        normalized.setPixelRgba(x, y, 0, 0, 0, 0);
        continue;
      }

      final luminance =
          (0.299 * pixel.r) + (0.587 * pixel.g) + (0.114 * pixel.b);
      final isInk = luminance <= threshold;
      normalized.setPixelRgba(
        x,
        y,
        isInk ? 0 : 255,
        isInk ? 0 : 255,
        isInk ? 0 : 255,
        255,
      );
    }
  }

  stopwatch.stop();
  onTiming?.call('normalize line art', stopwatch.elapsed);
  return normalized;
}

img.Image cropLineArtImage(
  img.Image source, {
  required int threshold,
  required int alphaThreshold,
  required int cropPadding,
  LineArtTimingCallback? onTiming,
  String label = 'crop line art bounds',
}) {
  final stopwatch = Stopwatch()..start();
  final cropped = _cropToInkBounds(
    source,
    threshold: threshold,
    alphaThreshold: alphaThreshold,
    padding: cropPadding,
  );
  stopwatch.stop();
  onTiming?.call(label, stopwatch.elapsed);
  return cropped;
}

img.Image _resizeForProcessing(
  img.Image source, {
  required int maxDimension,
}) {
  if (maxDimension <= 0) {
    return source;
  }

  final longestSide = math.max(source.width, source.height);
  if (longestSide <= maxDimension) {
    return source;
  }

  final scale = maxDimension / longestSide;
  final targetWidth = math.max(1, (source.width * scale).round());
  final targetHeight = math.max(1, (source.height * scale).round());

  return img.copyResize(
    source,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.linear,
  );
}

LineArtToSvgResult convertLineArtPng(
  Uint8List bytes, {
  LineArtToSvgConfig config = const LineArtToSvgConfig(),
}) {
  return convertLineArtImage(
    decodeLineArtImage(bytes),
    config: config,
  );
}

LineArtToSvgResult convertLineArtImage(
  img.Image source, {
  LineArtToSvgConfig config = const LineArtToSvgConfig(),
  LineArtTimingCallback? onTiming,
}) {
  var workingSource = source;
  if (config.autoCropToInk) {
    workingSource = cropLineArtImage(
      workingSource,
      threshold: config.threshold,
      alphaThreshold: config.alphaThreshold,
      cropPadding: config.cropPadding,
      onTiming: onTiming,
      label: 'crop line art bounds',
    );
  }
  final width = workingSource.width;
  final height = workingSource.height;

  final barrierStopwatch = Stopwatch()..start();
  final barrierMask = _buildBarrierMask(
    workingSource,
    threshold: config.threshold,
    alphaThreshold: config.alphaThreshold,
  );
  barrierStopwatch.stop();
  onTiming?.call('build barrier mask', barrierStopwatch.elapsed);

  final closeStopwatch = Stopwatch()..start();
  var workingBarrierMask = _closeMask(
    barrierMask,
    width: width,
    height: height,
    radius: config.outlineGrow,
  );
  closeStopwatch.stop();
  onTiming?.call('close mask', closeStopwatch.elapsed);

  if (config.gapBridgeDistance > 0) {
    final bridgeStopwatch = Stopwatch()..start();
    workingBarrierMask = _bridgeNarrowGaps(
      workingBarrierMask,
      width: width,
      height: height,
      maxGap: config.gapBridgeDistance,
    );
    bridgeStopwatch.stop();
    onTiming?.call('bridge narrow gaps', bridgeStopwatch.elapsed);
  }
  if (config.borderSnapDistance > 0) {
    final borderSnapStopwatch = Stopwatch()..start();
    _snapBarrierToSideBorders(
      workingBarrierMask,
      width: width,
      height: height,
      distance: config.borderSnapDistance,
    );
    borderSnapStopwatch.stop();
    onTiming?.call('snap border contours', borderSnapStopwatch.elapsed);
  }
  if (config.canvasInset > 0) {
    final insetStopwatch = Stopwatch()..start();
    _applyCanvasInsetBarrier(
      workingBarrierMask,
      width: width,
      height: height,
      inset: config.canvasInset,
    );
    insetStopwatch.stop();
    onTiming?.call('apply canvas inset', insetStopwatch.elapsed);
  }
  if (config.sealCanvasFrame) {
    final sealStopwatch = Stopwatch()..start();
    _sealFrame(workingBarrierMask, width: width, height: height);
    sealStopwatch.stop();
    onTiming?.call('seal canvas frame', sealStopwatch.elapsed);
  }

  final extractStopwatch = Stopwatch()..start();
  var regions = _RegionExtractor(
    width: width,
    height: height,
    barrierMask: workingBarrierMask,
    minRegionPixels: config.minRegionPixels,
    borderRegionMode: config.borderRegionMode,
  ).extract();
  extractStopwatch.stop();
  onTiming?.call('extract regions', extractStopwatch.elapsed);

  final reclaimStopwatch = Stopwatch()..start();
  regions = _reclaimOutlineMargin(
    regions,
    width: width,
    height: height,
    originalBarrierMask: barrierMask,
    workingBarrierMask: workingBarrierMask,
    radius: config.outlineGrow,
    canvasInset: config.canvasInset,
  );
  reclaimStopwatch.stop();
  onTiming?.call('reclaim outline margin', reclaimStopwatch.elapsed);

  final trimStopwatch = Stopwatch()..start();
  regions = _trimRegionsToCanvasInset(
    regions,
    width: width,
    height: height,
    inset: config.canvasInset,
    minRegionPixels: config.minRegionPixels,
  );
  trimStopwatch.stop();
  onTiming?.call('trim canvas inset', trimStopwatch.elapsed);

  if (regions.isEmpty) {
    throw const FormatException(
      'No fillable regions found. Try a higher threshold, more outline growth, '
      'or a simpler black-on-white line art PNG.',
    );
  }

  final svgStopwatch = Stopwatch()..start();
  final svg = _SvgWriter(
    width: width,
    height: height,
    simplifyTolerance: config.simplifyTolerance,
  ).write(regions);
  svgStopwatch.stop();
  onTiming?.call('write svg', svgStopwatch.elapsed);

  return LineArtToSvgResult(
    svg: svg,
    regionCount: regions.length,
  );
}

Uint8List _buildBarrierMask(
  img.Image source, {
  required int threshold,
  required int alphaThreshold,
}) {
  final mask = Uint8List(source.width * source.height);

  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final pixel = source.getPixel(x, y);
      final alpha = pixel.a.toInt();
      if (alpha < alphaThreshold) {
        mask[(y * source.width) + x] = 0;
        continue;
      }

      final luminance =
          (0.299 * pixel.r) + (0.587 * pixel.g) + (0.114 * pixel.b);
      mask[(y * source.width) + x] = luminance <= threshold ? 1 : 0;
    }
  }

  return mask;
}

img.Image _cropToInkBounds(
  img.Image source, {
  required int threshold,
  required int alphaThreshold,
  required int padding,
}) {
  var minX = source.width;
  var minY = source.height;
  var maxX = -1;
  var maxY = -1;

  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final pixel = source.getPixel(x, y);
      if (pixel.a.toInt() < alphaThreshold) {
        continue;
      }
      final luminance =
          (0.299 * pixel.r) + (0.587 * pixel.g) + (0.114 * pixel.b);
      if (luminance > threshold) {
        continue;
      }
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
    }
  }

  if (maxX < minX || maxY < minY) {
    return source;
  }

  final left = math.max(0, minX - padding);
  final top = math.max(0, minY - padding);
  final right = math.min(source.width - 1, maxX + padding);
  final bottom = math.min(source.height - 1, maxY + padding);

  return img.copyCrop(
    source,
    x: left,
    y: top,
    width: right - left + 1,
    height: bottom - top + 1,
  );
}

Uint8List _dilateMask(
  Uint8List input, {
  required int width,
  required int height,
  required int radius,
}) {
  if (radius <= 0) {
    return Uint8List.fromList(input);
  }

  final grown = Uint8List.fromList(input);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final index = (y * width) + x;
      if (input[index] == 0) {
        continue;
      }

      for (var dy = -radius; dy <= radius; dy++) {
        for (var dx = -radius; dx <= radius; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) {
            continue;
          }
          grown[(ny * width) + nx] = 1;
        }
      }
    }
  }

  return grown;
}

Uint8List _erodeMask(
  Uint8List input, {
  required int width,
  required int height,
  required int radius,
}) {
  if (radius <= 0) {
    return Uint8List.fromList(input);
  }

  final eroded = Uint8List.fromList(input);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final index = (y * width) + x;
      if (input[index] == 0) {
        eroded[index] = 0;
        continue;
      }

      var keep = true;
      for (var dy = -radius; dy <= radius && keep; dy++) {
        for (var dx = -radius; dx <= radius; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) {
            keep = false;
            break;
          }
          if (input[(ny * width) + nx] == 0) {
            keep = false;
            break;
          }
        }
      }

      eroded[index] = keep ? 1 : 0;
    }
  }

  return eroded;
}

Uint8List _closeMask(
  Uint8List input, {
  required int width,
  required int height,
  required int radius,
}) {
  if (radius <= 0) {
    return Uint8List.fromList(input);
  }

  final dilated = _dilateMask(
    input,
    width: width,
    height: height,
    radius: radius,
  );
  return _erodeMask(
    dilated,
    width: width,
    height: height,
    radius: radius,
  );
}

Uint8List _bridgeNarrowGaps(
  Uint8List input, {
  required int width,
  required int height,
  required int maxGap,
}) {
  if (maxGap <= 0) {
    return Uint8List.fromList(input);
  }

  final bridged = Uint8List.fromList(input);

  for (var y = 0; y < height; y++) {
    _bridgeLine(
      bridged,
      [
        for (var x = 0; x < width; x++) (y * width) + x,
      ],
      maxGap: maxGap,
    );
  }

  for (var x = 0; x < width; x++) {
    _bridgeLine(
      bridged,
      [
        for (var y = 0; y < height; y++) (y * width) + x,
      ],
      maxGap: maxGap,
    );
  }

  for (var startX = 0; startX < width; startX++) {
    final diagonal = <int>[];
    for (var x = startX, y = 0; x < width && y < height; x++, y++) {
      diagonal.add((y * width) + x);
    }
    _bridgeLine(bridged, diagonal, maxGap: maxGap);
  }
  for (var startY = 1; startY < height; startY++) {
    final diagonal = <int>[];
    for (var x = 0, y = startY; x < width && y < height; x++, y++) {
      diagonal.add((y * width) + x);
    }
    _bridgeLine(bridged, diagonal, maxGap: maxGap);
  }

  for (var startX = 0; startX < width; startX++) {
    final diagonal = <int>[];
    for (var x = startX, y = 0; x >= 0 && y < height; x--, y++) {
      diagonal.add((y * width) + x);
    }
    _bridgeLine(bridged, diagonal, maxGap: maxGap);
  }
  for (var startY = 1; startY < height; startY++) {
    final diagonal = <int>[];
    for (var x = width - 1, y = startY; x >= 0 && y < height; x--, y++) {
      diagonal.add((y * width) + x);
    }
    _bridgeLine(bridged, diagonal, maxGap: maxGap);
  }

  return bridged;
}

void _bridgeLine(
  Uint8List mask,
  List<int> indices, {
  required int maxGap,
}) {
  if (indices.length < 3) {
    return;
  }

  var cursor = 0;
  while (cursor < indices.length) {
    while (cursor < indices.length && mask[indices[cursor]] == 1) {
      cursor++;
    }
    final gapStart = cursor;
    while (cursor < indices.length && mask[indices[cursor]] == 0) {
      cursor++;
    }
    final gapEnd = cursor - 1;

    if (gapStart == 0 || cursor >= indices.length || gapEnd < gapStart) {
      continue;
    }

    final gapLength = gapEnd - gapStart + 1;
    if (gapLength > maxGap) {
      continue;
    }

    for (var index = gapStart; index <= gapEnd; index++) {
      mask[indices[index]] = 1;
    }
  }
}

void _snapBarrierToSideBorders(
  Uint8List mask, {
  required int width,
  required int height,
  required int distance,
}) {
  if (distance <= 0) {
    return;
  }

  final visited = Uint8List(width * height);
  final maxEndpointThickness = math.max(18, distance * 3);
  final maxEndpointPixels = math.max(32, distance * 8);
  const snapSlack = 4;

  for (var index = 0; index < mask.length; index++) {
    if (mask[index] == 0 || visited[index] == 1) {
      continue;
    }

    final queue = Queue<int>()..add(index);
    visited[index] = 1;
    final component = <int>[];
    final leftFrontierRows = <int, int>{};
    final rightFrontierRows = <int, int>{};

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      component.add(current);
      final x = current % width;
      final y = current ~/ width;

      final currentLeft = leftFrontierRows[y];
      if (currentLeft == null || x < currentLeft) {
        leftFrontierRows[y] = x;
      }

      final currentRight = rightFrontierRows[y];
      if (currentRight == null || x > currentRight) {
        rightFrontierRows[y] = x;
      }

      for (final neighbor in _neighbors8Static(x, y, width, height)) {
        if (mask[neighbor] == 0 || visited[neighbor] == 1) {
          continue;
        }
        visited[neighbor] = 1;
        queue.add(neighbor);
      }
    }

    final leftCandidates = leftFrontierRows.entries
        .where((entry) => entry.value <= distance + snapSlack)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    _snapBorderCandidateCluster(
      candidates: leftCandidates,
      width: width,
      distance: distance,
      maxEndpointPixels: maxEndpointPixels,
      maxEndpointThickness: maxEndpointThickness,
      fillFrom: (rowX) => 0,
      fillTo: (rowX) => rowX,
      writePixel: (y, x) => mask[(y * width) + x] = 1,
    );

    final rightCandidates = rightFrontierRows.entries
        .where((entry) => entry.value >= width - 1 - distance - snapSlack)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    _snapBorderCandidateCluster(
      candidates: rightCandidates,
      width: width,
      distance: distance,
      maxEndpointPixels: maxEndpointPixels,
      maxEndpointThickness: maxEndpointThickness,
      fillFrom: (rowX) => rowX,
      fillTo: (rowX) => width - 1,
      writePixel: (y, x) => mask[(y * width) + x] = 1,
      isRightSide: true,
    );
  }
}

void _snapBorderCandidateCluster({
  required List<MapEntry<int, int>> candidates,
  required int width,
  required int distance,
  required int maxEndpointPixels,
  required int maxEndpointThickness,
  required int Function(int rowX) fillFrom,
  required int Function(int rowX) fillTo,
  required void Function(int y, int x) writePixel,
  bool isRightSide = false,
}) {
  if (candidates.isEmpty) {
    return;
  }

  var start = 0;
  while (start < candidates.length) {
    var end = start;
    while (end + 1 < candidates.length &&
        candidates[end + 1].key <= candidates[end].key + 1) {
      end += 1;
    }

    final cluster = candidates.sublist(start, end + 1);
    final hasCoreContact = cluster.any(
      (entry) => isRightSide
          ? entry.value >= width - 1 - distance
          : entry.value <= distance,
    );
    final thickness = cluster.last.key - cluster.first.key + 1;
    if (hasCoreContact &&
        cluster.length <= maxEndpointPixels &&
        thickness <= maxEndpointThickness) {
      for (final candidate in cluster) {
        final from = fillFrom(candidate.value);
        final to = fillTo(candidate.value);
        for (var x = from; x <= to; x++) {
          writePixel(candidate.key, x);
        }
      }
    }

    start = end + 1;
  }
}

Iterable<int> _neighbors8Static(int x, int y, int width, int height) sync* {
  for (var dy = -1; dy <= 1; dy++) {
    for (var dx = -1; dx <= 1; dx++) {
      if (dx == 0 && dy == 0) {
        continue;
      }
      final nx = x + dx;
      final ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= width || ny >= height) {
        continue;
      }
      yield (ny * width) + nx;
    }
  }
}

void _sealFrame(
  Uint8List mask, {
  required int width,
  required int height,
}) {
  if (width < 2 || height < 2) {
    return;
  }

  for (var x = 0; x < width; x++) {
    mask[x] = 1;
    mask[((height - 1) * width) + x] = 1;
  }
  for (var y = 0; y < height; y++) {
    mask[y * width] = 1;
    mask[(y * width) + width - 1] = 1;
  }
}

List<_Region> _reclaimOutlineMargin(
  List<_Region> regions, {
  required int width,
  required int height,
  required Uint8List originalBarrierMask,
  required Uint8List workingBarrierMask,
  required int radius,
  required int canvasInset,
}) {
  if (radius <= 0 || regions.isEmpty) {
    return regions;
  }

  final owner = Int32List(width * height);
  for (var index = 0; index < owner.length; index++) {
    owner[index] = -1;
  }

  final queue = Queue<_ExpansionNode>();
  final builders = <_MutableRegion>[
    for (final region in regions)
      _MutableRegion(
        id: region.id,
        pixels: List<int>.from(region.pixels),
        minX: region.minX,
        minY: region.minY,
        maxX: region.maxX,
        maxY: region.maxY,
      ),
  ];

  for (var regionIndex = 0; regionIndex < regions.length; regionIndex++) {
    for (final pixel in regions[regionIndex].pixels) {
      owner[pixel] = regionIndex;
      queue.add(
          _ExpansionNode(pixel: pixel, regionIndex: regionIndex, distance: 0));
    }
  }

  while (queue.isNotEmpty) {
    final current = queue.removeFirst();
    if (current.distance >= radius) {
      continue;
    }

    final x = current.pixel % width;
    final y = current.pixel ~/ width;
    for (final neighbor in _neighbors4Static(x, y, width, height)) {
      final nx = neighbor % width;
      final ny = neighbor ~/ width;
      if (_isInsideCanvasInset(
        nx,
        ny,
        width: width,
        height: height,
        inset: math.max(1, canvasInset),
      )) {
        continue;
      }
      if (owner[neighbor] != -1) {
        continue;
      }
      if (originalBarrierMask[neighbor] == 1) {
        continue;
      }
      if (workingBarrierMask[neighbor] == 0) {
        continue;
      }

      owner[neighbor] = current.regionIndex;
      builders[current.regionIndex].addPixel(neighbor, width: width);
      queue.add(
        _ExpansionNode(
          pixel: neighbor,
          regionIndex: current.regionIndex,
          distance: current.distance + 1,
        ),
      );
    }
  }

  return [
    for (final builder in builders) builder.build(),
  ];
}

void _applyCanvasInsetBarrier(
  Uint8List mask, {
  required int width,
  required int height,
  required int inset,
}) {
  if (inset <= 0 || width <= inset * 2 || height <= inset * 2) {
    return;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (_isInsideCanvasInset(x, y,
          width: width, height: height, inset: inset)) {
        mask[(y * width) + x] = 1;
      }
    }
  }
}

bool _isInsideCanvasInset(
  int x,
  int y, {
  required int width,
  required int height,
  required int inset,
}) {
  if (inset <= 0) {
    return false;
  }
  return x < inset || y < inset || x >= width - inset || y >= height - inset;
}

List<_Region> _trimRegionsToCanvasInset(
  List<_Region> regions, {
  required int width,
  required int height,
  required int inset,
  required int minRegionPixels,
}) {
  if (inset <= 0) {
    return regions;
  }

  final trimmed = <_Region>[];
  for (final region in regions) {
    final pixels = <int>[];
    var minX = 1 << 30;
    var minY = 1 << 30;
    var maxX = -1;
    var maxY = -1;

    for (final pixel in region.pixels) {
      final x = pixel % width;
      final y = pixel ~/ width;
      if (x < inset || y < inset || x >= width - inset || y >= height - inset) {
        continue;
      }
      pixels.add(pixel);
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
    }

    if (pixels.length < minRegionPixels) {
      continue;
    }

    trimmed.add(
      _Region(
        id: region.id,
        pixels: pixels,
        minX: minX,
        minY: minY,
        maxX: maxX,
        maxY: maxY,
      ),
    );
  }

  return trimmed;
}

Iterable<int> _neighbors4Static(int x, int y, int width, int height) sync* {
  if (x > 0) {
    yield (y * width) + (x - 1);
  }
  if (x < width - 1) {
    yield (y * width) + (x + 1);
  }
  if (y > 0) {
    yield ((y - 1) * width) + x;
  }
  if (y < height - 1) {
    yield ((y + 1) * width) + x;
  }
}

class _ExpansionNode {
  const _ExpansionNode({
    required this.pixel,
    required this.regionIndex,
    required this.distance,
  });

  final int pixel;
  final int regionIndex;
  final int distance;
}

class _RegionExtractor {
  _RegionExtractor({
    required this.width,
    required this.height,
    required this.barrierMask,
    required this.minRegionPixels,
    required this.borderRegionMode,
  });

  final int width;
  final int height;
  final Uint8List barrierMask;
  final int minRegionPixels;
  final BorderRegionMode borderRegionMode;

  List<_Region> extract() {
    final visited = Uint8List(width * height);
    final candidates = <_RegionCandidate>[];

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final startIndex = (y * width) + x;
        if (visited[startIndex] == 1 || barrierMask[startIndex] == 1) {
          continue;
        }

        final queue = Queue<int>()..add(startIndex);
        final pixels = <int>[];
        visited[startIndex] = 1;
        var touchesBorder = false;
        var minX = x;
        var maxX = x;
        var minY = y;
        var maxY = y;

        while (queue.isNotEmpty) {
          final current = queue.removeFirst();
          final cx = current % width;
          final cy = current ~/ width;
          pixels.add(current);

          if (cx == 0 || cy == 0 || cx == width - 1 || cy == height - 1) {
            touchesBorder = true;
          }
          minX = math.min(minX, cx);
          maxX = math.max(maxX, cx);
          minY = math.min(minY, cy);
          maxY = math.max(maxY, cy);

          for (final neighbor in _neighbors4(cx, cy)) {
            if (visited[neighbor] == 1 || barrierMask[neighbor] == 1) {
              continue;
            }
            visited[neighbor] = 1;
            queue.add(neighbor);
          }
        }

        if (pixels.length < minRegionPixels) {
          continue;
        }

        candidates.add(
          _RegionCandidate(
            pixels: pixels,
            minX: minX,
            minY: minY,
            maxX: maxX,
            maxY: maxY,
            touchesBorder: touchesBorder,
          ),
        );
      }
    }

    final filtered = _filterBorderRegions(candidates);
    return [
      for (var index = 0; index < filtered.length; index++)
        _Region(
          id: 'region_${index + 1}',
          pixels: filtered[index].pixels,
          minX: filtered[index].minX,
          minY: filtered[index].minY,
          maxX: filtered[index].maxX,
          maxY: filtered[index].maxY,
        ),
    ];
  }

  List<_RegionCandidate> _filterBorderRegions(
      List<_RegionCandidate> candidates) {
    switch (borderRegionMode) {
      case BorderRegionMode.keep:
        return candidates;
      case BorderRegionMode.discardAll:
        return candidates.where((region) => !region.touchesBorder).toList();
      case BorderRegionMode.discardLargest:
        _RegionCandidate? largestBorderRegion;
        for (final candidate in candidates) {
          if (!candidate.touchesBorder) {
            continue;
          }
          if (largestBorderRegion == null ||
              candidate.pixels.length > largestBorderRegion.pixels.length) {
            largestBorderRegion = candidate;
          }
        }
        return candidates
            .where((candidate) => !identical(candidate, largestBorderRegion))
            .toList();
    }
  }

  Iterable<int> _neighbors4(int x, int y) sync* {
    if (x > 0) {
      yield (y * width) + (x - 1);
    }
    if (x < width - 1) {
      yield (y * width) + (x + 1);
    }
    if (y > 0) {
      yield ((y - 1) * width) + x;
    }
    if (y < height - 1) {
      yield ((y + 1) * width) + x;
    }
  }
}

class _RegionCandidate {
  const _RegionCandidate({
    required this.pixels,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
    required this.touchesBorder,
  });

  final List<int> pixels;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
  final bool touchesBorder;
}

class _Region {
  _Region({
    required this.id,
    required this.pixels,
    Set<int>? pixelSet,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  }) : pixelSet = pixelSet ?? pixels.toSet();

  final String id;
  final List<int> pixels;
  final Set<int> pixelSet;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
}

class _MutableRegion {
  _MutableRegion({
    required this.id,
    required this.pixels,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final String id;
  final List<int> pixels;
  int minX;
  int minY;
  int maxX;
  int maxY;

  void addPixel(int pixel, {required int width}) {
    pixels.add(pixel);
    final x = pixel % width;
    final y = pixel ~/ width;
    minX = math.min(minX, x);
    minY = math.min(minY, y);
    maxX = math.max(maxX, x);
    maxY = math.max(maxY, y);
  }

  _Region build() {
    return _Region(
      id: id,
      pixels: pixels,
      minX: minX,
      minY: minY,
      maxX: maxX,
      maxY: maxY,
    );
  }
}

class _SvgWriter {
  const _SvgWriter({
    required this.width,
    required this.height,
    required this.simplifyTolerance,
  });

  final int width;
  final int height;
  final double simplifyTolerance;

  String write(List<_Region> regions) {
    final buffer = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height" data-buntzauber="page">',
      )
      ..writeln('  <g id="regions" data-buntzauber="regions">');

    for (final region in regions) {
      final loops = _traceLoops(region);
      if (loops.isEmpty) {
        continue;
      }

      final pathData = loops
          .map(
            (loop) => _loopToPath(
              _simplifyClosedLoop(loop, simplifyTolerance),
            ),
          )
          .where((segment) => segment.isNotEmpty)
          .join(' ');
      if (pathData.isEmpty) {
        continue;
      }

      buffer.writeln(
        '    <path id="${region.id}" d="$pathData" fill-rule="evenodd" />',
      );
    }

    buffer
      ..writeln('  </g>')
      ..writeln('</svg>');

    return buffer.toString();
  }

  List<List<_Point>> _traceLoops(_Region region) {
    final edges = <int, int>{};

    bool contains(int x, int y) {
      if (x < region.minX ||
          x > region.maxX ||
          y < region.minY ||
          y > region.maxY) {
        return false;
      }
      return region.pixelSet.contains((y * width) + x);
    }

    for (final pixelIndex in region.pixels) {
      final x = pixelIndex % width;
      final y = pixelIndex ~/ width;

      if (!contains(x, y - 1)) {
        edges[_encodeVertex(x, y)] = _encodeVertex(x + 1, y);
      }
      if (!contains(x + 1, y)) {
        edges[_encodeVertex(x + 1, y)] = _encodeVertex(x + 1, y + 1);
      }
      if (!contains(x, y + 1)) {
        edges[_encodeVertex(x + 1, y + 1)] = _encodeVertex(x, y + 1);
      }
      if (!contains(x - 1, y)) {
        edges[_encodeVertex(x, y + 1)] = _encodeVertex(x, y);
      }
    }

    final loops = <List<_Point>>[];
    final remaining = Map<int, int>.from(edges);

    while (remaining.isNotEmpty) {
      final start = remaining.keys.first;
      final loop = <_Point>[_decodeVertex(start)];
      var current = start;

      while (true) {
        final next = remaining.remove(current);
        if (next == null) {
          break;
        }
        loop.add(_decodeVertex(next));
        current = next;
        if (current == start) {
          break;
        }
      }

      if (loop.length >= 4) {
        loops.add(_removeCollinear(loop));
      }
    }

    return loops;
  }

  String _loopToPath(List<_Point> loop) {
    if (loop.length < 4) {
      return '';
    }

    final commands = <String>[
      'M ${loop.first.x} ${loop.first.y}',
      for (final point in loop.skip(1)) 'L ${point.x} ${point.y}',
      'Z',
    ];
    return commands.join(' ');
  }

  List<_Point> _removeCollinear(List<_Point> points) {
    if (points.length <= 3) {
      return points;
    }

    final cleaned = <_Point>[];
    for (var index = 0; index < points.length; index++) {
      final previous = points[(index - 1 + points.length) % points.length];
      final current = points[index];
      final next = points[(index + 1) % points.length];

      final dx1 = current.x - previous.x;
      final dy1 = current.y - previous.y;
      final dx2 = next.x - current.x;
      final dy2 = next.y - current.y;

      final collinear = (dx1 == 0 && dx2 == 0) || (dy1 == 0 && dy2 == 0);
      if (!collinear || index == 0) {
        cleaned.add(current);
      }
    }
    return cleaned;
  }

  List<_Point> _simplifyClosedLoop(List<_Point> points, double tolerance) {
    if (tolerance <= 0 || points.length < 5) {
      return points;
    }

    final openPoints = points.sublist(0, points.length - 1);
    if (openPoints.length < 3) {
      return points;
    }

    final simplified = _simplifyPolyline(openPoints, tolerance);
    return <_Point>[
      ...simplified,
      simplified.first,
    ];
  }

  List<_Point> _simplifyPolyline(List<_Point> points, double tolerance) {
    if (points.length < 3) {
      return points;
    }

    var maxDistance = 0.0;
    var index = 0;

    for (var i = 1; i < points.length - 1; i++) {
      final distance = _perpendicularDistance(
        points[i],
        points.first,
        points.last,
      );
      if (distance > maxDistance) {
        index = i;
        maxDistance = distance;
      }
    }

    if (maxDistance <= tolerance) {
      return <_Point>[points.first, points.last];
    }

    final left = _simplifyPolyline(points.sublist(0, index + 1), tolerance);
    final right = _simplifyPolyline(points.sublist(index), tolerance);

    return <_Point>[
      ...left.take(left.length - 1),
      ...right,
    ];
  }

  double _perpendicularDistance(_Point point, _Point start, _Point end) {
    final dx = end.x - start.x;
    final dy = end.y - start.y;
    if (dx == 0 && dy == 0) {
      return math.sqrt(
        math.pow(point.x - start.x, 2) + math.pow(point.y - start.y, 2),
      );
    }

    final numerator = ((dy * point.x) -
            (dx * point.y) +
            (end.x * start.y) -
            (end.y * start.x))
        .abs();
    final denominator = math.sqrt((dy * dy) + (dx * dx));
    return numerator / denominator;
  }

  int _encodeVertex(int x, int y) => (y * (width + 1)) + x;

  _Point _decodeVertex(int encoded) {
    final x = encoded % (width + 1);
    final y = encoded ~/ (width + 1);
    return _Point(x.toDouble(), y.toDouble());
  }
}

class _Point {
  const _Point(this.x, this.y);

  final double x;
  final double y;
}
