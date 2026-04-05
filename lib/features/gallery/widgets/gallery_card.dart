import 'package:flutter/material.dart';

import '../../../core/models/coloring_page_data.dart';
import '../../../core/models/coloring_progress_data.dart';
import '../../coloring/coloring_session_controller.dart';
import '../../coloring/widgets/coloring_canvas.dart';

class GalleryCard extends StatelessWidget {
  const GalleryCard({
    super.key,
    required this.page,
    required this.isLastOpened,
    required this.onTap,
  });

  final ColoringPageData page;
  final bool isLastOpened;
  final VoidCallback onTap;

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
                      brushStrokes: const <BrushStrokeData>[],
                      draftBrushStroke: null,
                      brushSize: 18,
                      selectedTool: PaintingTool.fill,
                      onRegionTap: null,
                      onBrushStrokeStart: null,
                      onBrushStrokeUpdate: null,
                      onBrushStrokeEnd: null,
                      onBrushStrokeCancel: null,
                      interactive: false,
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
              Text(
                page.title,
                style: theme.textTheme.titleLarge,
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
