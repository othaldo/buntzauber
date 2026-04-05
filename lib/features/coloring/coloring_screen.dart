import 'package:flutter/material.dart';

import '../../core/constants/app_palette.dart';
import '../../core/models/coloring_page_data.dart';
import '../../core/models/coloring_progress_data.dart';
import 'coloring_session_controller.dart';
import 'widgets/color_palette.dart';
import 'widgets/coloring_canvas.dart';

class ColoringScreen extends StatefulWidget {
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
  State<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends State<ColoringScreen> {
  final GlobalKey<ColoringCanvasState> _canvasKey =
      GlobalKey<ColoringCanvasState>();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;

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
                    canvasKey: _canvasKey,
                    page: widget.page,
                    fills: controller.fills,
                    brushStrokes: controller.brushStrokes,
                    draftBrushStroke: controller.draftBrushStroke,
                    brushSize: controller.brushSize,
                    selectedTool: controller.selectedTool,
                    onRegionTap: controller.fillRegion,
                    onBrushStrokeStart: controller.beginBrushStroke,
                    onBrushStrokeUpdate: controller.appendBrushPoint,
                    onBrushStrokeEnd: controller.endBrushStroke,
                    onBrushStrokeCancel: controller.cancelBrushStroke,
                    onResetView: () {
                      _canvasKey.currentState?.resetView();
                    },
                  );
                  final controlsSection = _ControlsPanel(
                    title: widget.page.title,
                    selectedColor: controller.selectedColor,
                    selectedColorName: selectedColorOption.name,
                    selectedTool: controller.selectedTool,
                    brushSize: controller.brushSize,
                    onBack: widget.onBack,
                    onReset: controller.reset,
                    onUndo: controller.undo,
                    canUndo: controller.canUndo,
                    onColorSelected: controller.selectColor,
                    onToolSelected: controller.selectTool,
                    onBrushSizeChanged: controller.setBrushSize,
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
                      Expanded(flex: 5, child: controlsSection),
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
    required this.canvasKey,
    required this.page,
    required this.fills,
    required this.brushStrokes,
    required this.draftBrushStroke,
    required this.brushSize,
    required this.selectedTool,
    required this.onRegionTap,
    required this.onBrushStrokeStart,
    required this.onBrushStrokeUpdate,
    required this.onBrushStrokeEnd,
    required this.onBrushStrokeCancel,
    required this.onResetView,
  });

  final GlobalKey<ColoringCanvasState> canvasKey;
  final ColoringPageData page;
  final Map<String, Color> fills;
  final List<BrushStrokeData> brushStrokes;
  final BrushStrokeData? draftBrushStroke;
  final double brushSize;
  final PaintingTool selectedTool;
  final ValueChanged<String> onRegionTap;
  final void Function(Offset point, double sceneStrokeWidth)
      onBrushStrokeStart;
  final ValueChanged<Offset> onBrushStrokeUpdate;
  final VoidCallback onBrushStrokeEnd;
  final VoidCallback onBrushStrokeCancel;
  final VoidCallback onResetView;

  @override
  Widget build(BuildContext context) {
    final hintText = selectedTool == PaintingTool.fill
        ? 'Fläche antippen. Zoomen per Pinch oder Trackpad, verschieben im Füllmodus per Ziehen.'
        : 'Freie Pinsel-Ebene über den Flächen. Zoomen per Pinch oder Trackpad, zum Verschieben kurz auf Füllen wechseln.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    hintText,
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: onResetView,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.center_focus_strong_rounded),
                  label: const Text('Ansicht'),
                ),
              ],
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
                  key: canvasKey,
                  page: page,
                  fills: fills,
                  brushStrokes: brushStrokes,
                  draftBrushStroke: draftBrushStroke,
                  brushSize: brushSize,
                  selectedTool: selectedTool,
                  onRegionTap: onRegionTap,
                  onBrushStrokeStart: onBrushStrokeStart,
                  onBrushStrokeUpdate: onBrushStrokeUpdate,
                  onBrushStrokeEnd: onBrushStrokeEnd,
                  onBrushStrokeCancel: onBrushStrokeCancel,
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
    required this.selectedTool,
    required this.brushSize,
    required this.onBack,
    required this.onReset,
    required this.onUndo,
    required this.canUndo,
    required this.onColorSelected,
    required this.onToolSelected,
    required this.onBrushSizeChanged,
  });

  final String title;
  final Color selectedColor;
  final String selectedColorName;
  final PaintingTool selectedTool;
  final double brushSize;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onUndo;
  final bool canUndo;
  final ValueChanged<Color> onColorSelected;
  final ValueChanged<PaintingTool> onToolSelected;
  final ValueChanged<double> onBrushSizeChanged;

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
              'Werkzeug',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            SegmentedButton<PaintingTool>(
              segments: const [
                ButtonSegment<PaintingTool>(
                  value: PaintingTool.fill,
                  icon: Icon(Icons.format_color_fill_rounded),
                  label: Text('Füllen'),
                ),
                ButtonSegment<PaintingTool>(
                  value: PaintingTool.brush,
                  icon: Icon(Icons.brush_rounded),
                  label: Text('Pinsel'),
                ),
              ],
              selected: <PaintingTool>{selectedTool},
              onSelectionChanged: (selection) {
                if (selection.isEmpty) {
                  return;
                }
                onToolSelected(selection.first);
              },
              showSelectedIcon: false,
            ),
            if (selectedTool == PaintingTool.brush) ...[
              const SizedBox(height: 16),
              Text(
                'Pinselgröße',
                style: theme.textTheme.titleLarge,
              ),
              Slider(
                value: brushSize,
                min: 4,
                max: 40,
                divisions: 18,
                label: brushSize.round().toString(),
                onChanged: onBrushSizeChanged,
              ),
              Text(
                'Die Größe bleibt auf dem Bildschirm gleich und skaliert nicht mit der Bildauflösung.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF7C6B5C),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Farben',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: ColorPalette(
                  options: AppPalette.paintOptions,
                  selectedColor: selectedColor,
                  onColorSelected: onColorSelected,
                ),
              ),
            ),
            const SizedBox(height: 16),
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
