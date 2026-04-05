import 'package:flutter/material.dart';

import '../../../core/constants/app_palette.dart';

class ColorPalette extends StatelessWidget {
  const ColorPalette({
    super.key,
    required this.options,
    required this.selectedColor,
    required this.onColorSelected,
  });

  final List<PaintColorOption> options;
  final Color selectedColor;
  final ValueChanged<Color> onColorSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final option in options)
          _PaletteButton(
            option: option,
            isSelected: option.color == selectedColor,
            onTap: () => onColorSelected(option.color),
          ),
      ],
    );
  }
}

class _PaletteButton extends StatelessWidget {
  const _PaletteButton({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final PaintColorOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = option.color;
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
            ? Colors.white
            : AppPalette.outline;

    return Tooltip(
      message: option.name,
      child: Semantics(
        label: option.name,
        button: true,
        selected: isSelected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSelected ? AppPalette.outline : Colors.white,
                width: isSelected ? 3 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: isSelected
                ? Icon(
                    Icons.check_rounded,
                    color: checkColor,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
