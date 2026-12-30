import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/theme/app_tokens.dart';
import 'package:lachispa/theme/readable_foreground.dart';
import 'package:lachispa/theme/themes.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // Text on statusHealthy: the success snackbar and the voucher "claimed"
  // dialog's Continue button. Pizza Day's basil green is dark and needs
  // white; the other themes' light greens need dark ink (#193). On `main` the
  // dialog used textPrimary: 1.74:1 in LaChispa and Dark, 2.73:1 in Pizza Day.
  final expected = <(String, AppTokens, Color)>[
    ('LaChispa', chispaTokens, readableDarkForeground),
    ('Light', lightTokens, readableDarkForeground),
    ('Dark', darkTokens, readableDarkForeground),
    ('Pizza Day', pizzaDayTokens, Colors.white),
  ];
  for (final (name, tokens, ink) in expected) {
    test('text on statusHealthy is readable in $name', () {
      final fg = readableForegroundOn(tokens.statusHealthy);
      expect(fg, ink);
      expect(_contrast(fg, tokens.statusHealthy), greaterThanOrEqualTo(4.5));
    });
  }
}
