import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'core/models/coloring_page_data.dart';
import 'core/models/imported_coloring_page_record.dart';
import 'core/services/coloring_page_repository.dart';
import 'core/services/progress_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/coloring/coloring_screen.dart';
import 'features/coloring/coloring_session_controller.dart';
import 'features/gallery/gallery_screen.dart';
import 'features/home/home_screen.dart';

enum AppView { home, gallery, coloring }

class BuntzauberApp extends StatefulWidget {
  const BuntzauberApp({super.key});

  @override
  State<BuntzauberApp> createState() => _BuntzauberAppState();
}

class _BuntzauberAppState extends State<BuntzauberApp> {
  static const XTypeGroup _imageTypeGroup = XTypeGroup(
    label: 'Bilder',
    extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
  );

  final ColoringPageRepository _pageRepository = ColoringPageRepository();
  final ProgressRepository _progressRepository = ProgressRepository();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  late Future<_AppBootstrapData> _bootstrapFuture;

  List<ColoringPageData> _bundledPages = const [];
  List<ColoringPageData> _importedPages = const [];
  List<ImportedColoringPageRecord> _importedRecords =
      const <ImportedColoringPageRecord>[];
  Map<String, Map<String, String>> _savedProgress =
      <String, Map<String, String>>{};
  String? _lastOpenedPageId;
  AppView _currentView = AppView.home;
  ColoringPageData? _selectedPage;
  ColoringSessionController? _sessionController;
  bool _isImporting = false;
  String _importStatusText = 'Bild wird vorbereitet...';

  List<ColoringPageData> get _allPages => <ColoringPageData>[
        ..._importedPages,
        ..._bundledPages,
      ];

  @override
  void initState() {
    super.initState();
    _bootstrapFuture = _loadApp();
  }

  Future<_AppBootstrapData> _loadApp() async {
    await _progressRepository.initialize();

    final bundledPages = await _pageRepository.loadPages();
    final importedRecords = await _progressRepository.loadImportedPages();
    importedRecords.sort(
      (a, b) => b.createdAtIso8601.compareTo(a.createdAtIso8601),
    );
    final importedPages =
        await _pageRepository.buildImportedPages(importedRecords);
    final progress = await _progressRepository.loadAllProgress();
    final lastOpenedPageId = await _progressRepository.loadLastOpenedPageId();

    _bundledPages = bundledPages;
    _importedRecords = importedRecords;
    _importedPages = importedPages;
    _savedProgress = progress;
    _lastOpenedPageId = lastOpenedPageId;

    return _AppBootstrapData(
      bundledPages: bundledPages,
      importedPages: importedPages,
      importedRecords: importedRecords,
      progress: progress,
      lastOpenedPageId: lastOpenedPageId,
    );
  }

  @override
  void dispose() {
    _sessionController?.dispose();
    super.dispose();
  }

  void _showHome() {
    if (!mounted) {
      return;
    }
    setState(() {
      _currentView = AppView.home;
    });
  }

  void _showGallery() {
    if (!mounted) {
      return;
    }
    setState(() {
      _currentView = AppView.gallery;
    });
  }

  Future<void> _openPage(ColoringPageData page) async {
    _sessionController?.dispose();

    final sessionController = ColoringSessionController(
      page: page,
      initialFills: _savedProgress[page.id] ?? const <String, String>{},
      onProgressChanged: (fills) {
        _savedProgress[page.id] = fills;
        _progressRepository.savePageProgress(page.id, fills);
      },
    );

    await _progressRepository.saveLastOpenedPageId(page.id);

    if (!mounted) {
      sessionController.dispose();
      return;
    }

    setState(() {
      _selectedPage = page;
      _sessionController = sessionController;
      _currentView = AppView.coloring;
      _lastOpenedPageId = page.id;
    });
  }

  Future<void> _importImage() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[_imageTypeGroup],
    );
    if (file == null) {
      return;
    }

    final title = await _promptImportTitle(
      suggestedTitle: _deriveTitleFromFilename(file.name),
    );
    if (title == null || title.trim().isEmpty) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isImporting = true;
      _importStatusText = 'Bild wird vorbereitet...';
    });
    await Future<void>.delayed(const Duration(milliseconds: 16));

    try {
      _setImportStatus('Bild wird vorbereitet...');
      final sourceBytes = await file.readAsBytes();
      await Future<void>.delayed(Duration.zero);

      _setImportStatus('Flächen werden erkannt...');
      final importLabel = title.trim();
      final result = await _pageRepository.createImportedPageFromSource(
        id: 'imported_${DateTime.now().millisecondsSinceEpoch}',
        title: importLabel,
        sourceImageBytes: sourceBytes,
        onTiming: (label, duration) {
          debugPrint(
            '[Buntzauber Import "$importLabel"] $label: ${duration.inMilliseconds} ms',
          );
        },
      );

      _setImportStatus('Motiv wird gespeichert...');
      final record = ImportedColoringPageRecord(
        id: result.page.id,
        title: result.page.title,
        normalizedImageBase64: base64Encode(result.normalizedImageBytes),
        createdAtIso8601: DateTime.now().toUtc().toIso8601String(),
      );

      final nextImportedRecords = <ImportedColoringPageRecord>[
        record,
        ..._importedRecords,
      ];
      await _progressRepository.saveImportedPages(nextImportedRecords);

      if (!mounted) {
        return;
      }

      setState(() {
        _importedRecords = nextImportedRecords;
        _importedPages = <ColoringPageData>[
          result.page,
          ..._importedPages,
        ];
      });

      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text('„${record.title}“ wurde importiert.'),
        ),
      );
    } catch (_) {
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Das Bild konnte nicht importiert werden. '
            'Am besten funktionieren einfache Ausmalbilder mit dunklen Linien.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _importStatusText = 'Bild wird vorbereitet...';
        });
      }
    }
  }

  void _setImportStatus(String text) {
    if (!mounted) {
      return;
    }
    setState(() {
      _importStatusText = text;
    });
  }

  Future<String?> _promptImportTitle({
    required String suggestedTitle,
  }) async {
    final dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null) {
      return null;
    }

    return showDialog<String>(
      context: dialogContext,
      builder: (context) => _ImportTitleDialog(
        suggestedTitle: suggestedTitle,
      ),
    );
  }

  Future<void> _deleteImportedPage(ColoringPageData page) async {
    final dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
          context: dialogContext,
          builder: (context) => AlertDialog(
            title: const Text('Bild löschen'),
            content: Text(
              'Soll „${page.title}“ wirklich gelöscht werden? '
              'Der lokale Fortschritt für dieses Bild geht dabei verloren.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Löschen'),
              ),
            ],
          ),
        ) ??
        false;

    if (!shouldDelete) {
      return;
    }

    final nextImportedRecords =
        _importedRecords.where((record) => record.id != page.id).toList();
    final nextImportedPages = _importedPages
        .where((importedPage) => importedPage.id != page.id)
        .toList();
    final nextSavedProgress =
        Map<String, Map<String, String>>.from(_savedProgress)..remove(page.id);
    final wasLastOpened = _lastOpenedPageId == page.id;
    final wasSelectedPage = _selectedPage?.id == page.id;

    await _progressRepository.saveImportedPages(nextImportedRecords);
    await _progressRepository.deletePageProgress(page.id);
    if (wasLastOpened) {
      await _progressRepository.clearLastOpenedPageId();
    }

    if (wasSelectedPage) {
      _sessionController?.dispose();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _importedRecords = nextImportedRecords;
      _importedPages = nextImportedPages;
      _savedProgress = nextSavedProgress;
      if (wasLastOpened) {
        _lastOpenedPageId = null;
      }
      if (wasSelectedPage) {
        _selectedPage = null;
        _sessionController = null;
        _currentView = AppView.gallery;
      }
    });

    _messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text('„${page.title}“ wurde gelöscht.'),
      ),
    );
  }

  String _deriveTitleFromFilename(String filename) {
    final withoutExtension = filename.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final normalized = withoutExtension
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) {
      return 'Eigenes Bild';
    }

    return normalized
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map(
          (part) => part[0].toUpperCase() + part.substring(1),
        )
        .join(' ');
  }

  ColoringPageData? _findLastOpenedPage() {
    if (_lastOpenedPageId == null) {
      return null;
    }

    for (final page in _allPages) {
      if (page.id == _lastOpenedPageId) {
        return page;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Buntzauber',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      home: FutureBuilder<_AppBootstrapData>(
        future: _bootstrapFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _ErrorScreen(
              onRetry: () {
                setState(() {
                  _bootstrapFuture = _loadApp();
                });
              },
            );
          }

          if (!snapshot.hasData) {
            return const _LoadingScreen();
          }

          return Stack(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: switch (_currentView) {
                  AppView.home => HomeScreen(
                      key: const ValueKey<String>('home-screen'),
                      lastOpenedPage: _findLastOpenedPage(),
                      onOpenGallery: _showGallery,
                      onContinueLastPage: () {
                        final page = _findLastOpenedPage();
                        if (page != null) {
                          _openPage(page);
                        }
                      },
                    ),
                  AppView.gallery => GalleryScreen(
                      key: const ValueKey<String>('gallery-screen'),
                      bundledPages: _bundledPages,
                      importedPages: _importedPages,
                      lastOpenedPageId: _lastOpenedPageId,
                      isImporting: _isImporting,
                      onBack: _showHome,
                      onOpenPage: _openPage,
                      onImportPage: _importImage,
                      onDeleteImportedPage: _deleteImportedPage,
                    ),
                  AppView.coloring => _selectedPage != null &&
                          _sessionController != null
                      ? ColoringScreen(
                          key:
                              ValueKey<String>('coloring-${_selectedPage!.id}'),
                          page: _selectedPage!,
                          controller: _sessionController!,
                          onBack: _showGallery,
                        )
                      : HomeScreen(
                          key: const ValueKey<String>('home-screen-fallback'),
                          lastOpenedPage: _findLastOpenedPage(),
                          onOpenGallery: _showGallery,
                          onContinueLastPage: () {
                            final page = _findLastOpenedPage();
                            if (page != null) {
                              _openPage(page);
                            }
                          },
                        ),
                },
              ),
              if (_isImporting)
                _ImportProgressOverlay(
                  text: _importStatusText,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sentiment_dissatisfied_rounded,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Buntzauber konnte nicht geladen werden.',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Bitte prüfe die Assets und starte die App erneut.',
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: onRetry,
                      child: const Text('Neu laden'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportProgressOverlay extends StatelessWidget {
  const _ImportProgressOverlay({
    required this.text,
  });

  final String text;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportTitleDialog extends StatefulWidget {
  const _ImportTitleDialog({
    required this.suggestedTitle,
  });

  final String suggestedTitle;

  @override
  State<_ImportTitleDialog> createState() => _ImportTitleDialogState();
}

class _ImportTitleDialogState extends State<_ImportTitleDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.suggestedTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bild hinzufügen'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Name des Bildes',
          hintText: 'Zum Beispiel Dino',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Importieren'),
        ),
      ],
    );
  }
}

class _AppBootstrapData {
  const _AppBootstrapData({
    required this.bundledPages,
    required this.importedPages,
    required this.importedRecords,
    required this.progress,
    required this.lastOpenedPageId,
  });

  final List<ColoringPageData> bundledPages;
  final List<ColoringPageData> importedPages;
  final List<ImportedColoringPageRecord> importedRecords;
  final Map<String, Map<String, String>> progress;
  final String? lastOpenedPageId;
}
