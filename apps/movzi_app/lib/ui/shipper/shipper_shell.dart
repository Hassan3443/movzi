import 'package:movzi_app/core/material.dart';

import '../shared/destination_bar.dart';
import 'payments_screen.dart';
import '../../l10n/app_localizations.dart';
import '../shared/account_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'request/request_flow_screen.dart';

class ShipperShell extends StatefulWidget {
  const ShipperShell({super.key});

  @override
  State<ShipperShell> createState() => _ShipperShellState();
}

class _ShipperShellState extends State<ShipperShell> {
  _ShipperPage _page = _ShipperPage.home;
  void _book() => Navigator.of(context)
      .push<void>(MaterialPageRoute<void>(builder: (_) => const RequestFlowScreen()));
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DestinationShell(
        index: _page.index,
        select: (i) => setState(() => _page = _ShipperPage.values[i]),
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
            label: l.accountTitle,
            screen: const AccountScreen(isDriver: false)
          ),
        ]);
  }
}

enum _ShipperPage { home, jobs, wallet, account }
