import 'dart:collection';

import 'package:flutter/material.dart';

import '../../core/constants/app_palette.dart';
import '../../core/models/coloring_page_data.dart';
import '../../core/utils/color_codec.dart';

class ColoringSessionController extends ChangeNotifier {
  ColoringSessionController({
    required this.page,
    required Map<String, String> initialFills,
    required this.onProgressChanged,
  }) : _selectedColor = AppPalette.paintColors.first {
    final validIds = page.regions.map((region) => region.id).toSet();
    for (final entry in initialFills.entries) {
      final color = ColorCodec.fromStorage(entry.value);
      if (color != null && validIds.contains(entry.key)) {
        _fills[entry.key] = color;
      }
    }
  }

  final ColoringPageData page;
  final ValueChanged<Map<String, String>> onProgressChanged;
  final Map<String, Color> _fills = <String, Color>{};
  final List<Map<String, Color>> _history = <Map<String, Color>>[];

  Color _selectedColor;

  UnmodifiableMapView<String, Color> get fills =>
      UnmodifiableMapView<String, Color>(_fills);

  Color get selectedColor => _selectedColor;

  bool get canUndo => _history.isNotEmpty;

  void selectColor(Color color) {
    if (_selectedColor == color) {
      return;
    }
    _selectedColor = color;
    notifyListeners();
  }

  void fillRegion(String regionId) {
    if (_fills[regionId] == _selectedColor) {
      return;
    }

    _history.add(Map<String, Color>.from(_fills));
    _fills[regionId] = _selectedColor;
    _saveAndNotify();
  }

  void reset() {
    if (_fills.isEmpty) {
      return;
    }

    _history.add(Map<String, Color>.from(_fills));
    _fills.clear();
    _saveAndNotify();
  }

  void undo() {
    if (_history.isEmpty) {
      return;
    }

    final previousState = _history.removeLast();
    _fills
      ..clear()
      ..addAll(previousState);
    _saveAndNotify();
  }

  Map<String, String> toStorageMap() {
    return _fills.map(
      (regionId, color) => MapEntry(regionId, ColorCodec.toStorage(color)),
    );
  }

  void _saveAndNotify() {
    onProgressChanged(toStorageMap());
    notifyListeners();
  }
}
