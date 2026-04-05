import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:buntzauber/core/import/lineart_to_svg_converter.dart';
import 'package:image/image.dart' as img;

class LineArtGalleryImportRequest {
  const LineArtGalleryImportRequest({
    required this.inputPath,
    required this.id,
    required this.title,
    required this.outputSvgPath,
    required this.outputOverlayPath,
    required this.manifestPath,
    required this.converterConfig,
    this.scaleFactor = 1.0,
  });

  final String inputPath;
  final String id;
  final String title;
  final String outputSvgPath;
  final String outputOverlayPath;
  final String manifestPath;
  final LineArtToSvgConfig converterConfig;
  final double scaleFactor;
}

class LineArtGalleryImportResult {
  const LineArtGalleryImportResult({
    required this.inputPath,
    required this.outputSvgPath,
    required this.outputOverlayPath,
    required this.regionCount,
    required this.replacedExistingEntry,
    required this.manifestId,
  });

  final String inputPath;
  final String outputSvgPath;
  final String outputOverlayPath;
  final int regionCount;
  final bool replacedExistingEntry;
  final String manifestId;
}

Future<LineArtGalleryImportResult> importLineArtPngIntoGallery(
  LineArtGalleryImportRequest request,
) async {
  if (request.scaleFactor <= 0) {
    throw const FormatException('Scale factor must be greater than 0.');
  }

  final inputFile = File(request.inputPath);
  if (!await inputFile.exists()) {
    throw FileSystemException('Input file not found', request.inputPath);
  }

  if (!request.inputPath.startsWith('assets/')) {
    throw const FormatException(
      'The input PNG must live under assets/ so Flutter can bundle it directly.',
    );
  }

  if (request.outputSvgPath == request.inputPath) {
    throw const FormatException('Output SVG path must differ from input PNG path.');
  }

  final bytes = await inputFile.readAsBytes();
  final processedBytes = _scaleImageBytes(bytes, scaleFactor: request.scaleFactor);
  final result = convertLineArtPng(
    processedBytes,
    config: request.converterConfig,
  );

  final outputFile = File(request.outputSvgPath);
  await outputFile.parent.create(recursive: true);
  await outputFile.writeAsString(result.svg);

  final overlayBytes = createTransparentLineArtOverlayPng(
    processedBytes,
    alphaThreshold: request.converterConfig.alphaThreshold,
    threshold: request.converterConfig.threshold,
    autoCropToInk: request.converterConfig.autoCropToInk,
    cropPadding: request.converterConfig.cropPadding,
  );
  final overlayFile = File(request.outputOverlayPath);
  await overlayFile.parent.create(recursive: true);
  await overlayFile.writeAsBytes(overlayBytes);

  final manifestResult = await upsertColoringPageManifestEntry(
    manifestPath: request.manifestPath,
    id: request.id,
    title: request.title,
    svgAsset: request.outputSvgPath,
    overlayAsset: request.outputOverlayPath,
  );

  return LineArtGalleryImportResult(
    inputPath: request.inputPath,
    outputSvgPath: request.outputSvgPath,
    outputOverlayPath: request.outputOverlayPath,
    regionCount: result.regionCount,
    replacedExistingEntry: manifestResult.replaced,
    manifestId: manifestResult.effectiveId,
  );
}

Uint8List _scaleImageBytes(
  Uint8List bytes, {
  required double scaleFactor,
}) {
  if (scaleFactor == 1.0) {
    return bytes;
  }

  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Could not decode input image.');
  }

  final int targetWidth =
      (decoded.width * scaleFactor).round().clamp(1, 1 << 30);
  final int targetHeight =
      (decoded.height * scaleFactor).round().clamp(1, 1 << 30);
  final scaled = img.copyResize(
    decoded,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.linear,
  );
  return Uint8List.fromList(img.encodePng(scaled));
}

class ManifestUpsertResult {
  const ManifestUpsertResult({
    required this.replaced,
    required this.effectiveId,
  });

  final bool replaced;
  final String effectiveId;
}

Future<ManifestUpsertResult> upsertColoringPageManifestEntry({
  required String manifestPath,
  required String id,
  required String title,
  required String svgAsset,
  String? overlayAsset,
}) async {
  final manifestFile = File(manifestPath);
  final manifest = jsonDecode(await manifestFile.readAsString()) as List<dynamic>;
  var targetIndex = -1;
  String effectiveId = id;
  var replaced = false;

  for (var index = 0; index < manifest.length; index++) {
    final item = manifest[index];
    if (item is! Map) {
      continue;
    }

    final itemSvgAsset = item['svgAsset'];
    final itemOverlayAsset = item['overlayAsset'];
    final sameAsset = itemSvgAsset == svgAsset ||
        (overlayAsset != null && itemOverlayAsset == overlayAsset);
    if (sameAsset) {
      targetIndex = index;
      effectiveId = (item['id'] as String?) ?? id;
      replaced = true;
      break;
    }
  }

  if (targetIndex == -1) {
    for (var index = 0; index < manifest.length; index++) {
      final item = manifest[index];
      if (item is Map<String, dynamic> && item['id'] == id) {
        targetIndex = index;
        effectiveId = id;
        replaced = true;
        break;
      }
      if (item is Map && item['id'] == id) {
        targetIndex = index;
        effectiveId = id;
        replaced = true;
        break;
      }
    }
  }

  final entry = <String, dynamic>{
    'id': effectiveId,
    'title': title,
    'svgAsset': svgAsset,
    if (overlayAsset != null) 'overlayAsset': overlayAsset,
  };

  final dedupedManifest = <dynamic>[];
  var inserted = false;
  for (var index = 0; index < manifest.length; index++) {
    final item = manifest[index];
    if (item is Map) {
      final itemId = item['id'];
      final itemSvgAsset = item['svgAsset'];
      final itemOverlayAsset = item['overlayAsset'];
      final duplicate = itemId == effectiveId ||
          itemId == id ||
          itemSvgAsset == svgAsset ||
          (overlayAsset != null && itemOverlayAsset == overlayAsset);
      if (duplicate) {
        if (!inserted && index == targetIndex) {
          dedupedManifest.add(entry);
          inserted = true;
        }
        continue;
      }
    }
    dedupedManifest.add(item);
  }

  if (!inserted) {
    dedupedManifest.add(entry);
  }

  const encoder = JsonEncoder.withIndent('  ');
  await manifestFile.writeAsString('${encoder.convert(dedupedManifest)}\n');
  return ManifestUpsertResult(
    replaced: replaced,
    effectiveId: effectiveId,
  );
}

String deriveImportIdFromFilename(String filePath) {
  final fileName = filePath.split(Platform.pathSeparator).last;
  final baseName = fileName.replaceFirst(RegExp(r'\.[^.]+$'), '');
  final normalized = baseName
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  if (normalized.isEmpty) {
    throw FormatException('Could not derive a valid id from "$fileName".');
  }

  return normalized;
}

String deriveImportTitleFromFilename(String filePath) {
  final fileName = filePath.split(Platform.pathSeparator).last;
  final baseName = fileName.replaceFirst(RegExp(r'\.[^.]+$'), '');
  return baseName
      .split(RegExp(r'[_\-]+'))
      .where((part) => part.isNotEmpty)
      .map(
        (part) => part[0].toUpperCase() + part.substring(1).toLowerCase(),
      )
      .join(' ');
}
