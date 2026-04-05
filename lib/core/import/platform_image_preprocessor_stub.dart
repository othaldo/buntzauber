import 'dart:typed_data';

import 'lineart_to_svg_converter.dart';
import 'platform_preprocessed_image.dart';

Future<PlatformPreprocessedImage> preprocessImportImageForPlatform(
  Uint8List sourceBytes, {
  required int maxDimension,
  LineArtTimingCallback? onTiming,
}) async {
  return PlatformPreprocessedImage(sourceBytes: sourceBytes);
}
