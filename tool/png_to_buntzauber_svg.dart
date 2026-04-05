import 'dart:io';

import 'package:buntzauber/core/import/lineart_to_svg_converter.dart';

void main(List<String> args) async {
  late final _CliConfig config;
  try {
    config = _CliConfig.parse(args);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln('');
    stderr.writeln(_CliConfig.helpText);
    exitCode = 64;
    return;
  }

  if (config.showHelp) {
    stdout.writeln(_CliConfig.helpText);
    return;
  }

  final inputFile = File(config.inputPath!);
  if (!await inputFile.exists()) {
    stderr.writeln('Input file not found: ${config.inputPath}');
    exitCode = 2;
    return;
  }

  final result = convertLineArtPng(
    await inputFile.readAsBytes(),
    config: LineArtToSvgConfig(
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
  );

  final outputFile = File(config.outputPath!);
  await outputFile.parent.create(recursive: true);
  await outputFile.writeAsString(result.svg);

  stdout.writeln('Created ${config.outputPath}');
  stdout.writeln('Detected ${result.regionCount} regions.');
}

class _CliConfig {
  const _CliConfig({
    required this.showHelp,
    this.inputPath,
    this.outputPath,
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
PNG to Buntzauber SVG converter

Usage:
  dart run tool/png_to_buntzauber_svg.dart <input.png> <output.svg> [options]

Options:
  --threshold <0-255>         Darker pixels count as outline. Default: 200
  --alpha-threshold <0-255>   Minimum alpha to treat a pixel as visible. Default: 16
  --outline-grow <px>         Grows dark outline pixels to close AA gaps. Default: 1
  --gap-bridge <px>           Close narrow open gaps in the line art. Default: 0
  --border-snap <px>          Snap long, near-horizontal side contours to the image border. Default: 0
  --canvas-inset <px>         Keep this many pixels around the canvas unfillable. Default: 2
  --min-region-pixels <n>     Ignore tiny regions below this size. Default: 300
  --simplify <double>         Douglas-Peucker tolerance in px. Default: 1.0
  --border-regions <mode>     keep | discard | discard-largest. Default: keep
  --help                      Show this help

Notes:
  - Best results come from simplified black-on-white PNG line art.
  - Photos or heavily shaded images will usually need preprocessing first.
''';

  final bool showHelp;
  final String? inputPath;
  final String? outputPath;
  final int threshold;
  final int alphaThreshold;
  final int outlineGrow;
  final int gapBridgeDistance;
  final int borderSnapDistance;
  final int canvasInset;
  final int minRegionPixels;
  final double simplifyTolerance;
  final BorderRegionMode borderRegionMode;

  static _CliConfig parse(List<String> args) {
    if (args.isEmpty || args.contains('--help')) {
      return const _CliConfig(
        showHelp: true,
        threshold: 200,
        alphaThreshold: 16,
        outlineGrow: 1,
        gapBridgeDistance: 0,
        borderSnapDistance: 0,
        canvasInset: 2,
        minRegionPixels: 300,
        simplifyTolerance: 1.0,
        borderRegionMode: BorderRegionMode.keep,
      );
    }

    final positional = <String>[];
    var threshold = 200;
    var alphaThreshold = 16;
    var outlineGrow = 1;
    var gapBridgeDistance = 0;
    var borderSnapDistance = 0;
    var canvasInset = 2;
    var minRegionPixels = 300;
    var simplifyTolerance = 1.0;
    var borderRegionMode = BorderRegionMode.keep;

    for (var index = 0; index < args.length; index++) {
      final arg = args[index];
      if (!arg.startsWith('--')) {
        positional.add(arg);
        continue;
      }

      String nextValue() {
        if (index + 1 >= args.length) {
          throw FormatException('Missing value for $arg');
        }
        index += 1;
        return args[index];
      }

      switch (arg) {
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

    if (positional.length != 2) {
      throw const FormatException('Please provide input and output path.');
    }

    return _CliConfig(
      showHelp: false,
      inputPath: positional[0],
      outputPath: positional[1],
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
