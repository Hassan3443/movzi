import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/data/api/api_client.dart';
import 'package:movzi_app/data/repositories/ops_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/ops/ops_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Approving a driver's papers is a statement that someone looked at them. When
/// a paper never loads, the screen says so and asks once before approving - and
/// then lets it through, because a file that will not download must not trap a
/// driver.
///
/// The images in this test are unreachable on purpose: the test binding's HTTP
/// client fails every request, which is exactly the state the real screen hits
/// when the upload store is down.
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

Future<void> _open(WidgetTester tester, {required Future<void> Function() onApprove}) async {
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
  testWidgets('approving with a paper that never loaded asks first', (WidgetTester tester) async {
    int approvals = 0;
    await _open(tester, onApprove: () async => approvals++);

    final AppLocalizations l =
        AppLocalizations.of(tester.element(find.byType(OpsReviewScreen)));
    expect(find.text(l.opsPaperUnavailable), findsWidgets);

    await tester.tap(find.text(l.opsApprove));
    await tester.pumpAndSettle();

    // The question names the paper, and nothing has been approved yet.
    expect(find.textContaining(l.docIdFront), findsWidgets);
    expect(find.text(l.opsApproveUnseenGo), findsOneWidget);
    expect(approvals, 0);

    // Cancelling leaves the submission untouched.
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(approvals, 0);

    // Asking again and going through does approve: the gate is one sentence,
    // not a wall.
    await tester.tap(find.text(l.opsApprove));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.opsApproveUnseenGo));
    await tester.pumpAndSettle();
    expect(approvals, 1);
  });
}
