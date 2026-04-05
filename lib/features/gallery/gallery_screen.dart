import 'package:flutter/material.dart';

import '../../core/models/coloring_page_data.dart';
import 'widgets/gallery_card.dart';

class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.bundledPages,
    required this.importedPages,
    required this.lastOpenedPageId,
    required this.isImporting,
    required this.onBack,
    required this.onOpenPage,
    required this.onImportPage,
    required this.onDeleteImportedPage,
  });

  final List<ColoringPageData> bundledPages;
  final List<ColoringPageData> importedPages;
  final String? lastOpenedPageId;
  final bool isImporting;
  final VoidCallback onBack;
  final ValueChanged<ColoringPageData> onOpenPage;
  final Future<void> Function() onImportPage;
  final ValueChanged<ColoringPageData> onDeleteImportedPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bilder auswählen',
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ein Motiv antippen und direkt ausmalen.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 18),
                  child: _ImportCard(
                    isImporting: isImporting,
                    onImportPage: onImportPage,
                  ),
                ),
              ),
              if (importedPages.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _SectionHeader(
                    title: 'Eigene Bilder',
                    subtitle: 'Diese Bilder bleiben nur auf diesem Gerät.',
                  ),
                ),
                _GalleryGrid(
                  pages: importedPages,
                  lastOpenedPageId: lastOpenedPageId,
                  onOpenPage: onOpenPage,
                  onDeletePage: onDeleteImportedPage,
                ),
              ] else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9F5EC),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE6D9C6)),
                      ),
                      child: const Text(
                        'Noch keine eigenen Bilder da. Über „Bild hochladen“ kannst du ein neues Motiv lokal hinzufügen.',
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: _SectionHeader(
                  title: 'Buntzauber Motive',
                  subtitle: 'Eingebaute Bilder zum direkten Losmalen.',
                ),
              ),
              _GalleryGrid(
                pages: bundledPages,
                lastOpenedPageId: lastOpenedPageId,
                onOpenPage: onOpenPage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _ImportCard extends StatelessWidget {
  const _ImportCard({
    required this.isImporting,
    required this.onImportPage,
  });

  final bool isImporting;
  final Future<void> Function() onImportPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useWideLayout = constraints.maxWidth > 640;
            final button = FilledButton.icon(
              onPressed: isImporting ? null : () => onImportPage(),
              icon: isImporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Icon(Icons.upload_rounded),
              label: Text(
                isImporting ? 'Wird importiert...' : 'Bild hochladen',
              ),
            );
            final content = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Eigenes Bild hinzufügen',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'PNG oder JPG auswählen, Namen eingeben und lokal importieren.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            );

            if (useWideLayout) {
              return Row(
                children: [
                  Expanded(child: content),
                  const SizedBox(width: 16),
                  button,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                content,
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: button,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GalleryGrid extends StatelessWidget {
  const _GalleryGrid({
    required this.pages,
    required this.lastOpenedPageId,
    required this.onOpenPage,
    this.onDeletePage,
  });

  final List<ColoringPageData> pages;
  final String? lastOpenedPageId;
  final ValueChanged<ColoringPageData> onOpenPage;
  final ValueChanged<ColoringPageData>? onDeletePage;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.crossAxisExtent > 1100
            ? 4
            : constraints.crossAxisExtent > 760
                ? 3
                : constraints.crossAxisExtent > 520
                    ? 2
                    : 1;

        return SliverPadding(
          padding: const EdgeInsets.only(bottom: 28),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final page = pages[index];
                return GalleryCard(
                  page: page,
                  isLastOpened: page.id == lastOpenedPageId,
                  onTap: () => onOpenPage(page),
                  onDelete:
                      onDeletePage == null ? null : () => onDeletePage!(page),
                );
              },
              childCount: pages.length,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.88,
            ),
          ),
        );
      },
    );
  }
}
