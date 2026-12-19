import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/responsive_sheet.dart';

/// The same content is a bottom sheet on a phone and a centred dialog on a wide
/// window. The breakpoint branch had never been seen: the browser harness
/// reports 800 logical pixels whatever the window size, so the wide branch could
/// only be reached here.
Future<void> _open(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showSheet<void>(
              context,
              builder: (BuildContext context) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('sheet body'),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a phone gets a bottom sheet', (WidgetTester tester) async {
    await _open(tester, const Size(414, 896));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('sheet body'), findsOneWidget);
  });

  testWidgets('a wide window gets a centred dialog at a reading width',
      (WidgetTester tester) async {
    await _open(tester, const Size(1440, 900));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('sheet body'), findsOneWidget);

    // Centred, and no wider than the reading width the sheet allows itself.
    // Dialog's own rect is the whole inset area; the surface is the Material
    // inside it, which is the thing a reader sees.
    final Rect box = tester.getRect(find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first);
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(box.width, lessThanOrEqualTo(560));
    expect((box.center.dx - screen.width / 2).abs(), lessThan(1.0));
    // It sits in the window rather than pinned to the bottom edge.
    expect(screen.height - box.bottom, greaterThan(24));
  });
}
