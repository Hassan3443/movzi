import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/core/material.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/complaint.dart';
import '../../data/state/complaints_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/bidi.dart';
import '../shared/job_card.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import '../shared/wide_page.dart';
import 'complaint_detail_screen.dart';
import 'complaint_labels.dart';
import 'history_screen.dart';
import 'request/request_flow_screen.dart';

/// The customer's complaints (coverage spec §9).
///
/// The list, the filter and the counts all come from the server, scoped to this
/// shipper. Filtering the page the app happens to hold and calling the result a
/// count is how a customer is told they have two complaints when they have nine.
class ShipperComplaintsScreen extends ConsumerWidget {
  const ShipperComplaintsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ComplaintsState state = ref.watch(complaintsProvider);
    final ComplaintsController controller = ref.read(complaintsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.complaintsTitle)),
      body: WidePage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: AppSpacing.sm),
            _Filters(state: state, onSelect: (String filter) => controller.load(filter: filter)),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => controller.load(),
                child: state.items.isEmpty
                    ? ListView(
                        children: <Widget>[
                          const SizedBox(height: AppSpacing.xl),
                          MovziEmptyState(
                            icon: Icons.forum_outlined,
                            title: l10n.complaintsEmptyTitle,
                            body: l10n.complaintsEmptyBody,
                            actionLabel: l10n.complaintsEmptyAction,
                            onAction: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => HistoryScreen(
                                  onNewMove: () => Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const RequestFlowScreen(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : NotificationListener<ScrollNotification>(
                        onNotification: (ScrollNotification note) {
                          if (note.metrics.pixels >= note.metrics.maxScrollExtent - 240) {
                            controller.loadMore();
                          }
                          return false;
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.xxl),
                          itemCount: state.items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (BuildContext context, int index) => _ComplaintCard(
                            complaint: state.items[index],
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.state, required this.onSelect});

  final ComplaintsState state;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(String, String, int)> chips = <(String, String, int)>[
      ('all', l10n.complaintFilterAll, state.counts.all),
      ('open', l10n.complaintFilterOpen, state.counts.open),
      ('resolved', l10n.complaintFilterResolved, state.counts.resolved),
      ('appealed', l10n.complaintFilterAppealed, state.counts.appealed),
    ];
    // Wrapped, not a horizontal scroller: four filters that fit on the line must
    // all be visible, and a chip the customer has to scroll to find is a state
    // they will not know exists.
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        for (final (String id, String label, int count) in chips)
          _FilterChip(
            label: '$label · $count',
            selected: state.filter == id,
            onTap: state.filter == id ? null : () => onSelect(id),
          ),
      ],
    );
  }
}

/// A filter the customer can read. The stock chip took its label colour from
/// the theme and left the selected filter pale on pale; this one owns both the
/// fill and the word, so the chosen state is legible at a glance.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.greenTint : AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: selected ? AppColors.deepGreen : AppColors.divider,
            ),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected ? AppColors.deepGreen : AppColors.ink,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.complaint});

  final Complaint complaint;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String? category = disputeCategoryLabel(l10n, complaint.category);
    final String ref = isolateLtr(MoveRef.shortRef(complaint.jobId));

    return SectionCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ComplaintDetailScreen(jobId: complaint.jobId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.complaintAboutMove(ref),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  StatusBadge(
                    label: complaintStateLabel(l10n, complaint.state),
                    tone: complaintStateTone(complaint.state),
                    dense: true,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  const Icon(Icons.chevron_left_rounded,
                      size: AppSpacing.iconMd, color: AppColors.inkMuted),
                ],
              ),
              if (category != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    category,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              if (complaint.reason.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    complaint.reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
              // One date: the last thing that happened. A card that printed the
              // day it was raised and the day it moved read as two cases.
              if (complaint.updatedAt != null || complaint.raisedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    complaint.updatedAt != null
                        ? l10n.complaintUpdated(CairoDate.dateTime(complaint.updatedAt!,
                            arabic: l10n.isArabic))
                        : l10n.complaintRaisedOn(CairoDate.dateTime(complaint.raisedAt!,
                            arabic: l10n.isArabic)),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              // What the customer has to do, when there is something. An open case
              // waiting on ops is not the customer's task, and saying so is the
              // difference between a status and a to-do list.
              if (complaint.canAppeal)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    l10n.complaintNeedsAction,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.deepGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (complaint.isOpen)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    l10n.complaintAwaitingDecision,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: <Widget>[
                  const Spacer(),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: AppSpacing.iconSm,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
