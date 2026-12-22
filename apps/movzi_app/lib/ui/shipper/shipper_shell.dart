import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/destination_bar.dart';
import 'payments_screen.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/account_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'request/request_flow_screen.dart';

/// The personal app's shell: four destinations and the booking action.
///
/// Booking used to be a small outlined button in the corner of the home header,
/// which is the worst place on a phone for the one commercial action this app
/// exists for. It is now the middle of the bar, in brand lime, and the corner
/// button is gone (Hassan, section 2).
class ShipperShell extends ConsumerStatefulWidget {
  const ShipperShell({super.key});

  @override
  ConsumerState<ShipperShell> createState() => _ShipperShellState();
}

class _ShipperShellState extends ConsumerState<ShipperShell> {
  _ShipperPage _page = _ShipperPage.home;

  /// A second press while the booking flow is open must not stack a second
  /// copy of it: the disc stays under the thumb for the whole animation.
  bool _booking = false;

  Future<void> _book() async {
    if (_booking) return;
    _booking = true;
    try {
      await Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (_) => const RequestFlowScreen()));
    } finally {
      _booking = false;
    }
    if (!mounted) return;
    // Whatever was booked is now a move: the tab the person returns to shows
    // it, and so does the one they book from next time.
    await ref.read(shipperJobsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DestinationShell(
        index: _page.index,
        select: (i) => setState(() => _page = _ShipperPage.values[i]),
        centerAction: (label: l.newMove, icon: Icons.add_rounded, onPressed: _book),
        pages: [
          (
            icon: Icons.home_rounded,
            label: l.navHome,
            screen: ShipperHomeScreen(
                visible: _page == _ShipperPage.home,
                onOpenHistory: () => setState(() => _page = _ShipperPage.jobs))
          ),
          (
            icon: Icons.receipt_long_rounded,
            label: l.navJobs,
            screen: HistoryScreen(onNewMove: _book)
          ),
          (
            // A shipper has no balance to hold: this tab is what he paid and
            // what is still running, so it is named for that, not for a wallet.
            icon: Icons.account_balance_wallet_rounded,
            label: l.myPayments,
            screen: PaymentsScreen(onBook: _book)
          ),
          (
            icon: Icons.person_rounded,
            label: l.myAccountTitle,
            screen: const AccountScreen(isDriver: false)
          ),
        ]);
  }
}

enum _ShipperPage { home, jobs, wallet, account }
