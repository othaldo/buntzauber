import 'package:flutter/material.dart';

import '../../core/constants/app_palette.dart';
import '../../core/models/coloring_page_data.dart';
import 'coloring_session_controller.dart';
import 'widgets/color_palette.dart';
import 'widgets/coloring_canvas.dart';

class ColoringScreen extends StatelessWidget {
  const ColoringScreen({
    super.key,
    required this.page,
    required this.controller,
    required this.onBack,
  });

  final ColoringPageData page;
  final ColoringSessionController controller;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final useWideLayout = constraints.maxWidth >= 960;
                  final selectedColorOption =
                      AppPalette.colorOptionFor(controller.selectedColor);
                  final canvasSection = _CanvasPanel(
                    page: page,
                    fills: controller.fills,
                    onRegionTap: controller.fillRegion,
                  );
                  final controlsSection = _ControlsPanel(
                    title: page.title,
                    selectedColor: controller.selectedColor,
                    selectedColorName: selectedColorOption.name,
                    onBack: onBack,
                    onReset: controller.reset,
                    onUndo: controller.undo,
                    canUndo: controller.canUndo,
                    onColorSelected: controller.selectColor,
                  );

                  if (useWideLayout) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 6, child: canvasSection),
                        const SizedBox(width: 20),
                        Expanded(flex: 4, child: controlsSection),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Expanded(flex: 6, child: canvasSection),
                      const SizedBox(height: 20),
                      Expanded(flex: 4, child: controlsSection),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CanvasPanel extends StatelessWidget {
  const _CanvasPanel({
    required this.page,
    required this.fills,
    required this.onRegionTap,
  });

  final ColoringPageData page;
  final Map<String, Color> fills;
  final ValueChanged<String> onRegionTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Farbe wählen und dann eine Fläche antippen.',
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0xFFE8DCCC)),
                ),
                child: ColoringCanvas(
                  page: page,
                  fills: fills,
                  onRegionTap: onRegionTap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ControlsPanel extends StatelessWidget {
  const _ControlsPanel({
    required this.title,
    required this.selectedColor,
    required this.selectedColorName,
    required this.onBack,
    required this.onReset,
    required this.onUndo,
    required this.canUndo,
    required this.onColorSelected,
  });

  final String title;
  final Color selectedColor;
  final String selectedColorName;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onUndo;
  final bool canUndo;
  final ValueChanged<Color> onColorSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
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
                  child: Text(
                    title,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppPalette.backgroundAccent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: selectedColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppPalette.outline,
                        width: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Aktive Farbe',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selectedColorName,
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Farben',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ColorPalette(
              options: AppPalette.paintOptions,
              selectedColor: selectedColor,
              onColorSelected: onColorSelected,
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: canUndo ? onUndo : null,
              icon: const Icon(Icons.undo_rounded),
              label: const Text('Rückgängig'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Zurücksetzen'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.grid_view_rounded),
              label: const Text('Zur Galerie'),
            ),
          ],
        ),
      ),
    );
  }
}
