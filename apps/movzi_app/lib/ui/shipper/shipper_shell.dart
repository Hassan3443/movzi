import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../shared/account_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'request/request_flow_screen.dart';

/// The shipper app's frame: three destinations, nothing more. The request
/// flow is pushed on top of it, not a tab, because it is a task with a start
/// and an end.
class ShipperShell extends StatefulWidget {
  const ShipperShell({super.key});

  @override
  State<ShipperShell> createState() => _ShipperShellState();
}

class _ShipperShellState extends State<ShipperShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<Widget> pages = <Widget>[
      ShipperHomeScreen(onOpenHistory: () => setState(() => _index = 1)),
      HistoryScreen(
          onNewMove: () => Navigator.of(context)
              .push<void>(MaterialPageRoute<void>(builder: (_) => const RequestFlowScreen()))),
      const AccountScreen(isDriver: false),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.limeTint,
          labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
            Theme.of(context).textTheme.labelSmall,
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          height: 72,
          onDestinationSelected: (int value) => setState(() => _index = value),
          destinations: <Widget>[
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded, color: AppColors.deepGreen),
              label: l10n.appName,
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long_rounded, color: AppColors.deepGreen),
              label: l10n.historyTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded, color: AppColors.deepGreen),
              label: l10n.accountTitle,
            ),
          ],
        ),
      ),
    );
  }
}
