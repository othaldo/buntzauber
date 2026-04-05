import 'dart:typed_data';

import 'package:image/image.dart' as img;

class PlatformPreprocessedImage {
  const PlatformPreprocessedImage({
    this.sourceBytes,
    this.decodedImage,
  });

  final Uint8List? sourceBytes;
  final img.Image? decodedImage;
}
