import 'dart:io';

import 'package:buntzauber/core/import/lineart_gallery_importer.dart';
import 'package:buntzauber/core/import/lineart_to_svg_converter.dart';

void main(List<String> args) async {
  late final _ImportConfig config;
  try {
    config = _ImportConfig.parse(args);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln('');
    stderr.writeln(_ImportConfig.helpText);
    exitCode = 64;
    return;
  }

  if (config.showHelp) {
    stdout.writeln(_ImportConfig.helpText);
    return;
  }

  final inputFile = File(config.inputPath!);
  if (!await inputFile.exists()) {
    stderr.writeln('Input file not found: ${config.inputPath}');
    exitCode = 2;
    return;
  }

  if (!config.inputPath!.startsWith('assets/')) {
    stderr.writeln(
      'The input PNG must live under assets/ so Flutter can bundle it directly.',
    );
    exitCode = 2;
    return;
  }

  final outputSvgPath = config.outputSvgPath ??
      config.inputPath!.replaceFirst(
        RegExp(r'\.png$', caseSensitive: false),
        '_regions.svg',
      );
  final outputOverlayPath = config.outputOverlayPath ??
      config.inputPath!.replaceFirst(
        RegExp(r'\.png$', caseSensitive: false),
        '_overlay.png',
      );
  if (outputSvgPath == config.inputPath) {
    stderr.writeln('Output SVG path must differ from input PNG path.');
    exitCode = 2;
    return;
  }

  final result = await importLineArtPngIntoGallery(
    LineArtGalleryImportRequest(
      inputPath: config.inputPath!,
      id: config.id!,
      title: config.title!,
      outputSvgPath: outputSvgPath,
      outputOverlayPath: outputOverlayPath,
      manifestPath: config.manifestPath,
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

  stdout.writeln('Imported ${config.inputPath}');
  stdout.writeln('Created $outputSvgPath');
  stdout.writeln('Created $outputOverlayPath');
  stdout.writeln('Detected ${result.regionCount} regions.');
  if (result.manifestId != config.id) {
    stdout.writeln('Reused manifest id "${result.manifestId}".');
  }
  stdout.writeln(
    result.replacedExistingEntry
        ? 'Updated manifest entry "${result.manifestId}".'
        : 'Added manifest entry "${result.manifestId}".',
  );
}

class _ImportConfig {
  const _ImportConfig({
    required this.showHelp,
    this.inputPath,
    this.outputSvgPath,
    this.outputOverlayPath,
    this.id,
    this.title,
    required this.manifestPath,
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
Import a line-art PNG into the Buntzauber gallery

Usage:
  dart run tool/import_lineart_png.dart <input.png> --id <id> --title <title> [options]

Options:
  --output-svg <path>         Output SVG path. Default: <input>_regions.svg
  --output-overlay <path>     Transparent line overlay. Default: <input>_overlay.png
  --manifest <path>           Manifest file. Default: assets/data/coloring_pages.json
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
''';

  final bool showHelp;
  final String? inputPath;
  final String? outputSvgPath;
  final String? outputOverlayPath;
  final String? id;
  final String? title;
  final String manifestPath;
  final int threshold;
  final int alphaThreshold;
  final int outlineGrow;
  final int gapBridgeDistance;
  final int borderSnapDistance;
  final int canvasInset;
  final int minRegionPixels;
  final double simplifyTolerance;
  final BorderRegionMode borderRegionMode;

  static _ImportConfig parse(List<String> args) {
    if (args.isEmpty || args.contains('--help')) {
      return const _ImportConfig(
        showHelp: true,
        manifestPath: 'assets/data/coloring_pages.json',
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

    String? inputPath;
    String? outputSvgPath;
    String? outputOverlayPath;
    String? id;
    String? title;
    var manifestPath = 'assets/data/coloring_pages.json';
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
      String nextValue() {
        if (index + 1 >= args.length) {
          throw FormatException('Missing value for $arg');
        }
        index += 1;
        return args[index];
      }

      if (!arg.startsWith('--') && inputPath == null) {
        inputPath = arg;
        continue;
      }

      switch (arg) {
        case '--output-svg':
          outputSvgPath = nextValue();
        case '--output-overlay':
          outputOverlayPath = nextValue();
        case '--id':
          id = nextValue();
        case '--title':
          title = nextValue();
        case '--manifest':
          manifestPath = nextValue();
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
          if (arg.startsWith('--')) {
            throw FormatException('Unknown option: $arg');
          }
          throw FormatException('Unexpected argument: $arg');
      }
    }

    if (inputPath == null || id == null || title == null) {
      throw const FormatException(
          'Please provide <input.png>, --id and --title.');
    }

    return _ImportConfig(
      showHelp: false,
      inputPath: inputPath,
      outputSvgPath: outputSvgPath,
      outputOverlayPath: outputOverlayPath,
      id: id,
      title: title,
      manifestPath: manifestPath,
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
