import 'dart:typed_data';

import 'lineart_to_svg_converter.dart';
import 'platform_preprocessed_image.dart';
import 'platform_image_preprocessor_stub.dart'
    if (dart.library.html) 'platform_image_preprocessor_web.dart' as impl;

Future<PlatformPreprocessedImage> preprocessImportImageForPlatform(
  Uint8List sourceBytes, {
  required int maxDimension,
  LineArtTimingCallback? onTiming,
}) {
  return impl.preprocessImportImageForPlatform(
    sourceBytes,
    maxDimension: maxDimension,
    onTiming: onTiming,
  );
}
