import 'package:flutter/material.dart';

class PaintColorOption {
  const PaintColorOption({
    required this.name,
    required this.color,
  });

  final String name;
  final Color color;
}

class AppPalette {
  AppPalette._();

  static const Color background = Color(0xFFF7F1E6);
  static const Color backgroundAccent = Color(0xFFEAF3E4);
  static const Color surface = Color(0xFFFFFBF5);
  static const Color surfaceMuted = Color(0xFFF1E6D8);
  static const Color ink = Color(0xFF2F2622);
  static const Color outline = Color(0xFF1F1815);
  static const Color accent = Color(0xFF5A8A5E);
  static const Color accentSoft = Color(0xFFDCEBD8);
  static const Color unfilledRegion = Color(0xFFFFFCF5);

  static const List<PaintColorOption> paintOptions = <PaintColorOption>[
    PaintColorOption(name: 'Rot', color: Color(0xFFE45858)),
    PaintColorOption(name: 'Dunkelrot', color: Color(0xFFB83C3C)),
    PaintColorOption(name: 'Orange', color: Color(0xFFF29B38)),
    PaintColorOption(name: 'Dunkelorange', color: Color(0xFFE36D2B)),
    PaintColorOption(name: 'Gelb', color: Color(0xFFF1D34F)),
    PaintColorOption(name: 'Haut Hell', color: Color(0xFFF6D7C3)),
    PaintColorOption(name: 'Haut Warm', color: Color(0xFFE9B894)),
    PaintColorOption(name: 'Haut Mittel', color: Color(0xFFC98A62)),
    PaintColorOption(name: 'Haut Dunkel', color: Color(0xFF8A5A3C)),
    PaintColorOption(name: 'Hellgrün', color: Color(0xFFB7D957)),
    PaintColorOption(name: 'Grün', color: Color(0xFF68B85B)),
    PaintColorOption(name: 'Dunkelgrün', color: Color(0xFF3E9A4F)),
    PaintColorOption(name: 'Türkis', color: Color(0xFF3CA7A6)),
    PaintColorOption(name: 'Hellblau', color: Color(0xFF3DB8D4)),
    PaintColorOption(name: 'Blau', color: Color(0xFF4F7FD9)),
    PaintColorOption(name: 'Dunkelblau', color: Color(0xFF355BBE)),
    PaintColorOption(name: 'Lila', color: Color(0xFF9461D8)),
    PaintColorOption(name: 'Violett', color: Color(0xFF744FC6)),
    PaintColorOption(name: 'Rosa', color: Color(0xFFE480B0)),
    PaintColorOption(name: 'Pink', color: Color(0xFFC85A97)),
    PaintColorOption(name: 'Braun', color: Color(0xFFA37446)),
    PaintColorOption(name: 'Grau', color: Color(0xFF8B9199)),
    PaintColorOption(name: 'Schwarz', color: Color(0xFF1A1A1A)),
    PaintColorOption(name: 'Weiß', color: Color(0xFFFFFFFF)),
  ];

  static List<Color> get paintColors =>
      paintOptions.map((option) => option.color).toList(growable: false);

  static PaintColorOption colorOptionFor(Color color) {
    for (final option in paintOptions) {
      if (option.color.toARGB32() == color.toARGB32()) {
        return option;
      }
    }

    return PaintColorOption(name: 'Unbekannt', color: color);
  }
}
