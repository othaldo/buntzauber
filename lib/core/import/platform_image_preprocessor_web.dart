// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:html' as html;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'lineart_to_svg_converter.dart';
import 'platform_preprocessed_image.dart';

Future<PlatformPreprocessedImage> preprocessImportImageForPlatform(
  Uint8List sourceBytes, {
  required int maxDimension,
  LineArtTimingCallback? onTiming,
}) async {
  if (sourceBytes.isEmpty) {
    return PlatformPreprocessedImage(sourceBytes: sourceBytes);
  }

  final decodeStopwatch = Stopwatch()..start();
  final sourceBlob = html.Blob([sourceBytes]);
  final sourceUrl = html.Url.createObjectUrlFromBlob(sourceBlob);
  final image = html.ImageElement();
  final loadCompleter = Completer<void>();

  late final StreamSubscription<html.Event> loadSubscription;
  late final StreamSubscription<html.Event> errorSubscription;

  loadSubscription = image.onLoad.listen((_) {
    loadCompleter.complete();
  });
  errorSubscription = image.onError.listen((_) {
    loadCompleter.completeError(
      const FormatException('Could not decode image in browser.'),
    );
  });

  image.src = sourceUrl;

  try {
    await loadCompleter.future;
  } finally {
    await loadSubscription.cancel();
    await errorSubscription.cancel();
    html.Url.revokeObjectUrl(sourceUrl);
  }

  decodeStopwatch.stop();
  onTiming?.call('browser decode image', decodeStopwatch.elapsed);

  final sourceWidth = image.naturalWidth;
  final sourceHeight = image.naturalHeight;
  debugPrint(
    '[Buntzauber Import][web preprocess] source: ${sourceWidth}x$sourceHeight, bytes=${sourceBytes.length}',
  );
  final longestSide = sourceWidth > sourceHeight ? sourceWidth : sourceHeight;
  if (sourceWidth <= 0 || sourceHeight <= 0) {
    onTiming?.call('browser resize image', Duration.zero);
    return PlatformPreprocessedImage(sourceBytes: sourceBytes);
  }

  var targetWidth = sourceWidth;
  var targetHeight = sourceHeight;
  if (maxDimension > 0 && longestSide > maxDimension) {
    final scale = maxDimension / longestSide;
    targetWidth = (sourceWidth * scale).round().clamp(1, sourceWidth);
    targetHeight = (sourceHeight * scale).round().clamp(1, sourceHeight);
  }

  if (targetWidth == sourceWidth && targetHeight == sourceHeight) {
    onTiming?.call('browser resize image', Duration.zero);
  }

  final canvas = html.CanvasElement(
    width: targetWidth,
    height: targetHeight,
  );
  final context = canvas.context2D;
  context.imageSmoothingEnabled = true;
  final drawStopwatch = Stopwatch()..start();
  context.drawImageScaled(
    image,
    0,
    0,
    targetWidth.toDouble(),
    targetHeight.toDouble(),
  );
  drawStopwatch.stop();
  if (targetWidth != sourceWidth || targetHeight != sourceHeight) {
    onTiming?.call('browser resize image', drawStopwatch.elapsed);
  }

  final rasterStopwatch = Stopwatch()..start();
  final imageData = context.getImageData(0, 0, targetWidth, targetHeight);
  final rgbaBytes = imageData.data;
  final preparedImage = img.Image.fromBytes(
    width: targetWidth,
    height: targetHeight,
    bytes: rgbaBytes.buffer,
    bytesOffset: rgbaBytes.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  rasterStopwatch.stop();
  onTiming?.call('browser extract pixels', rasterStopwatch.elapsed);
  debugPrint(
    '[Buntzauber Import][web preprocess] prepared: ${targetWidth}x$targetHeight, rgba=${rgbaBytes.lengthInBytes}',
  );
  return PlatformPreprocessedImage(decodedImage: preparedImage);
}
