import 'dart:convert';
import 'dart:io';

import 'package:buntzauber/core/import/lineart_gallery_importer.dart';
import 'package:buntzauber/core/import/lineart_to_svg_converter.dart';

const String _defaultImportDir = 'assets/import';
const String _defaultOutputDir = 'assets/images';
const String _defaultManifestPath = 'assets/data/coloring_pages.json';

Future<void> main(List<String> args) async {
  late final _ServerConfig config;
  try {
    config = _ServerConfig.parse(args);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln('');
    stderr.writeln(_ServerConfig.helpText);
    exitCode = 64;
    return;
  }

  if (config.showHelp) {
    stdout.writeln(_ServerConfig.helpText);
    return;
  }

  final repoRoot = _findRepoRoot();
  Directory.current = repoRoot.path;

  final uiDir = Directory('tool/import_ui');
  if (!uiDir.existsSync()) {
    stderr.writeln('UI directory not found: ${uiDir.path}');
    exitCode = 2;
    return;
  }

  final server = await HttpServer.bind(config.host, config.port);
  stdout.writeln('Import UI running at http://${config.host}:${config.port}');
  stdout.writeln('Import directory: $_defaultImportDir');
  stdout.writeln('Press Ctrl+C to stop.');

  await for (final request in server) {
    try {
      await _handleRequest(request, uiDir: uiDir);
    } catch (error, stackTrace) {
      stderr.writeln('Request failed: $error');
      stderr.writeln(stackTrace);
      request.response.statusCode = error is FormatException
          ? HttpStatus.badRequest
          : HttpStatus.internalServerError;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(<String, Object?>{
          'error': error.toString(),
        }),
      );
      await request.response.close();
    }
  }
}

Future<void> _handleRequest(
  HttpRequest request, {
  required Directory uiDir,
}) async {
  final path = request.uri.path;

  if (request.method == 'GET' && path == '/api/files') {
    await _serveFilesResponse(request);
    return;
  }

  if (request.method == 'POST' && path == '/api/import') {
    await _handleImportRequest(request);
    return;
  }

  if (request.method == 'GET' &&
      request.uri.pathSegments.length == 2 &&
      request.uri.pathSegments.first == 'preview') {
    final fileName = Uri.decodeComponent(request.uri.pathSegments[1]);
    await _servePreview(request, fileName);
    return;
  }

  if (request.method == 'GET' && path == '/') {
    await _serveStaticFile(
      request,
      File('${uiDir.path}/index.html'),
      contentType: ContentType.html,
    );
    return;
  }

  if (request.method == 'GET' && path == '/styles.css') {
    await _serveStaticFile(
      request,
      File('${uiDir.path}/styles.css'),
      contentType: ContentType('text', 'css', charset: 'utf-8'),
    );
    return;
  }

  if (request.method == 'GET' && path == '/app.js') {
    await _serveStaticFile(
      request,
      File('${uiDir.path}/app.js'),
      contentType: ContentType('application', 'javascript', charset: 'utf-8'),
    );
    return;
  }

  request.response.statusCode = HttpStatus.notFound;
  await request.response.close();
}

Future<void> _serveFilesResponse(HttpRequest request) async {
  final importDir = Directory(_defaultImportDir);
  final files = await _listImportFiles(importDir);
  final importedEntries = await _loadImportedEntries(_defaultManifestPath);

  final payload = files.map((file) {
    final alreadyImported =
        importedEntries.ids.contains(file.id) ||
        importedEntries.svgAssets.contains(file.outputSvgPath) ||
        importedEntries.overlayAssets.contains(file.outputOverlayPath);

    return <String, Object?>{
      'name': file.name,
      'inputPath': file.inputPath,
      'id': file.id,
      'title': file.title,
      'sizeBytes': file.sizeBytes,
      'modifiedAt': file.modifiedAt.toIso8601String(),
      'previewUrl': '/preview/${Uri.encodeComponent(file.name)}',
      'outputSvgPath': file.outputSvgPath,
      'outputOverlayPath': file.outputOverlayPath,
      'alreadyImported': alreadyImported,
    };
  }).toList();

  request.response.headers.contentType = ContentType.json;
  request.response.write(
    const JsonEncoder.withIndent('  ').convert(
      <String, Object?>{
        'importDir': _defaultImportDir,
        'outputDir': _defaultOutputDir,
        'manifestPath': _defaultManifestPath,
        'files': payload,
      },
    ),
  );
  await request.response.close();
}

Future<void> _handleImportRequest(HttpRequest request) async {
  final rawBody = await utf8.decoder.bind(request).join();
  final payload = jsonDecode(rawBody);
  if (payload is! Map<String, dynamic>) {
    throw const FormatException('Request body must be a JSON object.');
  }

  final selectedNames = (payload['files'] as List<dynamic>? ?? const <dynamic>[])
      .map((value) => value.toString())
      .where((value) => value.trim().isNotEmpty)
      .toList();
  if (selectedNames.isEmpty) {
    throw const FormatException('Please select at least one PNG.');
  }

  final scaleFactor = switch (payload['scaleFactor']) {
    final num value when value > 0 => value.toDouble(),
    final String value => double.parse(value),
    _ => 1.0,
  };

  if (scaleFactor <= 0) {
    throw const FormatException('Scale factor must be greater than 0.');
  }

  final availableFiles = <String, _ImportFileEntry>{};
  for (final file in await _listImportFiles(Directory(_defaultImportDir))) {
    availableFiles[file.name] = file;
  }

  final results = <Map<String, Object?>>[];
  for (final name in selectedNames) {
    final file = availableFiles[name];
    if (file == null) {
      results.add(
        <String, Object?>{
          'name': name,
          'status': 'error',
          'error': 'File no longer exists in $_defaultImportDir.',
        },
      );
      continue;
    }

    try {
      final result = await importLineArtPngIntoGallery(
        LineArtGalleryImportRequest(
          inputPath: file.inputPath,
          id: file.id,
          title: file.title,
          outputSvgPath: file.outputSvgPath,
          outputOverlayPath: file.outputOverlayPath,
          manifestPath: _defaultManifestPath,
          scaleFactor: scaleFactor,
          converterConfig: const LineArtToSvgConfig(
            threshold: 210,
            alphaThreshold: 16,
            outlineGrow: 2,
            gapBridgeDistance: 0,
            borderSnapDistance: 0,
            canvasInset: 2,
            minRegionPixels: 200,
            simplifyTolerance: 1.0,
            borderRegionMode: BorderRegionMode.keep,
          ),
        ),
      );

      results.add(
        <String, Object?>{
          'name': file.name,
          'status': 'imported',
          'manifestId': result.manifestId,
          'title': file.title,
          'regionCount': result.regionCount,
          'replacedExistingEntry': result.replacedExistingEntry,
          'outputSvgPath': result.outputSvgPath,
          'outputOverlayPath': result.outputOverlayPath,
        },
      );
    } catch (error) {
      results.add(
        <String, Object?>{
          'name': file.name,
          'status': 'error',
          'error': error.toString(),
        },
      );
    }
  }

  request.response.headers.contentType = ContentType.json;
  request.response.write(
    const JsonEncoder.withIndent('  ').convert(
      <String, Object?>{
        'scaleFactor': scaleFactor,
        'results': results,
      },
    ),
  );
  await request.response.close();
}

Future<void> _servePreview(HttpRequest request, String fileName) async {
  final safeName = fileName.replaceAll('\\', '/');
  if (safeName.contains('/') || !safeName.toLowerCase().endsWith('.png')) {
    request.response.statusCode = HttpStatus.badRequest;
    await request.response.close();
    return;
  }

  final file = File('$_defaultImportDir/$safeName');
  if (!file.existsSync()) {
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
    return;
  }

  request.response.headers.contentType = ContentType('image', 'png');
  await request.response.addStream(file.openRead());
  await request.response.close();
}

Future<void> _serveStaticFile(
  HttpRequest request,
  File file, {
  required ContentType contentType,
}) async {
  if (!file.existsSync()) {
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
    return;
  }

  request.response.headers.contentType = contentType;
  await request.response.addStream(file.openRead());
  await request.response.close();
}

Future<List<_ImportFileEntry>> _listImportFiles(Directory importDir) async {
  if (!await importDir.exists()) {
    return const <_ImportFileEntry>[];
  }

  final entries = <_ImportFileEntry>[];
  await for (final entity in importDir.list()) {
    if (entity is! File || !entity.path.toLowerCase().endsWith('.png')) {
      continue;
    }

    final stat = await entity.stat();
    final inputPath = '$_defaultImportDir/${_basename(entity.path)}';
    final id = deriveImportIdFromFilename(inputPath);
    entries.add(
      _ImportFileEntry(
        name: _basename(entity.path),
        inputPath: inputPath,
        id: id,
        title: deriveImportTitleFromFilename(inputPath),
        sizeBytes: stat.size,
        modifiedAt: stat.modified.toUtc(),
        outputSvgPath: '$_defaultOutputDir/${id}_regions.svg',
        outputOverlayPath: '$_defaultOutputDir/${id}_overlay.png',
      ),
    );
  }

  entries.sort((a, b) => a.name.compareTo(b.name));
  return entries;
}

Future<_ImportedEntries> _loadImportedEntries(String manifestPath) async {
  final manifestFile = File(manifestPath);
  if (!await manifestFile.exists()) {
    return const _ImportedEntries(
      ids: <String>{},
      svgAssets: <String>{},
      overlayAssets: <String>{},
    );
  }

  final manifest = jsonDecode(await manifestFile.readAsString());
  if (manifest is! List<dynamic>) {
    return const _ImportedEntries(
      ids: <String>{},
      svgAssets: <String>{},
      overlayAssets: <String>{},
    );
  }

  final ids = <String>{};
  final svgAssets = <String>{};
  final overlayAssets = <String>{};

  for (final item in manifest) {
    if (item is! Map) {
      continue;
    }
    final id = item['id'];
    final svgAsset = item['svgAsset'];
    final overlayAsset = item['overlayAsset'];
    if (id is String && id.isNotEmpty) {
      ids.add(id);
    }
    if (svgAsset is String && svgAsset.isNotEmpty) {
      svgAssets.add(svgAsset);
    }
    if (overlayAsset is String && overlayAsset.isNotEmpty) {
      overlayAssets.add(overlayAsset);
    }
  }

  return _ImportedEntries(
    ids: ids,
    svgAssets: svgAssets,
    overlayAssets: overlayAssets,
  );
}

Directory _findRepoRoot() {
  var current = Directory.current.absolute;
  while (true) {
    if (File('${current.path}/pubspec.yaml').existsSync()) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) {
      throw const FileSystemException(
        'Could not find repository root containing pubspec.yaml.',
      );
    }
    current = parent;
  }
}

String _basename(String path) {
  final normalized = path.replaceAll('\\', '/');
  final segments = normalized.split('/');
  return segments.isEmpty ? path : segments.last;
}

class _ServerConfig {
  const _ServerConfig({
    required this.showHelp,
    required this.host,
    required this.port,
  });

  static const String helpText = '''
Serve the local line-art import UI

Usage:
  dart run tool/import_ui_server.dart [options]

Options:
  --host <host>   Bind host. Default: 127.0.0.1
  --port <port>   Bind port. Default: 8787
  --help          Show this help
''';

  final bool showHelp;
  final String host;
  final int port;

  static _ServerConfig parse(List<String> args) {
    if (args.contains('--help')) {
      return const _ServerConfig(
        showHelp: true,
        host: '127.0.0.1',
        port: 8787,
      );
    }

    var host = '127.0.0.1';
    var port = 8787;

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
        case '--host':
          host = nextValue();
        case '--port':
          port = int.parse(nextValue());
        default:
          throw FormatException('Unknown option: $arg');
      }
    }

    return _ServerConfig(
      showHelp: false,
      host: host,
      port: port < 1 ? 8787 : port,
    );
  }
}

class _ImportFileEntry {
  const _ImportFileEntry({
    required this.name,
    required this.inputPath,
    required this.id,
    required this.title,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.outputSvgPath,
    required this.outputOverlayPath,
  });

  final String name;
  final String inputPath;
  final String id;
  final String title;
  final int sizeBytes;
  final DateTime modifiedAt;
  final String outputSvgPath;
  final String outputOverlayPath;
}

class _ImportedEntries {
  const _ImportedEntries({
    required this.ids,
    required this.svgAssets,
    required this.overlayAssets,
  });

  final Set<String> ids;
  final Set<String> svgAssets;
  final Set<String> overlayAssets;
}
