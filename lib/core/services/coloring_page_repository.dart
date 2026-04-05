import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_drawing/path_drawing.dart';
import 'package:xml/xml.dart';

import '../import/lineart_to_svg_converter.dart';
import '../import/platform_image_preprocessor.dart';
import '../models/coloring_page_data.dart';
import '../models/imported_coloring_page_record.dart';

class ColoringPageRepository {
  static const int importedPageMaxDimension = 1800;
  static const int importedPageBrowserPreprocessMaxDimension =
      importedPageMaxDimension;
  static const LineArtToSvgConfig importedPageConfig = LineArtToSvgConfig(
    threshold: 210,
    alphaThreshold: 16,
    outlineGrow: 2,
    gapBridgeDistance: 0,
    borderSnapDistance: 0,
    canvasInset: 2,
    minRegionPixels: 200,
    simplifyTolerance: 0.75,
    borderRegionMode: BorderRegionMode.keep,
  );

  Future<List<ColoringPageData>> loadPages() async {
    final manifestText =
        await rootBundle.loadString('assets/data/coloring_pages.json');
    final manifestList = jsonDecode(manifestText) as List<dynamic>;

    final pages = <ColoringPageData>[];

    for (final rawEntry in manifestList) {
      final entry =
          Map<String, dynamic>.from(rawEntry as Map<dynamic, dynamic>);
      pages.add(
        await _parsePage(
          id: entry['id'] as String,
          title: entry['title'] as String,
          svgAsset: entry['svgAsset'] as String,
          overlayAsset: entry['overlayAsset'] as String?,
        ),
      );
    }

    return pages;
  }

  Future<List<ColoringPageData>> buildImportedPages(
    List<ImportedColoringPageRecord> records,
  ) async {
    final pages = <ColoringPageData>[];

    for (final record in records) {
      try {
        pages.add(
          await createImportedPage(
            id: record.id,
            title: record.title,
            sourceImageBytes: base64Decode(record.normalizedImageBase64),
            normalizeInput: false,
          ),
        );
      } on Object {
        continue;
      }
    }

    return pages;
  }

  Future<ImportedColoringPageBuildResult> createImportedPageFromSource({
    required String id,
    required String title,
    required Uint8List sourceImageBytes,
    LineArtTimingCallback? onTiming,
  }) async {
    final totalStopwatch = Stopwatch()..start();
    try {
      final platformPrepared = await preprocessImportImageForPlatform(
        sourceImageBytes,
        maxDimension: importedPageBrowserPreprocessMaxDimension,
        onTiming: onTiming,
      );
      final preparedImage = platformPrepared.decodedImage != null
          ? prepareLineArtSourceImageFromImage(
              platformPrepared.decodedImage!,
              maxDimension: importedPageMaxDimension,
              onTiming: onTiming,
            )
          : prepareLineArtSourceImage(
              platformPrepared.sourceBytes!,
              maxDimension: importedPageMaxDimension,
              onTiming: onTiming,
            );
      await Future<void>.delayed(Duration.zero);
      final normalizedImage = normalizeLineArtImage(
        preparedImage,
        threshold: importedPageConfig.threshold,
        alphaThreshold: importedPageConfig.alphaThreshold,
        onTiming: onTiming,
      );
      final normalizedEncodeStopwatch = Stopwatch()..start();
      final normalizedImageBytes = Uint8List.fromList(
        img.encodePng(normalizedImage),
      );
      normalizedEncodeStopwatch.stop();
      onTiming?.call(
          'encode normalized png', normalizedEncodeStopwatch.elapsed);

      await Future<void>.delayed(Duration.zero);
      final page = await createImportedPageFromImage(
        id: id,
        title: title,
        normalizedImage: normalizedImage,
        onTiming: onTiming,
      );
      totalStopwatch.stop();
      onTiming?.call('total import pipeline', totalStopwatch.elapsed);

      return ImportedColoringPageBuildResult(
        page: page,
        normalizedImageBytes: normalizedImageBytes,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[Buntzauber Import][fallback] web preprocess path failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<ColoringPageData> createImportedPage({
    required String id,
    required String title,
    required Uint8List sourceImageBytes,
    bool normalizeInput = true,
  }) async {
    final preparedImage = normalizeInput
        ? normalizeLineArtImage(
            prepareLineArtSourceImage(
              sourceImageBytes,
              maxDimension: importedPageMaxDimension,
            ),
            threshold: importedPageConfig.threshold,
            alphaThreshold: importedPageConfig.alphaThreshold,
          )
        : prepareLineArtSourceImage(
            sourceImageBytes,
            maxDimension: importedPageMaxDimension,
          );

    return createImportedPageFromImage(
      id: id,
      title: title,
      normalizedImage: preparedImage,
    );
  }

  Future<ColoringPageData> createImportedPageFromImage({
    required String id,
    required String title,
    required img.Image normalizedImage,
    LineArtTimingCallback? onTiming,
  }) async {
    final croppedImage = cropLineArtImage(
      normalizedImage,
      threshold: importedPageConfig.threshold,
      alphaThreshold: importedPageConfig.alphaThreshold,
      cropPadding: importedPageConfig.cropPadding,
      onTiming: onTiming,
      label: 'crop shared bounds',
    );
    final uncroppedConfig = importedPageConfig.copyWith(autoCropToInk: false);

    await Future<void>.delayed(Duration.zero);
    final svgResult = convertLineArtImage(
      croppedImage,
      config: uncroppedConfig,
      onTiming: onTiming,
    );
    await Future<void>.delayed(Duration.zero);
    final overlayEncodeStopwatch = Stopwatch()..start();
    final overlayBytes = Uint8List.fromList(
      img.encodePng(
        createTransparentLineArtOverlayImage(
          croppedImage,
          threshold: uncroppedConfig.threshold,
          alphaThreshold: uncroppedConfig.alphaThreshold,
          autoCropToInk: false,
        ),
      ),
    );
    overlayEncodeStopwatch.stop();
    onTiming?.call('encode overlay png', overlayEncodeStopwatch.elapsed);

    await Future<void>.delayed(Duration.zero);
    final parseStopwatch = Stopwatch()..start();
    final page = await _parsePage(
      id: id,
      title: title,
      svgText: svgResult.svg,
      overlayBytes: overlayBytes,
      isImported: true,
      sourceLabel: 'imported image "$title"',
    );
    parseStopwatch.stop();
    onTiming?.call('parse generated svg', parseStopwatch.elapsed);
    return page;
  }

  Future<ColoringPageData> _parsePage({
    required String id,
    required String title,
    String? svgAsset,
    String? svgText,
    String? overlayAsset,
    Uint8List? overlayBytes,
    bool isImported = false,
    String? sourceLabel,
  }) async {
    final resolvedSvgText = svgText ?? await rootBundle.loadString(svgAsset!);
    final document = XmlDocument.parse(resolvedSvgText);
    final svg = document.rootElement;
    final assetOrLabel = sourceLabel ?? svgAsset ?? id;
    final viewBox = _parseViewBox(svg.getAttribute('viewBox'));
    final regionGroup = _findSemanticGroup(svg, 'regions');
    final outlineGroup = _findSemanticGroup(svg, 'outlines');
    final hasGroupedSchema = regionGroup != null;
    final hasExplicitRoles = svg.descendants.whereType<XmlElement>().any(
          (element) => _resolveExplicitRole(element) != _SvgElementRole.ignored,
        );

    final regions = <RegionData>[];
    final outlinePaths = <Path>[];
    final seenRegionIds = <String>{};

    if (hasGroupedSchema) {
      _collectRegions(
        group: regionGroup,
        svgAsset: assetOrLabel,
        regions: regions,
        seenRegionIds: seenRegionIds,
      );

      if (outlineGroup != null) {
        _collectOutlines(
          group: outlineGroup,
          outlinePaths: outlinePaths,
        );
      }
    } else {
      for (final node in svg.descendants) {
        if (node is! XmlElement) {
          continue;
        }

        final role = hasExplicitRoles
            ? _resolveExplicitRole(node)
            : _inferRoleFromStyle(node);
        if (role == _SvgElementRole.ignored) {
          continue;
        }

        final path = _parseShapePath(node);
        if (path == null) {
          continue;
        }

        if (role == _SvgElementRole.region) {
          final regionId = node.getAttribute('id');
          if (regionId == null || regionId.trim().isEmpty) {
            throw StateError(
              'Region element without id found in $assetOrLabel. '
              'Every region needs an id.',
            );
          }
          if (!seenRegionIds.add(regionId)) {
            throw StateError(
              'Duplicate region id "$regionId" found in $assetOrLabel.',
            );
          }
          regions.add(
            RegionData(
              id: regionId,
              path: path,
            ),
          );
        } else if (role == _SvgElementRole.outline) {
          outlinePaths.add(path);
        }
      }
    }

    if (regions.isEmpty) {
      throw StateError(
        hasGroupedSchema
            ? 'No region shapes found inside the "regions" group in $assetOrLabel.'
            : 'No region shapes found in $assetOrLabel. '
                'Use a Buntzauber SVG with a "regions" group or '
                'provide white-filled fallback regions.',
      );
    }

    return ColoringPageData(
      id: id,
      title: title,
      svgAsset: svgAsset,
      svgText: resolvedSvgText,
      overlayAsset: overlayAsset,
      overlayBytes: overlayBytes,
      viewBox: viewBox,
      regions: regions,
      outlinePaths: outlinePaths,
      isImported: isImported,
    );
  }

  void _collectRegions({
    required XmlElement group,
    required String svgAsset,
    required List<RegionData> regions,
    required Set<String> seenRegionIds,
  }) {
    for (final element in group.descendants.whereType<XmlElement>()) {
      final path = _parseShapePath(element);
      if (path == null) {
        continue;
      }

      final regionId = element.getAttribute('id');
      if (regionId == null || regionId.trim().isEmpty) {
        throw StateError(
          'Region element without id found in the "regions" group of $svgAsset.',
        );
      }
      if (!seenRegionIds.add(regionId)) {
        throw StateError('Duplicate region id "$regionId" found in $svgAsset.');
      }

      regions.add(
        RegionData(
          id: regionId,
          path: path,
        ),
      );
    }
  }

  void _collectOutlines({
    required XmlElement group,
    required List<Path> outlinePaths,
  }) {
    for (final element in group.descendants.whereType<XmlElement>()) {
      final path = _parseShapePath(element);
      if (path != null) {
        outlinePaths.add(path);
      }
    }
  }

  Path? _parseShapePath(XmlElement element) {
    switch (element.name.local) {
      case 'path':
        final pathData = element.getAttribute('d');
        if (pathData == null || pathData.trim().isEmpty) {
          return null;
        }
        return parseSvgPathData(pathData);
      case 'rect':
        return _parseRect(element);
      case 'circle':
        return _parseCircle(element);
      case 'ellipse':
        return _parseEllipse(element);
      case 'polygon':
        return _parsePointsShape(element, closePath: true);
      case 'polyline':
        return _parsePointsShape(element, closePath: false);
      case 'line':
        return _parseLine(element);
      default:
        return null;
    }
  }

  Path _parseRect(XmlElement element) {
    final x = _parseDouble(element.getAttribute('x'));
    final y = _parseDouble(element.getAttribute('y'));
    final width = _parseRequiredDouble(element.getAttribute('width'));
    final height = _parseRequiredDouble(element.getAttribute('height'));
    final rx = _parseDouble(element.getAttribute('rx'));
    final ry = _parseDouble(element.getAttribute('ry'));
    final rect = Rect.fromLTWH(x, y, width, height);

    if (rx > 0 || ry > 0) {
      return Path()..addRRect(RRect.fromRectXY(rect, rx, ry));
    }

    return Path()..addRect(rect);
  }

  Path _parseCircle(XmlElement element) {
    final cx = _parseRequiredDouble(element.getAttribute('cx'));
    final cy = _parseRequiredDouble(element.getAttribute('cy'));
    final radius = _parseRequiredDouble(element.getAttribute('r'));

    return Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(cx, cy),
          radius: radius,
        ),
      );
  }

  Path _parseEllipse(XmlElement element) {
    final cx = _parseRequiredDouble(element.getAttribute('cx'));
    final cy = _parseRequiredDouble(element.getAttribute('cy'));
    final rx = _parseRequiredDouble(element.getAttribute('rx'));
    final ry = _parseRequiredDouble(element.getAttribute('ry'));

    return Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: rx * 2,
          height: ry * 2,
        ),
      );
  }

  Path? _parsePointsShape(
    XmlElement element, {
    required bool closePath,
  }) {
    final pointsAttribute = element.getAttribute('points');
    if (pointsAttribute == null || pointsAttribute.trim().isEmpty) {
      return null;
    }

    final values = pointsAttribute
        .trim()
        .split(RegExp(r'[\s,]+'))
        .where((value) => value.isNotEmpty)
        .map(_parseRequiredDouble)
        .toList();

    if (values.length < 4 || values.length.isOdd) {
      throw FormatException(
        'Invalid points attribute on <${element.name.local}>: $pointsAttribute',
      );
    }

    final path = Path()..moveTo(values[0], values[1]);
    for (var index = 2; index < values.length; index += 2) {
      path.lineTo(values[index], values[index + 1]);
    }

    if (closePath) {
      path.close();
    }

    return path;
  }

  Path _parseLine(XmlElement element) {
    final x1 = _parseRequiredDouble(element.getAttribute('x1'));
    final y1 = _parseRequiredDouble(element.getAttribute('y1'));
    final x2 = _parseRequiredDouble(element.getAttribute('x2'));
    final y2 = _parseRequiredDouble(element.getAttribute('y2'));

    return Path()
      ..moveTo(x1, y1)
      ..lineTo(x2, y2);
  }

  Rect _parseViewBox(String? rawViewBox) {
    if (rawViewBox == null || rawViewBox.trim().isEmpty) {
      throw const FormatException('SVG viewBox missing.');
    }

    final values =
        rawViewBox.trim().split(RegExp(r'[\s,]+')).map(double.parse).toList();

    if (values.length != 4) {
      throw FormatException('Invalid SVG viewBox: $rawViewBox');
    }

    return Rect.fromLTWH(values[0], values[1], values[2], values[3]);
  }

  double _parseDouble(String? rawValue, {double fallback = 0}) {
    if (rawValue == null || rawValue.trim().isEmpty) {
      return fallback;
    }

    final normalized = rawValue.trim().replaceFirst(RegExp(r'[a-zA-Z%]+$'), '');
    return double.parse(normalized);
  }

  double _parseRequiredDouble(String? rawValue) {
    if (rawValue == null || rawValue.trim().isEmpty) {
      throw const FormatException('Missing numeric SVG attribute.');
    }

    return _parseDouble(rawValue);
  }

  XmlElement? _findSemanticGroup(XmlElement svg, String name) {
    for (final element in svg.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'g') {
        continue;
      }

      final groupId = element.getAttribute('id')?.trim().toLowerCase();
      final role =
          element.getAttribute('data-buntzauber')?.trim().toLowerCase();
      if (groupId == name || role == name) {
        return element;
      }
    }

    return null;
  }

  _SvgElementRole _resolveExplicitRole(XmlElement element) {
    final explicitRole = element.getAttribute('data-buntzauber') ??
        element.getAttribute('data-role');
    if (explicitRole == 'region') {
      return _SvgElementRole.region;
    }
    if (explicitRole == 'outline') {
      return _SvgElementRole.outline;
    }

    final classes = element.getAttribute('class') ?? '';
    if (classes.split(' ').contains('region')) {
      return _SvgElementRole.region;
    }
    if (classes.split(' ').contains('outline')) {
      return _SvgElementRole.outline;
    }

    final elementId = element.getAttribute('id') ?? '';
    if (elementId.startsWith('region-')) {
      return _SvgElementRole.region;
    }
    if (elementId.startsWith('outline-')) {
      return _SvgElementRole.outline;
    }

    return _SvgElementRole.ignored;
  }

  _SvgElementRole _inferRoleFromStyle(XmlElement element) {
    if (!_isSupportedShape(element)) {
      return _SvgElementRole.ignored;
    }

    final fill = _normalizedFill(element);
    if (fill == null || fill == 'none') {
      return _SvgElementRole.outline;
    }

    if (_isWhiteFill(fill)) {
      return _SvgElementRole.region;
    }

    return _SvgElementRole.outline;
  }

  bool _isSupportedShape(XmlElement element) {
    switch (element.name.local) {
      case 'path':
      case 'rect':
      case 'circle':
      case 'ellipse':
      case 'polygon':
      case 'polyline':
      case 'line':
        return true;
      default:
        return false;
    }
  }

  String? _normalizedFill(XmlElement element) {
    final fill =
        element.getAttribute('fill') ?? _extractStyleProperty(element, 'fill');
    return fill?.trim().toLowerCase();
  }

  String? _extractStyleProperty(XmlElement element, String propertyName) {
    final style = element.getAttribute('style');
    if (style == null || style.trim().isEmpty) {
      return null;
    }

    for (final declaration in style.split(';')) {
      final parts = declaration.split(':');
      if (parts.length != 2) {
        continue;
      }

      if (parts[0].trim().toLowerCase() == propertyName.toLowerCase()) {
        return parts[1].trim();
      }
    }

    return null;
  }

  bool _isWhiteFill(String fill) {
    return fill == '#fff' ||
        fill == '#ffffff' ||
        fill == 'white' ||
        fill == 'rgb(255,255,255)' ||
        fill == 'rgb(255, 255, 255)' ||
        fill == 'rgba(255,255,255,1)' ||
        fill == 'rgba(255, 255, 255, 1)';
  }
}

class ImportedColoringPageBuildResult {
  const ImportedColoringPageBuildResult({
    required this.page,
    required this.normalizedImageBytes,
  });

  final ColoringPageData page;
  final Uint8List normalizedImageBytes;
}

enum _SvgElementRole {
  region,
  outline,
  ignored,
}
