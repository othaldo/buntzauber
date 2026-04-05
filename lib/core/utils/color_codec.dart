import 'package:flutter/material.dart';

class ColorCodec {
  ColorCodec._();

  static String toStorage(Color color) {
    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
    return '#${hex.toUpperCase()}';
  }

  static Color? fromStorage(String rawColor) {
    final normalized = rawColor.replaceFirst('#', '');
    if (normalized.length != 6) {
      return null;
    }

    final value = int.tryParse('FF$normalized', radix: 16);
    if (value == null) {
      return null;
    }

    return Color(value);
  }
}
