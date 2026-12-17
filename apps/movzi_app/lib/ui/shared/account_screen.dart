import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/user.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'bidi.dart';
import 'section_card.dart';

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
    final Locale? locale = ref.watch(localeProvider);
    final bool arabic = locale?.languageCode != 'en';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          SectionCard(
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.greenTint,
                  child: Icon(
                    isDriver ? Icons.local_shipping_rounded : Icons.person_rounded,
                    color: AppColors.deepGreen,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(user?.displayName ?? '—', style: theme.textTheme.titleMedium),
                      Text(
                        isolateLtr(user?.phone ?? ''),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 2),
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
                RadioListTile<String>(
                  value: 'ar',
                  groupValue: arabic ? 'ar' : 'en',
                  contentPadding: EdgeInsets.zero,
                  title: const Text('العربية'),
                  subtitle: Text(l10n.appTagline),
                  onChanged: (_) => ref.read(localeProvider.notifier).setLanguage('ar'),
                ),
                RadioListTile<String>(
                  value: 'en',
                  groupValue: arabic ? 'ar' : 'en',
                  contentPadding: EdgeInsets.zero,
                  title: const Text('English'),
                  subtitle: const Text('You Book. We Move.'),
                  onChanged: (_) => ref.read(localeProvider.notifier).setLanguage('en'),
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
                  icon: const Icon(Icons.logout_rounded, size: 20),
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
    );
  }
}
