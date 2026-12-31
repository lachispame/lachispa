import 'package:flutter/material.dart';

/// Dark ink for text on light status colors (for example a light success
/// green), where white would not be readable.
const Color readableDarkForeground = Color(0xFF111827);

/// White text unless [background] is too light for it: below a 3.5:1
/// contrast ratio against white (for example the success green in most themes
/// or the Dark theme's error red) the dark foreground is used instead.
///
/// Use it for text or icons painted on a status color, whose lightness varies
/// by theme; accent backgrounds already have `accentForeground`.
Color readableForegroundOn(Color background) {
  final contrastWithWhite = 1.05 / (background.computeLuminance() + 0.05);
  return contrastWithWhite < 3.5 ? readableDarkForeground : Colors.white;
}
