import 'dart:ui';

class ColoringPageData {
  const ColoringPageData({
    required this.id,
    required this.title,
    required this.svgAsset,
    required this.overlayAsset,
    required this.viewBox,
    required this.regions,
    required this.outlinePaths,
  });

  final String id;
  final String title;
  final String svgAsset;
  final String? overlayAsset;
  final Rect viewBox;
  final List<RegionData> regions;
  final List<Path> outlinePaths;
}

class RegionData {
  const RegionData({
    required this.id,
    required this.path,
  });

  final String id;
  final Path path;
}
