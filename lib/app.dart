import 'package:flutter/material.dart';

import 'core/models/coloring_page_data.dart';
import 'core/models/coloring_progress_data.dart';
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
  final ColoringPageRepository _pageRepository = ColoringPageRepository();
  final ProgressRepository _progressRepository = ProgressRepository();

  late Future<_AppBootstrapData> _bootstrapFuture;

  List<ColoringPageData> _pages = const [];
  Map<String, ColoringProgressData> _savedProgress =
      <String, ColoringProgressData>{};
  String? _lastOpenedPageId;
  AppView _currentView = AppView.home;
  ColoringPageData? _selectedPage;
  ColoringSessionController? _sessionController;

  @override
  void initState() {
    super.initState();
    _bootstrapFuture = _loadApp();
  }

  Future<_AppBootstrapData> _loadApp() async {
    await _progressRepository.initialize();
    final pages = await _pageRepository.loadPages();
    final progress = await _progressRepository.loadAllProgress();
    final lastOpenedPageId = await _progressRepository.loadLastOpenedPageId();

    _pages = pages;
    _savedProgress = progress;
    _lastOpenedPageId = lastOpenedPageId;

    return _AppBootstrapData(
      pages: pages,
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
      initialFills:
          _savedProgress[page.id]?.regionFills ?? const <String, String>{},
      initialBrushStrokes:
          _savedProgress[page.id]?.brushStrokes ??
          const <BrushStrokeData>[],
      onProgressChanged: (progress) {
        _savedProgress[page.id] = progress;
        _progressRepository.savePageProgress(page.id, progress);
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

  ColoringPageData? _findLastOpenedPage() {
    if (_lastOpenedPageId == null) {
      return null;
    }

    for (final page in _pages) {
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

          return AnimatedSwitcher(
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
                  pages: _pages,
                  lastOpenedPageId: _lastOpenedPageId,
                  onBack: _showHome,
                  onOpenPage: _openPage,
                ),
              AppView.coloring => _selectedPage != null && _sessionController != null
                  ? ColoringScreen(
                      key: ValueKey<String>('coloring-${_selectedPage!.id}'),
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

class _AppBootstrapData {
  const _AppBootstrapData({
    required this.pages,
    required this.progress,
    required this.lastOpenedPageId,
  });

  final List<ColoringPageData> pages;
  final Map<String, ColoringProgressData> progress;
  final String? lastOpenedPageId;
}
