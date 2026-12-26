import 'package:movzi_app/core/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/ui/shared/desktop_patterns.dart';

void main() {
  for (final mode in ['form', 'summary', 'empty', 'switching', 'switchingEmpty']) {
    testWidgets('wheel on $mode at 1280x720', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget page(int id) => MaterialApp(
          home: Scaffold(
              body: FormPage(
                  body: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: ListView(key: ValueKey(id), children: const [SizedBox(height: 2300)])),
                  aside: SingleChildScrollView(
                      child: SizedBox(
                          height: (mode == 'empty' || mode == 'switchingEmpty') ? 160 : 1900,
                          width: 340)),
                  action: const SizedBox(height: 60))));
      await tester.pumpWidget(page(1));
      await tester.pumpAndSettle();
      final pos = tester
          .state<ScrollableState>(
              find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)))
          .position;
      final right = tester
          .state<ScrollableState>(find.descendant(
              of: find.byType(SingleChildScrollView), matching: find.byType(Scrollable)))
          .position;
      final pointer = TestPointer(3, PointerDeviceKind.mouse);
      final coords = mode == 'form'
          ? const Offset(350, 210)
          : Offset(1000, (mode == 'empty' || mode == 'switchingEmpty') ? 400 : 90);
      await tester.sendEventToBinding(pointer.hover(coords));
      await tester.pump();
      if (mode.startsWith('switching')) {
        await tester.pumpWidget(page(2));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
      await tester.pump();

      expect(tester.takeException(), isNull);
      if (mode == 'switchingEmpty') {
        await tester.pumpAndSettle();
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
        await tester.pump();
        final next = tester
            .state<ScrollableState>(
                find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)))
            .position;
        expect(next.pixels, 100);
      }
      if (mode == 'form' || mode == 'empty') expect(pos.pixels, 100);
      if (mode == 'summary' || mode == 'switching') {
        expect(right.pixels, 100);
        expect(pos.pixels, 0);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }
}
