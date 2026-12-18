import 'package:material_ui/material_ui.dart';
import 'package:notes/theme/app_theme.dart';

/// Compact square-swatch selector for choosing a note's background color.
class NoteColorPicker extends StatelessWidget {
  final int selectedColor;
  final ValueChanged<int> onColorSelected;

  const NoteColorPicker({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tokens = MonochromeTokens.of(context);
    final activeSwatch = NotePalette.swatchFor(selectedColor);

    return Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final swatch in NotePalette.swatches)
          Tooltip(
            message: swatch.label,
            child: Semantics(
              label: '${swatch.label} background',
              selected: activeSwatch.index == swatch.index,
              button: true,
              child: InkWell(
                onTap: () => onColorSelected(swatch.index),
                borderRadius: BorderRadius.circular(6),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: swatch.backgroundFor(brightness),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: activeSwatch.index == swatch.index
                          ? tokens.accent
                          : tokens.strongBorder,
                      width: activeSwatch.index == swatch.index ? 1.8 : 1,
                    ),
                  ),
                  child: activeSwatch.index == swatch.index
                      ? Icon(
                          Icons.check,
                          size: 14,
                          color: tokens.textPrimary,
                        )
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
