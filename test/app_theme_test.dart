import 'package:et_procom_client/src/models/app_mode.dart';
import 'package:et_procom_client/src/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('AppTheme generates dynamic Material You themes per edition', () {
    for (final brightness in <Brightness>[Brightness.light, Brightness.dark]) {
      final themes = <ClientEdition, ThemeData>{
        for (final edition in ClientEdition.values)
          edition: brightness == Brightness.light
              ? AppTheme.light(edition: edition)
              : AppTheme.dark(edition: edition),
      };

      for (final entry in themes.entries) {
        final theme = entry.value;
        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, brightness);
        final cardShape = theme.cardTheme.shape;
        expect(cardShape, isA<RoundedRectangleBorder>());
        expect(
          (cardShape! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(24),
        );
      }

      final primaries = themes.values
          .map((t) => t.colorScheme.primary)
          .toSet();
      final primaryContainers = themes.values
          .map((t) => t.colorScheme.primaryContainer)
          .toSet();
      expect(primaries.length, ClientEdition.values.length);
      expect(primaryContainers.length, ClientEdition.values.length);
    }
  });
}
