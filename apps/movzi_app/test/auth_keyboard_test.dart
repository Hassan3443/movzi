import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sign-in screen on a phone, with the keyboard.
///
/// The keyboard arriving is a layout change, and a layout change is how the
/// field lost the connection it had just opened: the page dropped the
/// illustration and the consent line from its column, the form moved up, the
/// field was rebuilt, and the keyboard closed on a screen that was already
/// focused. These tests hold that shut.
Widget _app({Locale locale = const Locale('ar'), double scale = 1.0}) => ProviderScope(
      child: MaterialApp(
        locale: locale,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.shipper(),
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: const LoginScreen(showDemoDoor: true),
          ),
        ),
      ),
    );

Future<void> _boot(WidgetTester tester,
    {Size size = const Size(360, 780), double scale = 1.0}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(scale: scale));
  await tester.pumpAndSettle();
}

/// The consent paragraph on screen.
Finder _consent(AppLocalizations l10n) => find.byWidgetPredicate(
      (Widget w) =>
          w is RichText &&
          _plain(w.text.toPlainText()).contains(_plain(l10n.authTermsPrefix.trim())) &&
          _plain(w.text.toPlainText()).contains(_plain(l10n.authPrivacy)),
      description: 'the consent paragraph',
    );

/// The paragraph as a reader sees it.
///
/// The policy names are held together with non-breaking spaces so a line cannot
/// break inside one. Whether `toPlainText()` hands those back as U+00A0 or folds
/// them to a space differs between Flutter versions, so the comparison does the
/// folding itself: the guard must fail on a real regression, not on an SDK.
String _plain(String text) => text.replaceAll('\u00A0', ' ');

/// The app's own faces, loaded the way the shot suite loads them. Without them
/// the test engine draws every character at one em, so a line that fits on a
/// phone measures far too wide here and the layout under test is not the one
/// the phone shows.
Future<void> _faces() async {
  Future<void> load(String family, List<String> files) async {
    final FontLoader loader = FontLoader(family);
    for (final String f in files) {
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Noto Sans Arabic', <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-Medium.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]);
  await load('Tajawal', <String>[
    'assets/fonts/Tajawal-Regular.ttf',
    'assets/fonts/Tajawal-Medium.ttf',
    'assets/fonts/Tajawal-Bold.ttf',
    'assets/fonts/Tajawal-ExtraBold.ttf',
  ]);
}

void main() {
  setUpAll(_faces);

  testWidgets('tapping the number opens the keyboard, and the keyboard stays open',
      (WidgetTester tester) async {
    await _boot(tester);
    final Finder field = find.byType(TextField);
    expect(field, findsOneWidget);

    await tester.tap(field);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue,
        reason: 'the tap on the field should open the keyboard');

    // The platform now reports the keyboard, which is what resizes the page.
    final Element before = tester.element(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    expect(identical(before, tester.element(field)), isTrue,
        reason: 'the field must survive the keyboard appearing, not be rebuilt');
    expect(tester.testTextInput.isVisible, isTrue,
        reason: 'the keyboard closed itself when the page made room for it');
    expect(FocusManager.instance.primaryFocus?.hasFocus, isTrue);

    // And it is still a working field: typing lands in it.
    tester.testTextInput.enterText('01012345678');
    await tester.pump();
    expect(find.text('010 1234 5678'), findsOneWidget);
  });

  testWidgets('the consent line is one paragraph, so nothing is stranded or split',
      (WidgetTester tester) async {
    await _boot(tester);
    final AppLocalizations l10n = AppLocalizations.of(tester.element(find.byType(LoginScreen)));

    final Finder paragraph = find.byWidgetPredicate(
      (Widget w) =>
          w is RichText &&
          _plain(w.text.toPlainText()).contains(_plain(l10n.authTermsPrefix.trim())) &&
          _plain(w.text.toPlainText()).contains(_plain(l10n.authPrivacy)),
      description: 'one paragraph carrying the whole consent line',
    );
    expect(paragraph, findsOneWidget);

    // The conjunction and the policy's name live in that one paragraph, not in
    // boxes of their own that a narrow phone can break apart.
    expect(find.text(l10n.authPrivacy), findsNothing);
    expect(find.text(l10n.authTerms), findsNothing);

    // Both links are still links.
    final RichText text = tester.widget<RichText>(paragraph);
    final List<InlineSpan> spans = <InlineSpan>[];
    text.text.visitChildren((InlineSpan span) {
      spans.add(span);
      return true;
    });
    final List<TextSpan> links = spans
        .whereType<TextSpan>()
        .where((TextSpan s) => s.recognizer is TapGestureRecognizer)
        .toList();
    expect(links.length, 2, reason: 'both the terms and the policy open their document');
    for (final TextSpan link in links) {
      expect(link.style?.decoration, TextDecoration.underline);
      // Read the span, not the paragraph: a plain space inside a link's label is
      // a break opportunity, and a break there is what put half a policy name on
      // one line and half on the next. The held form is the fix, so this fails if
      // the holding goes away.
      expect(link.text, isNotNull);
      expect(link.text!.contains(' '), isFalse,
          reason: '«${link.text}» still has a space a line can break at');
      expect(link.text!.contains('\u00A0'), isTrue,
          reason: '«${link.text}» is not held together');
    }
  });

  testWidgets('the consent line fits without breaking a link label in two',
      (WidgetTester tester) async {
    await _boot(tester, size: const Size(320, 640));
    final Finder paragraph = find.byWidgetPredicate(
      (Widget w) => w is RichText && _plain(w.text.toPlainText()).contains('سياسة الخصوصية'),
      description: 'the consent paragraph',
    );
    expect(paragraph, findsOneWidget);
    // One paragraph of at most three lines at 320: the point is that it wraps as
    // a sentence. The screenshot goldens carry the pixels.
    final Size size = tester.getSize(paragraph);
    expect(size.height, lessThan(80));
  });

  testWidgets('the two policy names sit on one line, and the break falls before them',
      (WidgetTester tester) async {
    // He circled this: «شروط الاستخدام» ended line one and «وسياسة الخصوصية» was
    // alone on line two, which reads as two separate statements. They are one
    // phrase - the two policies the button accepts - so the sentence breaks
    // before it, not inside it.
    await _boot(tester);
    final AppLocalizations l10n = AppLocalizations.of(tester.element(find.byType(LoginScreen)));
    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(_consent(l10n));

    // The offsets in the drawn text, which carries the non-breaking spaces.
    final String drawn = paragraph.text.toPlainText();
    final String terms = l10n.authTerms.replaceAll(' ', '\u00A0');
    final String privacy = l10n.authPrivacy.replaceAll(' ', '\u00A0');
    final int termsAt = drawn.indexOf(terms);
    final int privacyAt = drawn.indexOf(privacy);
    expect(termsAt, greaterThanOrEqualTo(0));
    expect(privacyAt, greaterThanOrEqualTo(0));

    final List<TextBox> termsBoxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: termsAt, extentOffset: termsAt + terms.length));
    final List<TextBox> privacyBoxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: privacyAt, extentOffset: privacyAt + privacy.length));
    expect(termsBoxes.length, 1, reason: 'a policy name must not be split across lines');
    expect(privacyBoxes.length, 1, reason: 'a policy name must not be split across lines');
    expect(termsBoxes.first.top, privacyBoxes.first.top,
        reason: 'the two policy names belong on the same line');

    // And when the sentence needs a second line, the break is the one before the
    // phrase: the lead-in ends on an earlier line than the names do.
    final int prefixAt = drawn.indexOf(l10n.authTermsPrefix.trimRight());
    expect(prefixAt, greaterThanOrEqualTo(0));
    final List<TextBox> prefixBoxes = paragraph.getBoxesForSelection(TextSelection(
        baseOffset: prefixAt, extentOffset: prefixAt + l10n.authTermsPrefix.trimRight().length));
    final bool oneLine = prefixBoxes.first.top == termsBoxes.first.top;
    if (!oneLine) {
      expect(prefixBoxes.last.top, lessThan(termsBoxes.first.top),
          reason: 'the sentence breaks before the two names, not between them');
    }
  });

  testWidgets('with the text scaled right up the line wraps instead of clipping',
      (WidgetTester tester) async {
    // The phrase cannot fit a 320-wide page at twice the text size. Holding it
    // together there would push it off the edge, so the break comes back - what
    // must never happen is a clipped or overflowing consent line.
    await _boot(tester, size: const Size(320, 780), scale: 2.0);
    expect(tester.takeException(), isNull);
    final AppLocalizations l10n = AppLocalizations.of(tester.element(find.byType(LoginScreen)));
    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(_consent(l10n));
    expect(paragraph.size.width, lessThanOrEqualTo(320.0));
    final String drawn = paragraph.text.toPlainText();
    expect(_plain(drawn), contains(_plain(l10n.authPrivacy)));
    expect(_plain(drawn), contains(_plain(l10n.authTerms)));
  });
}
