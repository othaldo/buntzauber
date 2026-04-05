import 'dart:ui';

import '../utils/color_codec.dart';

class ColoringProgressData {
  const ColoringProgressData({
    required this.regionFills,
    required this.brushStrokes,
  });

  const ColoringProgressData.empty()
      : regionFills = const <String, String>{},
        brushStrokes = const <BrushStrokeData>[];

  final Map<String, String> regionFills;
  final List<BrushStrokeData> brushStrokes;

  factory ColoringProgressData.fromStorage(Object? rawValue) {
    if (rawValue is! Map) {
      return const ColoringProgressData.empty();
    }

    final normalized = Map<String, dynamic>.from(rawValue);
    final fillsCandidate = normalized['fills'] ?? normalized['regionFills'];
    final strokesCandidate = normalized['brushStrokes'];

    if (fillsCandidate == null && strokesCandidate == null) {
      return ColoringProgressData(
        regionFills: Map<String, String>.from(
          rawValue.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ),
        ),
        brushStrokes: const <BrushStrokeData>[],
      );
    }

    final fills = fillsCandidate is Map
        ? Map<String, String>.from(
            fillsCandidate.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            ),
          )
        : const <String, String>{};

    final strokes = <BrushStrokeData>[];
    if (strokesCandidate is List) {
      for (final entry in strokesCandidate.whereType<Map>()) {
        try {
          strokes.add(
            BrushStrokeData.fromStorage(Map<String, dynamic>.from(entry)),
          );
        } on FormatException {
          // Ignore invalid stored strokes to keep older progress loadable.
        }
      }
    }

    return ColoringProgressData(
      regionFills: fills,
      brushStrokes: List<BrushStrokeData>.unmodifiable(strokes),
    );
  }

  Map<String, dynamic> toStorage() {
    return <String, dynamic>{
      'fills': regionFills,
      'brushStrokes': brushStrokes
          .map((stroke) => stroke.toStorage())
          .toList(growable: false),
    };
  }
}

class BrushStrokeData {
  const BrushStrokeData({
    required this.color,
    required this.width,
    required this.points,
  });

  final Color color;
  final double width;
  final List<Offset> points;

  BrushStrokeData copyWith({
    Color? color,
    double? width,
    List<Offset>? points,
  }) {
    return BrushStrokeData(
      color: color ?? this.color,
      width: width ?? this.width,
      points: points ?? this.points,
    );
  }

  factory BrushStrokeData.fromStorage(Map<String, dynamic> rawValue) {
    final colorValue = rawValue['color'];
    final widthValue = rawValue['width'];
    final pointsValue = rawValue['points'];

    if (colorValue is! String || pointsValue is! List) {
      throw const FormatException('Invalid brush stroke data.');
    }

    final color = ColorCodec.fromStorage(colorValue);
    if (color == null) {
      throw const FormatException('Invalid brush stroke color.');
    }

    final flattened = pointsValue
        .map((value) => value is num ? value.toDouble() : double.nan)
        .toList(growable: false);
    if (flattened.length < 2 || flattened.length.isOdd) {
      throw const FormatException('Invalid brush stroke points.');
    }

    final points = <Offset>[];
    for (var index = 0; index < flattened.length; index += 2) {
      final dx = flattened[index];
      final dy = flattened[index + 1];
      if (!dx.isFinite || !dy.isFinite) {
        throw const FormatException('Invalid brush stroke coordinates.');
      }
      points.add(Offset(dx, dy));
    }

    return BrushStrokeData(
      color: color,
      width: widthValue is num ? widthValue.toDouble() : 12,
      points: List<Offset>.unmodifiable(points),
    );
  }

  Map<String, dynamic> toStorage() {
    final flattenedPoints = <double>[];
    for (final point in points) {
      flattenedPoints
        ..add(point.dx)
        ..add(point.dy);
    }

    return <String, dynamic>{
      'color': ColorCodec.toStorage(color),
      'width': width,
      'points': flattenedPoints,
    };
  }
}
