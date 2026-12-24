import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/config/vehicle_classes.dart';
import 'package:movzi_app/core/formatting/money_format.dart';
import 'package:movzi_app/core/material.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/core/theme/tokens.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';
import 'package:movzi_app/ui/shared/vehicle_class_icon.dart';

void main() {
  test('preserves the old pickup and does not round fractional capacity up', () {
    expect(VehicleCatalog.all.map((v) => v.code), ['V0', 'V1', 'V4', 'V2', 'V3']);
    expect(VehicleCatalog.byCode('pickup')?.code, 'V1');
    expect(VehicleCatalog.byCode('dabbaba')?.arabicName, 'دبابة');
    expect(MoneyFormat.volume(VehicleCatalog.tricycle.volumeM3), '0.75');
    expect(MoneyFormat.volume(VehicleCatalog.dabbaba.volumeM3), '4');
  });

  testWidgets('both themes keep a visible outline and a raised enabled action', (tester) async {
    for (final theme in [AppTheme.shipper(), AppTheme.driver()]) {
      final border = theme.inputDecorationTheme.enabledBorder!;
      expect(border.borderSide.color, AppColors.outline);
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(children: [
              for (final v in VehicleCatalog.all) VehicleClassIcon(code: v.code),
              PrimaryActionButton(label: 'التالي', onPressed: () {}),
            ]),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final action = find.descendant(
        of: find.byType(PrimaryActionButton), matching: find.byType(Material),
      );
      expect(tester.widget<Material>(action.first).elevation, greaterThan(0));
      expect(tester.takeException(), isNull);
    }
  });
}
