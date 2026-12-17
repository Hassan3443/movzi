import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/user.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'bidi.dart';
import 'section_card.dart';
import 'wide_page.dart';

/// The account tab, shared by both apps: who you are, the language switch,
/// and the way out. Small on purpose.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({required this.isDriver, super.key});

  final bool isDriver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final User? user = ref.watch(currentUserProvider);
    final bool arabic = l10n.isArabic;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      // A settings screen is a reading column at any width; at 1440 it sits on
      // the page grid instead of stretching across the window.
      body: WidePage(
        child: WideColumn(
        child: ListView(
        padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxl),
        children: <Widget>[
          SectionCard(
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: AppSpacing.iconStep,
                  backgroundColor: AppColors.deepGreen,
                  // Deep green on deep green drew an empty disc: the icon has
                  // to be the light ink, like every other mark on the brand ground.
                  child: Icon(
                    isDriver ? Icons.local_shipping_rounded : Icons.person_rounded,
                    color: AppColors.onDark,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(user?.displayName ?? '—', style: theme.textTheme.titleLarge),
                      Text(
                        isolateLtr(user?.phone ?? ''),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.micro),
                      Text(
                        isDriver ? l10n.roleDriver : l10n.roleShipper,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.deepGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.language,
            child: Column(
              children: <Widget>[
                // Two rows, not two list tiles: the default tile height plus its vertical
                // padding turned a two-option card into a mostly empty one.
                _LanguageRow(
                  label: 'العربية',
                  selected: arabic,
                  onTap: () => ref.read(localeProvider.notifier).setLanguage('ar'),
                ),
                _LanguageRow(
                  label: 'English',
                  selected: !arabic,
                  onTap: () => ref.read(localeProvider.notifier).setLanguage('en'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(sessionProvider.notifier).signOut();
                  },
                  icon: const Icon(Icons.logout_rounded, size: AppSpacing.iconMd),
                  label: Text(l10n.logout),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              'MOVZI v1.0.0',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppColors.deepGreen : AppColors.inkMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
