import 'dart:typed_data';
import 'dart:ui';

class ColoringPageData {
  const ColoringPageData({
    required this.id,
    required this.title,
    this.svgAsset,
    this.svgText,
    this.overlayAsset,
    this.overlayBytes,
    required this.viewBox,
    required this.regions,
    required this.outlinePaths,
    this.isImported = false,
  });

  final String id;
  final String title;
  final String? svgAsset;
  final String? svgText;
  final String? overlayAsset;
  final Uint8List? overlayBytes;
  final Rect viewBox;
  final List<RegionData> regions;
  final List<Path> outlinePaths;
  final bool isImported;
}

class RegionData {
  const RegionData({
    required this.id,
    required this.path,
  });

  final String id;
  final Path path;
}
