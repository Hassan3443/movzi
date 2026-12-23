import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/api/api_exception.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shipper/rating_screen.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// A rating the customer never gave is worse than no rating: the driver's record
/// would carry the app's default. These tests hold the screen to that.
void main() {
  testWidgets('the rating opens with no stars and a dead submit', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        jobRepositoryProvider.overrideWithValue(_Repo()),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: <Locale>[Locale('ar'), Locale('en')],
        home: RatingScreen(jobId: 'job_1'),
      ),
    ));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(RatingScreen));
    final AppLocalizations l10n = AppLocalizations.of(context);

    // Nothing chosen yet.
    expect(find.text(l10n.pickStars), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);

    // And the button waits for a choice.
    final PrimaryActionButton button =
        tester.widget<PrimaryActionButton>(find.byType(PrimaryActionButton));
    expect(button.onPressed, isNull);

    // A pick wakes it.
    await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
    expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    final PrimaryActionButton after =
        tester.widget<PrimaryActionButton>(find.byType(PrimaryActionButton));
    expect(after.onPressed, isNotNull);
  });
}

class _Repo extends Fake implements JobRepository {
  @override
  Future<Job> getJob(String id) async => throw const ApiException(
        failure: ApiFailure.network, code: 'network', message: 'offline');
}
