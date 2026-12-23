import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/product.dart';
import '../../core/theme/tokens.dart';
import '../../data/state/session_controller.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shipper/shipper_shell.dart';
import 'business_onboarding_screen.dart';
import 'business_shell.dart';

/// Where a signed-in customer lands.
///
/// The order is deliberate:
///   1. a company is the active workspace -> the business shell
///   2. an account created a moment ago and never answered the question ->
///      "هتستخدم موڤزي في إيه؟" once, then never again
///   3. everyone else -> the customer app they already know
///
/// An existing customer is never interrupted by the question, and a failed
/// business lookup never blocks the customer app: if the workspace list cannot
/// be read, the person gets their moves, not a spinner.
class BusinessChoiceGate extends ConsumerStatefulWidget {
  const BusinessChoiceGate({super.key});

  @override
  ConsumerState<BusinessChoiceGate> createState() => _BusinessChoiceGateState();
}

class _BusinessChoiceGateState extends ConsumerState<BusinessChoiceGate> {
  bool? _askChoice;

  /// The phone the answer was read for. The session restores asynchronously, so
  /// the first frame has no user: reading the flag before it arrives would read
  /// it under the wrong key, and a brand-new account would never be asked.
  String? _readFor;

  String? get _phone => ref.read(sessionProvider).user?.phone;
  String get _answerKey => 'movzi.choice.$_phone';
  String get _newKey => 'movzi.newAccount.$_phone';

  Future<void> _readFlags(String phone) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool isNew = prefs.getBool('movzi.newAccount.$phone') ?? false;
    final bool answered = prefs.getBool('movzi.choice.$phone') ?? false;
    if (!mounted || _readFor != phone) return;
    setState(() => _askChoice = isNew && !answered);
  }

  Future<void> _remember() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_answerKey, true);
    await prefs.remove(_newKey);
    if (mounted) setState(() => _askChoice = false);
  }

  @override
  Widget build(BuildContext context) {
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    if (workspace.isBusiness) {
      // The key is the workspace and the role in it. Changing company, or having
      // your role changed inside one, remounts the whole business shell: every
      // screen loads its own data in initState, so without this the previous
      // role's numbers stay on screen until something happens to refresh them.
      // This is the client half of "clear role-specific cached data"; the server
      // half is that the next request is refused if the membership is gone.
      return BusinessShell(
        key: ValueKey<String>(
          '${workspace.activeOrganizationId}:${workspace.active?.role ?? 'unknown'}',
        ),
      );
    }
    final String? phone = ref.watch(sessionProvider).user?.phone;
    if (phone == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_readFor != phone) {
      _readFor = phone;
      _askChoice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _readFlags(phone));
      return const Center(child: CircularProgressIndicator());
    }
    if (_askChoice == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_askChoice!) {
      return const ShipperShell();
    }
    return BusinessChoiceScreen(
      onChosen: (BusinessChoice choice) async {
        await _remember();
        if (choice == BusinessChoice.personal || !mounted || !context.mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => BusinessOnboardingScreen(
              onCreated: (_) {
                Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
              },
              onCancel: () => Navigator.of(context).pop(),
            ),
          ),
        );
      },
    );
  }
}

/// What someone sees when they opened the wrong MOVZI.
///
/// It says which app this is and which one they need, and offers the one thing
/// it can actually do: sign out, so the right account is used in the right
/// install. It never shows a screen the account is not entitled to, which is the
/// point of splitting the apps in the first place.
class WrongAppScreen extends ConsumerWidget {
  const WrongAppScreen({required this.expected, super.key});

  final MovziProduct expected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String thisApp = Product.appName;
    final String needed = expected == MovziProduct.driver
        ? 'MOVZI Driver'
        : expected == MovziProduct.customer
            ? 'MOVZI'
            : 'MOVZI Operations';
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.phonelink_lock_rounded,
                    size: 56, color: AppColors.deepGreen),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.wrongAppTitle(thisApp),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.wrongAppBody(needed),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton(
                  onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                  child: Text(l10n.logout),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
