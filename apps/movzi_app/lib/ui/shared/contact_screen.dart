import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import 'help_center_screen.dart';
import 'policy_screens.dart';
import 'wide_page.dart';

/// Support contact that the backend does not configure.
///
/// There is no support mailbox and no support hours anywhere in the server
/// config, so there is nothing to print here. Leaving the constants null makes
/// the row disappear rather than showing a plausible address that nobody reads;
/// when the backend grows a support setting, this is the one place it lands.
const String? supportEmail = null;
const String? supportHours = null;

/// Contact us: the ways to reach a human that actually exist, in the order a
/// customer with a problem needs them.
///
/// The screen it replaces was three paragraphs, one of which gave an address
/// nobody had configured and opening hours nobody had set. A support page that
/// invents its own channel is worse than one that says where to go in the app.
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key, this.subject});

  /// What the customer was looking at when they asked for help, shown so they
  /// know the message is about that move and not a general enquiry.
  final String? subject;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.contactTitle)),
      body: WidePage(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xxl),
          children: <Widget>[
            Text(l10n.contactIntro, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            if (subject != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.greenTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.local_shipping_outlined, color: AppColors.deepGreen),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        l10n.contactAbout(subject!),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            _Channel(
              icon: Icons.report_gmailerrorred_rounded,
              title: l10n.contactComplaintTitle,
              body: l10n.contactComplaintBody,
              action: l10n.contactOpenComplaints,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const ComplaintsScreen()),
              ),
            ),
            _Channel(
              icon: Icons.help_outline_rounded,
              title: l10n.contactHelpTitle,
              body: l10n.contactHelpBody,
              action: l10n.contactOpenHelp,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const HelpCenterScreen()),
              ),
            ),
            _Channel(
              icon: Icons.phone_iphone_rounded,
              title: l10n.contactNumberTitle,
              body: l10n.contactNumberBody,
              action: null,
              onTap: null,
            ),
            // Only when the backend has them. Today it does not.
            if (supportEmail != null)
              _Channel(
                icon: Icons.mail_outline_rounded,
                title: l10n.contactEmailTitle,
                body: supportEmail!,
                action: null,
                onTap: null,
              ),
            if (supportHours != null)
              _Channel(
                icon: Icons.schedule_rounded,
                title: l10n.contactHoursTitle,
                body: supportHours!,
                action: null,
                onTap: null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Channel extends StatelessWidget {
  const _Channel({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: AppSpacing.iconMd, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.6, color: AppColors.inkMuted),
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(action!),
              ),
            ),
        ],
      ),
    );
  }
}
