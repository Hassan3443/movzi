import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/core/theme/tokens.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';

/// Audit page 4: a row's name and a section's name were the same 19 bold, and a
/// button kept one height however large the text got.
void main() {
  // Both bundled faces have to keep the two levels apart: the swap must not be a
  // step back to one rank.
  for (final String family in <String>[
    AppTypography.familyTajawal,
    AppTypography.familyNoto,
  ]) {
    test('a row title is a step below a section title in $family', () {
      for (final TextTheme t in <TextTheme>[
        AppTypography.shipper(family: family),
        AppTypography.driver(family: family),
      ]) {
        final double? section = t.titleLarge?.fontSize;
        final double? row = t.titleMedium?.fontSize;
        expect(section, isNotNull);
        expect(row, isNotNull);
        expect(row! < section!, isTrue,
            reason: 'titleMedium ($row) must rank below titleLarge ($section)');
      }
    });
  }

  for (final String family in <String>[
    AppTypography.familyTajawal,
    AppTypography.familyNoto,
  ]) {
  testWidgets('the primary button grows with the text scale in $family', (WidgetTester tester) async {
    Future<double> heightAt(double scale) async {
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: ThemeData(
            fontFamily: family,
            extensions: const <ThemeExtension<dynamic>>[
              MovziLayout(screenPadding: 16, touch: 48),
            ],
          ),
          home: Scaffold(
            body: Center(
              child: PrimaryActionButton(label: 'تأكيد الاستلام', onPressed: () {}),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(PrimaryActionButton)).height;
    }

    final double normal = await heightAt(1);
    final double large = await heightAt(2);
    expect(large > normal, isTrue,
        reason: 'at 200% the button was $large against $normal at 100%');
  });
  }
}
