import 'package:flutter/material.dart';

import '../../core/models/coloring_page_data.dart';
import 'widgets/gallery_card.dart';

class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.pages,
    required this.lastOpenedPageId,
    required this.onBack,
    required this.onOpenPage,
  });

  final List<ColoringPageData> pages;
  final String? lastOpenedPageId;
  final VoidCallback onBack;
  final ValueChanged<ColoringPageData> onOpenPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
              const SizedBox(height: 20),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GridView.builder(
                      itemCount: pages.length,
                      gridDelegate:
                          SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent:
                            constraints.maxWidth > 900 ? 280 : 240,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        childAspectRatio: 0.88,
                      ),
                      itemBuilder: (context, index) {
                        final page = pages[index];
                        return GalleryCard(
                          page: page,
                          isLastOpened: page.id == lastOpenedPageId,
                          onTap: () => onOpenPage(page),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
