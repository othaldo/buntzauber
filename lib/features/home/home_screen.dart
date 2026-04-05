import 'package:flutter/material.dart';

import '../../core/constants/app_palette.dart';
import '../../core/models/coloring_page_data.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.lastOpenedPage,
    required this.onOpenGallery,
    required this.onContinueLastPage,
  });

  final ColoringPageData? lastOpenedPage;
  final VoidCallback onOpenGallery;
  final VoidCallback onContinueLastPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFFFFF7EC),
              Color(0xFFF5F1E8),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Stack(
                  children: [
                    const _BackgroundBlobs(),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: AppPalette.accentSoft,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Icon(
                                Icons.palette_outlined,
                                size: 36,
                                color: AppPalette.accent,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Buntzauber',
                              style: theme.textTheme.headlineLarge,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Ruhig, freundlich und leicht zu bedienen. '
                              'Farbe aussuchen, Fläche antippen, fertig.',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 28),
                            FilledButton(
                              onPressed: onOpenGallery,
                              child: const Text('Bilder auswählen'),
                            ),
                            if (lastOpenedPage != null) ...[
                              const SizedBox(height: 18),
                              OutlinedButton(
                                onPressed: onContinueLastPage,
                                child: Text(
                                  'Letztes Bild öffnen: ${lastOpenedPage!.title}',
                                ),
                              ),
                            ],
                            const SizedBox(height: 28),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: const [
                                _FeatureChip(
                                  icon: Icons.touch_app_rounded,
                                  label: 'Große Flächen antippen',
                                ),
                                _FeatureChip(
                                  icon: Icons.undo_rounded,
                                  label: 'Mit Undo',
                                ),
                                _FeatureChip(
                                  icon: Icons.cloud_off_rounded,
                                  label: 'Alles bleibt lokal',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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

class _BackgroundBlobs extends StatelessWidget {
  const _BackgroundBlobs();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: 420,
        child: Stack(
          children: [
            Positioned(
              top: 24,
              right: 28,
              child: _Blob(
                color: const Color(0xFFFDE2A7).withValues(alpha: 0.7),
                size: 86,
              ),
            ),
            Positioned(
              left: 18,
              bottom: 30,
              child: _Blob(
                color: const Color(0xFFC9E8D8).withValues(alpha: 0.8),
                size: 118,
              ),
            ),
            Positioned(
              right: 96,
              bottom: 18,
              child: _Blob(
                color: const Color(0xFFF4C1D8).withValues(alpha: 0.65),
                size: 70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({
    required this.color,
    required this.size,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size / 2.4),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6D7C4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: AppPalette.accent),
          const SizedBox(width: 10),
          Text(label),
        ],
      ),
    );
  }
}
