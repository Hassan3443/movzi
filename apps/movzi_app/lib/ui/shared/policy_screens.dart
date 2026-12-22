import 'package:movzi_app/core/material.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../data/models/user.dart';
import '../../data/state/session_controller.dart';
import '../shipper/appeal_screen.dart';
import '../shipper/complaints_screen.dart';
import '../shipper/tracking_screen.dart';
import 'bidi.dart';
import 'movzi_empty_state.dart';
import 'policy_content.dart';
import 'section_card.dart';
import 'wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One policy, read as text.
///
/// The wording is still waiting for the owner's approval, and that state lives
/// in `policy_content.dart` where a developer meets it, not in a red banner on
/// the page: a customer reading the terms, or an investor opening the demo,
/// must never be told the text is an unapproved draft, and it must never carry
/// a person's name.
class PolicyScreen extends ConsumerWidget {
  const PolicyScreen({required this.doc, super.key});

  final PolicyDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(doc.title(arabic))),
      body: WidePage(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxl),
          children: <Widget>[
            // A document, not a pile of cards. Every block used to be its own
            // white card with a border, so a policy read as a dashboard and the
            // headings competed with the walls around them. Here the headings do
            // the structuring and a hairline separates the sections.
            Text(
              arabic
                  ? 'آخر تحديث ${CairoDate.fullDate(DateTime.parse(policiesUpdatedOn), arabic: true)}'
                  : 'Last updated ${CairoDate.fullDate(DateTime.parse(policiesUpdatedOn), arabic: false)}',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.md),
            for (int i = 0; i < doc.blocks.length; i++) ...<Widget>[
              if (i > 0)
                const Divider(height: AppSpacing.xl, color: AppColors.divider),
              Text(
                doc.blocks[i].heading(arabic),
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                doc.blocks[i].body(arabic),
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
              ),
            ],
            // The other documents, one tap away. Reading the cancellation rules
            // and wanting the terms should not mean walking back two screens.
            const Divider(height: AppSpacing.xl, color: AppColors.divider),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: <Widget>[
                for (final PolicyDoc other in <PolicyDoc>[
                  privacyPolicy,
                  cancellationPolicy,
                  termsDoc,
                ])
                  if (other != doc)
                    TextButton(
                      onPressed: () => Navigator.of(context).pushReplacement<void, void>(
                        MaterialPageRoute<void>(builder: (_) => PolicyScreen(doc: other)),
                      ),
                      child: Text(other.title(arabic)),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Every complaint this customer has raised, and what came of it.
///
/// A complaint is not a record of its own: it is a state on the move, written by
/// the server when the customer reports it and updated when ops decides. So this
/// list is the customer's own moves, filtered to the ones that carry one, and the
/// card shows the move's reference and the decision rather than a complaint
/// number nobody could look up anywhere else. A decided complaint still belongs
/// here - the customer has to be able to find it to appeal it.
class ComplaintsScreen extends ConsumerWidget {
  const ComplaintsScreen({super.key});

  /// A customer's complaints are their own case history, read from the server
  /// that scopes them (§9). A driver reaches this screen from their account to
  /// see the moves a customer complained about, which is a different question
  /// with a different source, so the screen keeps both answers instead of
  /// showing a driver a route that would refuse them.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UserRole? role = ref.watch(currentUserProvider)?.role;
    if (role == UserRole.shipper) return const ShipperComplaintsScreen();
    return const _DisputedMovesScreen();
  }
}

class _DisputedMovesScreen extends ConsumerWidget {
  const _DisputedMovesScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState state = ref.watch(shipperJobsProvider);
    final List<Job> complaints = state.jobs
        .where((Job job) => job.dispute != null || job.status == JobStatus.disputed)
        .toList(growable: false)
      ..sort((Job a, Job b) {
        final DateTime? left = a.dispute?.raisedAt;
        final DateTime? right = b.dispute?.raisedAt;
        if (left == null || right == null) {
          return left == null ? 1 : -1;
        }
        return right.compareTo(left);
      });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.complaintsTitle)),
      body: WidePage(
        child: complaints.isEmpty
            ? MovziEmptyState(
                icon: Icons.report_problem_outlined,
                title: l10n.complaintsEmptyTitle,
                body: l10n.complaintsEmptyBody,
              )
            : ListView.separated(
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxl),
                itemCount: complaints.length,
                separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (BuildContext context, int index) =>
                    _ComplaintCard(job: complaints[index]),
              ),
      ),
    );
  }
}

/// The four decisions ops can record, in the customer's words. Null for an
/// unknown or empty value, so nothing internal is ever printed as a result.
String? _outcomeLabel(AppLocalizations l10n, String? outcome) {
  switch (outcome) {
    case 'upheld_shipper':
      return l10n.complaintOutcomeShipper;
    case 'upheld_driver':
      return l10n.complaintOutcomeDriver;
    case 'split':
      return l10n.complaintOutcomeSplit;
    case 'no_action':
      return l10n.complaintOutcomeNone;
    default:
      return null;
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final JobDispute? dispute = job.dispute;
    final bool decided = dispute?.resolvedAt != null;
    return SectionCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => decided
                ? AppealScreen(jobId: job.id)
                : TrackingScreen(jobId: job.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(isolateLtr(job.shortRef), style: theme.textTheme.bodySmall),
                  const Spacer(),
                  // Two states, both the server's: still being looked at, or
                  // decided. A complaint is never shown as closed before it is.
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs, vertical: 2),
                    decoration: BoxDecoration(
                      color: decided ? AppColors.divider : AppColors.greenTint,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Text(
                      decided ? l10n.complaintResolved : l10n.complaintOpen,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: decided ? AppColors.inkMuted : AppColors.deepGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (dispute != null && dispute.reason.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    dispute.reason,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
              if (dispute?.raisedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    l10n.complaintRaisedOn(CairoDate.dateTime(dispute!.raisedAt!,
                        arabic: l10n.isArabic)),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              // The decision, in words. The server's value is a key
              // ('upheld_shipper', 'split'), and printing it put an identifier on
              // a customer's screen. A key this build does not know shows nothing
              // rather than a token; the note under it is ops' own words.
              if (_outcomeLabel(l10n, dispute?.outcome) != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    _outcomeLabel(l10n, dispute!.outcome)!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (dispute?.note != null && dispute!.note!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    dispute.note!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
