import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/rating.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';

/// The shipper's rating. Below three stars the API flags the job for the ops
/// dispute queue, so the copy warns before the customer sends one: it is not
/// a silent five-star widget.
class RatingScreen extends ConsumerStatefulWidget {
  const RatingScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends ConsumerState<RatingScreen> {
  int _stars = 5;
  final Set<String> _tags = <String>{};
  final TextEditingController _comment = TextEditingController();
  bool _busy = false;
  bool _done = false;
  bool _failed = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  String _tagLabel(AppLocalizations l10n, String tag) {
    switch (tag) {
      case 'on_time':
        return l10n.tagOnTime;
      case 'careful':
        return l10n.tagCareful;
      case 'polite':
        return l10n.tagPolite;
      case 'good_value':
        return l10n.tagGoodValue;
      case 'helped':
        return l10n.tagHelped;
      default:
        return tag;
    }
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final JobRating? rating = await ref.read(jobDetailProvider(widget.jobId).notifier).rate(
          stars: _stars,
          tags: _tags.toList(growable: false),
          comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _done = rating != null;
      _failed = rating == null;
    });
    if (rating != null) {
      ref.read(shipperJobsProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    if (_done) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: AppColors.limeTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.star_rounded, color: AppColors.deepGreen, size: 38),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(l10n.ratingThanks, style: theme.textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.ratingThanksBody,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                PrimaryActionButton(
                  label: l10n.backToHome,
                  height: 56,
                  onPressed: () =>
                      Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.ratingTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          Text(l10n.ratingSubtitle, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.lg),
          SectionCard(
            child: Column(
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    for (int i = 1; i <= 5; i++)
                      IconButton(
                        onPressed: () => setState(() => _stars = i),
                        iconSize: 32,
                        icon: Icon(
                          i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: i <= _stars ? AppColors.warning : AppColors.divider,
                        ),
                        tooltip: l10n.starsLabel('$i'),
                      ),
                  ],
                ),
                Text(
                  l10n.starsLabel('$_stars'),
                  style: theme.textTheme.titleSmall,
                ),
                if (_stars < 3) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.reportProblemBody,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.ratingTagsTitle,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final String tag in const <String>[
                  'on_time',
                  'careful',
                  'polite',
                  'good_value',
                  'helped',
                ])
                  FilterChip(
                    label: Text(_tagLabel(l10n, tag)),
                    selected: _tags.contains(tag),
                    onSelected: (bool selected) {
                      setState(() {
                        if (selected) {
                          _tags.add(tag);
                        } else {
                          _tags.remove(tag);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.ratingCommentHint,
            child: TextField(
              controller: _comment,
              minLines: 3,
              maxLines: 5,
              maxLength: 300,
              decoration: InputDecoration(hintText: l10n.ratingCommentHint),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_failed)
            Semantics(
                liveRegion: true,
                child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(l10n.ratingFailed,
                        style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger)))),
          PrimaryActionButton(
            label: l10n.submitRating,
            icon: Icons.send_rounded,
            height: 60,
            busy: _busy,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}
