import 'dart:collection';

import 'package:flutter/material.dart';

import '../../core/constants/app_palette.dart';
import '../../core/models/coloring_page_data.dart';
import '../../core/models/coloring_progress_data.dart';
import '../../core/utils/color_codec.dart';

enum PaintingTool {
  fill,
  brush,
}

class ColoringSessionController extends ChangeNotifier {
  ColoringSessionController({
    required this.page,
    required Map<String, String> initialFills,
    required List<BrushStrokeData> initialBrushStrokes,
    required this.onProgressChanged,
  }) : _selectedColor = AppPalette.paintColors.first,
       _brushSize = 18 {
    final validIds = page.regions.map((region) => region.id).toSet();
    for (final entry in initialFills.entries) {
      final color = ColorCodec.fromStorage(entry.value);
      if (color != null && validIds.contains(entry.key)) {
        _fills[entry.key] = color;
      }
    }

    _brushStrokes.addAll(
      initialBrushStrokes.map(
        (stroke) => stroke.copyWith(
          points: List<Offset>.unmodifiable(stroke.points),
        ),
      ),
    );
  }

  final ColoringPageData page;
  final ValueChanged<ColoringProgressData> onProgressChanged;
  final Map<String, Color> _fills = <String, Color>{};
  final List<BrushStrokeData> _brushStrokes = <BrushStrokeData>[];
  final List<_HistoryEntry> _history = <_HistoryEntry>[];

  Color _selectedColor;
  PaintingTool _selectedTool = PaintingTool.fill;
  BrushStrokeData? _draftBrushStroke;
  double _brushSize;

  UnmodifiableMapView<String, Color> get fills =>
      UnmodifiableMapView<String, Color>(_fills);
  UnmodifiableListView<BrushStrokeData> get brushStrokes =>
      UnmodifiableListView<BrushStrokeData>(_brushStrokes);

  Color get selectedColor => _selectedColor;
  PaintingTool get selectedTool => _selectedTool;
  BrushStrokeData? get draftBrushStroke => _draftBrushStroke;
  double get brushSize => _brushSize;

  bool get canUndo => _history.isNotEmpty;

  void selectColor(Color color) {
    if (_selectedColor == color) {
      return;
    }
    _selectedColor = color;
    notifyListeners();
  }

  void selectTool(PaintingTool tool) {
    if (_selectedTool == tool) {
      return;
    }
    _selectedTool = tool;
    _draftBrushStroke = null;
    notifyListeners();
  }

  void setBrushSize(double width) {
    final normalized = width.clamp(4.0, 40.0).toDouble();
    if ((_brushSize - normalized).abs() < 0.001) {
      return;
    }
    _brushSize = normalized;
    notifyListeners();
  }

  void fillRegion(String regionId) {
    if (_selectedTool != PaintingTool.fill) {
      return;
    }
    if (_fills[regionId] == _selectedColor) {
      return;
    }

    _history.add(
      _FillHistoryEntry(
        regionId: regionId,
        previousColor: _fills[regionId],
      ),
    );
    _fills[regionId] = _selectedColor;
    _saveAndNotify();
  }

  void beginBrushStroke(Offset point, double sceneStrokeWidth) {
    if (_selectedTool != PaintingTool.brush) {
      return;
    }

    _draftBrushStroke = BrushStrokeData(
      color: _selectedColor,
      width: sceneStrokeWidth,
      points: List<Offset>.unmodifiable(<Offset>[point]),
    );
    notifyListeners();
  }

  void appendBrushPoint(Offset point) {
    final draft = _draftBrushStroke;
    if (draft == null) {
      return;
    }

    final lastPoint = draft.points.last;
    final distance = (point - lastPoint).distance;
    if (distance < (draft.width * 0.2)) {
      return;
    }

    _draftBrushStroke = draft.copyWith(
      points: List<Offset>.unmodifiable(
        <Offset>[
          ...draft.points,
          point,
        ],
      ),
    );
    notifyListeners();
  }

  void endBrushStroke() {
    final draft = _draftBrushStroke;
    if (draft == null) {
      return;
    }

    final stroke = draft.copyWith(
      points: List<Offset>.unmodifiable(draft.points),
    );
    _draftBrushStroke = null;
    _brushStrokes.add(stroke);
    _history.add(_BrushStrokeHistoryEntry(stroke));
    _saveAndNotify();
  }

  void cancelBrushStroke() {
    if (_draftBrushStroke == null) {
      return;
    }
    _draftBrushStroke = null;
    notifyListeners();
  }

  void reset() {
    if (_fills.isEmpty && _brushStrokes.isEmpty) {
      return;
    }

    _draftBrushStroke = null;
    _history.add(
      _ResetHistoryEntry(
        previousFills: Map<String, Color>.from(_fills),
        previousBrushStrokes: List<BrushStrokeData>.from(_brushStrokes),
      ),
    );
    _fills.clear();
    _brushStrokes.clear();
    _saveAndNotify();
  }

  void undo() {
    if (_history.isEmpty) {
      return;
    }

    _draftBrushStroke = null;
    final previousState = _history.removeLast();
    previousState.undo(this);
    _saveAndNotify();
  }

  ColoringProgressData toProgressData() {
    return ColoringProgressData(
      regionFills: _fills.map(
        (regionId, color) => MapEntry(regionId, ColorCodec.toStorage(color)),
      ),
      brushStrokes: List<BrushStrokeData>.unmodifiable(_brushStrokes),
    );
  }

  void _saveAndNotify() {
    onProgressChanged(toProgressData());
    notifyListeners();
  }
}

abstract class _HistoryEntry {
  const _HistoryEntry();

  void undo(ColoringSessionController controller);
}

class _FillHistoryEntry extends _HistoryEntry {
  const _FillHistoryEntry({
    required this.regionId,
    required this.previousColor,
  });

  final String regionId;
  final Color? previousColor;

  @override
  void undo(ColoringSessionController controller) {
    if (previousColor == null) {
      controller._fills.remove(regionId);
      return;
    }
    controller._fills[regionId] = previousColor!;
  }
}

class _BrushStrokeHistoryEntry extends _HistoryEntry {
  const _BrushStrokeHistoryEntry(this.stroke);

  final BrushStrokeData stroke;

  @override
  void undo(ColoringSessionController controller) {
    if (controller._brushStrokes.isNotEmpty &&
        identical(controller._brushStrokes.last, stroke)) {
      controller._brushStrokes.removeLast();
      return;
    }
    controller._brushStrokes.remove(stroke);
  }
}

class _ResetHistoryEntry extends _HistoryEntry {
  const _ResetHistoryEntry({
    required this.previousFills,
    required this.previousBrushStrokes,
  });

  final Map<String, Color> previousFills;
  final List<BrushStrokeData> previousBrushStrokes;

  @override
  void undo(ColoringSessionController controller) {
    controller._fills
      ..clear()
      ..addAll(previousFills);
    controller._brushStrokes
      ..clear()
      ..addAll(previousBrushStrokes);
  }
}
