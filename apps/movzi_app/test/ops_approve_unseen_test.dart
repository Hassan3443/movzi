import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/data/api/api_client.dart';
import 'package:movzi_app/data/repositories/ops_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/ops/ops_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Approving a driver's papers is a statement that someone looked at them. The audit
/// (page 11) found the screen let a reviewer approve while a paper had never opened.
/// There is no "approve anyway" any more: while a paper is unread the approval stays
/// disabled, and the one action left is to fetch it again - or reject it with a reason.
///
/// The images in this test are unreachable on purpose: the test binding's HTTP client
/// fails every request, which is exactly the state the real screen hits when the
/// upload store is down.
KycSubmission _submission() => KycSubmission(
      driverId: 'usr_drv_sayed',
      name: 'Sayed Ibrahim',
      phone: '+201000000024',
      plate: 'GIZ 5561',
      vehicleCode: 'V2',
      status: 'submitted',
      submittedAt: DateTime.utc(2026, 12, 16, 23, 39),
      documents: <String, String?>{
        'idFront': '/public/proof/kyc-sayed-1.png',
        'idBack': '/public/proof/kyc-sayed-2.png',
      },
    );

Future<void> _open(WidgetTester tester, {required Future<void> Function(List<String>) onApprove}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(414, 896);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      apiClientProvider.overrideWithValue(ApiClient(
        baseUrl: 'http://127.0.0.1:1/api/v1',
        token: () => null,
      )),
    ],
    child: MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: OpsReviewScreen(
        submission: _submission(),
        busy: () => false,
        onApprove: onApprove,
        onReject: (String reason, String? paper) async {},
      ),
    ),
  ));
  // The images fail, the error builders run, and the post-frame callback that
  // records them lands on the next pump.
  await tester.pumpAndSettle();
  await tester.pump();
}

void main() {
  testWidgets('a paper that never loaded blocks the approval', (WidgetTester tester) async {
    final List<List<String>> approvals = <List<String>>[];
    await _open(tester, onApprove: (List<String> papers) async => approvals.add(papers));

    final AppLocalizations l = AppLocalizations.of(tester.element(find.byType(OpsReviewScreen)));
    expect(find.text(l.opsPaperUnavailable), findsWidgets);

    // The approval is disabled, not a question: no "go anyway" path exists.
    final Finder approveButton = find.widgetWithText(FilledButton, l.opsApprove);
    await tester.scrollUntilVisible(approveButton, 220,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(approveButton).onPressed, isNull);

    // Tapping it changes nothing.
    await tester.tap(approveButton, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(approvals, isEmpty);

    // The retry is offered in its place, and it asks the papers to be fetched again.
    // Named for what it does: the review asked for «إعادة تحميل المستند» where
    // «اعتمد برضه» used to sit.
    await tester.scrollUntilVisible(find.text(l.opsReloadDoc), -150,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(find.ancestor(
        of: find.text(l.opsReloadDoc),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton))).onPressed, isNotNull);
    await tester.tap(find.text(l.opsReloadDoc));
    await tester.pumpAndSettle();
    expect(approvals, isEmpty);
  });
}
