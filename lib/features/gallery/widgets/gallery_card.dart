import 'package:flutter/material.dart';

import '../../../core/models/coloring_page_data.dart';
import '../../coloring/widgets/coloring_canvas.dart';

class GalleryCard extends StatelessWidget {
  const GalleryCard({
    super.key,
    required this.page,
    required this.isLastOpened,
    required this.onTap,
    this.onDelete,
  });

  final ColoringPageData page;
  final bool isLastOpened;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFEFB),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFE9DDCF)),
                  ),
                  child: IgnorePointer(
                    child: ColoringCanvas(
                      page: page,
                      fills: const <String, Color>{},
                      onRegionTap: null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (isLastOpened)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F0E2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text('Zuletzt geöffnet'),
                ),
              if (page.isImported)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEDD6),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text('Eigenes Bild'),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      page.title,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  if (onDelete != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: onDelete,
                      tooltip: 'Bild löschen',
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onTap,
                  child: const Text('Öffnen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
