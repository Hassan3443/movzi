import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/state/ops_controllers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/brand_mark.dart';
import 'ops_appeals_tab.dart';
import 'ops_business_tab.dart';
import 'ops_disputes_tab.dart';
import 'ops_kyc_tab.dart';
import 'ops_returns_tab.dart';

/// The operations desk: three queues, one frame.
///
/// On a desk-sized window the three destinations are a rail down the leading
/// edge with words on them, and the queue takes the rest. On a phone the same
/// three are tabs at the foot. Neither arrangement stretches the other's
/// layout: the queues themselves switch to tables when the window is wide.
class OpsShell extends ConsumerStatefulWidget {
  const OpsShell({super.key});

  @override
  ConsumerState<OpsShell> createState() => _OpsShellState();
}

class _OpsShellState extends ConsumerState<OpsShell> {
  int _index = 0;

  void _reload() {
    ref.invalidate(opsKycProvider);
    ref.invalidate(opsDisputesProvider);
    ref.invalidate(opsReturnsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool rail = width >= AppBreakpoints.medium;

    final List<({IconData icon, String label, Widget screen})> pages =
        <({IconData icon, String label, Widget screen})>[
      (icon: Icons.verified_user_outlined, label: l.opsNavKyc, screen: const OpsKycTab()),
      (icon: Icons.gavel_outlined, label: l.opsNavDisputes, screen: const OpsDisputesTab()),
      (icon: Icons.keyboard_return_rounded, label: l.opsNavReturns, screen: const OpsReturnsTab()),
      (icon: Icons.fact_check_outlined, label: l.opsNavAppeals, screen: const OpsAppealsTab()),
      // The Business section (spec section 19): companies, their people, their
      // shipments and their complaints, with suspend and restore as the only
      // writes the desk has.
      (icon: Icons.business_outlined, label: l.opsNavBusiness, screen: const OpsBusinessTab()),
    ];

    final Widget body = IndexedStack(
      index: _index,
      children: <Widget>[
        for (int i = 0; i < pages.length; i++)
          TickerMode(enabled: i == _index, child: pages[i].screen),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            if (!rail) ...<Widget>[
              const MovziMark(size: 28, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
            ],
            Flexible(
              child: Text(rail ? l.opsTitle : pages[_index].label,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _reload,
            tooltip: l.opsRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: rail
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Rail(
                  pages: pages,
                  index: _index,
                  title: l.opsTitle,
                  onSelect: (int i) => setState(() => _index = i),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: rail
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (int i) => setState(() => _index = i),
              destinations: <Widget>[
                for (final ({IconData icon, String label, Widget screen}) page in pages)
                  NavigationDestination(icon: Icon(page.icon), label: page.label),
              ],
            ),
    );
  }
}

/// The rail a desk window navigates with: a word and an icon per queue, the
/// current one marked with a tint rather than a filled block.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.pages,
    required this.index,
    required this.title,
    required this.onSelect,
  });

  final List<({IconData icon, String label, Widget screen})> pages;
  final int index;
  final String title;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      width: 216,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md, horizontal: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              children: <Widget>[
                const MovziMark(size: 26, color: AppColors.deepGreen),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(title,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (int i = 0; i < pages.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Material(
                color: i == index ? AppColors.greenTint : Colors.transparent,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: InkWell(
                  onTap: () => onSelect(i),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
                    child: Row(
                      children: <Widget>[
                        Icon(pages[i].icon,
                            size: 20,
                            color: i == index ? AppColors.deepGreen : AppColors.inkMuted),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            pages[i].label,
                            style: text.bodyMedium?.copyWith(
                              color: i == index ? AppColors.deepGreen : AppColors.inkMuted,
                              fontWeight: i == index ? FontWeight.w700 : FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
