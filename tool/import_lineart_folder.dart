import 'dart:io';

import 'package:buntzauber/core/import/lineart_gallery_importer.dart';
import 'package:buntzauber/core/import/lineart_to_svg_converter.dart';

void main(List<String> args) async {
  late final _FolderImportConfig config;
  try {
    config = _FolderImportConfig.parse(args);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln('');
    stderr.writeln(_FolderImportConfig.helpText);
    exitCode = 64;
    return;
  }

  if (config.showHelp) {
    stdout.writeln(_FolderImportConfig.helpText);
    return;
  }

  final importDir = Directory(config.importDir);
  if (!await importDir.exists()) {
    stderr.writeln('Import directory not found: ${config.importDir}');
    exitCode = 2;
    return;
  }

  final pngFiles = await importDir
      .list()
      .where((entity) => entity is File)
      .cast<File>()
      .where(
        (file) => file.path.toLowerCase().endsWith('.png'),
      )
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  if (pngFiles.isEmpty) {
    stdout.writeln('No PNG files found in ${config.importDir}.');
    return;
  }

  stdout.writeln(
    'Found ${pngFiles.length} PNG file${pngFiles.length == 1 ? '' : 's'} in ${config.importDir}.',
  );
  if (config.scaleFactor != 1.0) {
    stdout.writeln('Scaling source PNGs by factor ${config.scaleFactor}.');
  }

  var importedCount = 0;
  for (final file in pngFiles) {
    final id = deriveImportIdFromFilename(file.path);
    final title = deriveImportTitleFromFilename(file.path);
    final outputSvgPath = '${config.outputDir}/${id}_regions.svg';
    final outputOverlayPath = '${config.outputDir}/${id}_overlay.png';

    final result = await importLineArtPngIntoGallery(
      LineArtGalleryImportRequest(
        inputPath: file.path,
        id: id,
        title: title,
        outputSvgPath: outputSvgPath,
        outputOverlayPath: outputOverlayPath,
        manifestPath: config.manifestPath,
        scaleFactor: config.scaleFactor,
        converterConfig: LineArtToSvgConfig(
          threshold: config.threshold,
          alphaThreshold: config.alphaThreshold,
          outlineGrow: config.outlineGrow,
          gapBridgeDistance: config.gapBridgeDistance,
          borderSnapDistance: config.borderSnapDistance,
          canvasInset: config.canvasInset,
          minRegionPixels: config.minRegionPixels,
          simplifyTolerance: config.simplifyTolerance,
          borderRegionMode: config.borderRegionMode,
        ),
      ),
    );

    importedCount += 1;
    stdout.writeln('');
    stdout.writeln('Imported ${file.path}');
    stdout.writeln('  id: ${result.manifestId}');
    if (result.manifestId != id) {
      stdout.writeln('  derived-id: $id');
    }
    stdout.writeln('  title: $title');
    stdout.writeln('  svg: $outputSvgPath');
    stdout.writeln('  overlay: $outputOverlayPath');
    stdout.writeln('  regions: ${result.regionCount}');
    stdout.writeln(
      result.replacedExistingEntry
          ? '  manifest: updated'
          : '  manifest: added',
    );
  }

  stdout.writeln('');
  stdout.writeln(
    'Finished. Imported $importedCount PNG file${importedCount == 1 ? '' : 's'}.',
  );
}

class _FolderImportConfig {
  const _FolderImportConfig({
    required this.showHelp,
    required this.importDir,
    required this.outputDir,
    required this.manifestPath,
    required this.scaleFactor,
    required this.threshold,
    required this.alphaThreshold,
    required this.outlineGrow,
    required this.gapBridgeDistance,
    required this.borderSnapDistance,
    required this.canvasInset,
    required this.minRegionPixels,
    required this.simplifyTolerance,
    required this.borderRegionMode,
  });

  static const String helpText = '''
Import all line-art PNGs from a folder into the Buntzauber gallery

Usage:
  dart run tool/import_lineart_folder.dart [options]

Options:
  --import-dir <path>         Input folder. Default: assets/import
  --output-dir <path>         Generated assets folder. Default: assets/images
  --manifest <path>           Manifest file. Default: assets/data/coloring_pages.json
  --scale-factor <double>     Scale PNG before region/overlay generation. Default: 1.0
  --threshold <0-255>         Darker pixels count as outline. Default: 210
  --alpha-threshold <0-255>   Minimum alpha to treat a pixel as visible. Default: 16
  --outline-grow <px>         Grow outline pixels to close AA gaps. Default: 2
  --gap-bridge <px>           Close narrow open gaps in the line art. Default: 0
  --border-snap <px>          Snap long, near-horizontal side contours to the image border. Default: 0
  --canvas-inset <px>         Keep this many pixels around the canvas unfillable. Default: 2
  --min-region-pixels <n>     Ignore tiny regions below this size. Default: 200
  --simplify <double>         Path simplification tolerance. Default: 1.0
  --border-regions <mode>     keep | discard | discard-largest. Default: keep
  --help                      Show this help

Notes:
  - File names become gallery ids and titles.
  - Example: assets/import/kinder_mit_katze.png -> id "kinder_mit_katze", title "Kinder Mit Katze"
''';

  final bool showHelp;
  final String importDir;
  final String outputDir;
  final String manifestPath;
  final double scaleFactor;
  final int threshold;
  final int alphaThreshold;
  final int outlineGrow;
  final int gapBridgeDistance;
  final int borderSnapDistance;
  final int canvasInset;
  final int minRegionPixels;
  final double simplifyTolerance;
  final BorderRegionMode borderRegionMode;

  static _FolderImportConfig parse(List<String> args) {
    if (args.contains('--help')) {
      return const _FolderImportConfig(
        showHelp: true,
        importDir: 'assets/import',
        outputDir: 'assets/images',
        manifestPath: 'assets/data/coloring_pages.json',
        scaleFactor: 1.0,
        threshold: 210,
        alphaThreshold: 16,
        outlineGrow: 2,
        gapBridgeDistance: 0,
        borderSnapDistance: 0,
        canvasInset: 2,
        minRegionPixels: 200,
        simplifyTolerance: 1.0,
        borderRegionMode: BorderRegionMode.keep,
      );
    }

    var importDir = 'assets/import';
    var outputDir = 'assets/images';
    var manifestPath = 'assets/data/coloring_pages.json';
    var scaleFactor = 1.0;
    var threshold = 210;
    var alphaThreshold = 16;
    var outlineGrow = 2;
    var gapBridgeDistance = 0;
    var borderSnapDistance = 0;
    var canvasInset = 2;
    var minRegionPixels = 200;
    var simplifyTolerance = 1.0;
    var borderRegionMode = BorderRegionMode.keep;

    for (var index = 0; index < args.length; index++) {
      final arg = args[index];
      if (!arg.startsWith('--')) {
        throw FormatException('Unexpected argument: $arg');
      }

      String nextValue() {
        if (index + 1 >= args.length) {
          throw FormatException('Missing value for $arg');
        }
        index += 1;
        return args[index];
      }

      switch (arg) {
        case '--import-dir':
          importDir = nextValue();
        case '--output-dir':
          outputDir = nextValue();
        case '--manifest':
          manifestPath = nextValue();
        case '--scale-factor':
          scaleFactor = double.parse(nextValue());
        case '--threshold':
          threshold = int.parse(nextValue());
        case '--alpha-threshold':
          alphaThreshold = int.parse(nextValue());
        case '--outline-grow':
          outlineGrow = int.parse(nextValue());
        case '--gap-bridge':
          gapBridgeDistance = int.parse(nextValue());
        case '--border-snap':
          borderSnapDistance = int.parse(nextValue());
        case '--canvas-inset':
          canvasInset = int.parse(nextValue());
        case '--min-region-pixels':
          minRegionPixels = int.parse(nextValue());
        case '--simplify':
          simplifyTolerance = double.parse(nextValue());
        case '--border-regions':
          borderRegionMode = switch (nextValue()) {
            'keep' => BorderRegionMode.keep,
            'discard' => BorderRegionMode.discardAll,
            'discard-largest' => BorderRegionMode.discardLargest,
            final value => throw FormatException(
                'Unknown border region mode: $value',
              ),
          };
        default:
          throw FormatException('Unknown option: $arg');
      }
    }

    return _FolderImportConfig(
      showHelp: false,
      importDir: importDir,
      outputDir: outputDir,
      manifestPath: manifestPath,
      scaleFactor: switch (scaleFactor) {
        <= 0 => throw const FormatException(
            'Scale factor must be greater than 0.',
          ),
        _ => scaleFactor,
      },
      threshold: threshold.clamp(0, 255),
      alphaThreshold: alphaThreshold.clamp(0, 255),
      outlineGrow: outlineGrow < 0 ? 0 : outlineGrow,
      gapBridgeDistance: gapBridgeDistance < 0 ? 0 : gapBridgeDistance,
      borderSnapDistance: borderSnapDistance < 0 ? 0 : borderSnapDistance,
      canvasInset: canvasInset < 0 ? 0 : canvasInset,
      minRegionPixels: minRegionPixels < 1 ? 1 : minRegionPixels,
      simplifyTolerance: simplifyTolerance < 0 ? 0 : simplifyTolerance,
      borderRegionMode: borderRegionMode,
    );
  }
}
