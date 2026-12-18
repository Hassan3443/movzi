import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../shipper/tracking_screen.dart';
import 'bidi.dart';
import 'policy_content.dart';
import 'section_card.dart';
import 'wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One policy, read as text. The draft notice sits at the top because none of
/// this wording has been approved yet, and a reader should not have to guess
/// whether they are looking at the final terms.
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
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(Icons.edit_note_rounded,
                      size: AppSpacing.iconMd, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(arabic ? draftNoticeAr : draftNoticeEn,
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final PolicyBlock block in doc.blocks) ...<Widget>[
              SectionCard(
                title: block.heading,
                child: Text(block.body, style: theme.textTheme.bodyMedium),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

/// The moves this person has a complaint open on. Reading only: the way to add
/// a complaint is the button on the move itself, where the facts are.
class ComplaintsScreen extends ConsumerWidget {
  const ComplaintsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    final ThemeData theme = Theme.of(context);
    final List<Job> jobs = ref
        .watch(shipperJobsProvider)
        .jobs
        .where((Job job) => job.status == JobStatus.disputed)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(arabic ? 'الشكاوى السابقة' : 'Previous complaints')),
      body: WidePage(
        child: jobs.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    arabic
                        ? 'مفيش شكاوى مفتوحة. لو حصلت مشكلة في نقلة، هتلاقي زرار «فيه مشكلة» في شاشتها.'
                        : 'No open complaints. If something goes wrong on a move, its screen has the report button.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxl),
                itemCount: jobs.length,
                separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (BuildContext context, int index) {
                  final Job job = jobs[index];
                  return SectionCard(
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TrackingScreen(jobId: job.id),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.report_gmailerrorred_rounded,
                                color: AppColors.danger),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                arabic ? 'نقلة فيها شكوى مفتوحة' : 'Move with an open complaint',
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                            Text(isolateLtr(job.id), style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
