import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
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
  // Page 10: the five stars arrive pre-selected, so a customer can send a five
  // without choosing one. Nothing is selected until they pick, and the button
  // waits for a pick - a rating nobody gave is worse than no rating.
  int _stars = 0;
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
                  width: AppSpacing.actionTall,
                  height: AppSpacing.actionTall,
                  decoration: const BoxDecoration(
                    color: AppColors.limeTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.star_rounded,
                      color: AppColors.deepGreen, size: AppSpacing.star),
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
                  height: AppSpacing.driverTouch,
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
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.md,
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
                    for (int i = 1; i <= AppLimits.ratingMax; i++)
                      IconButton(
                        onPressed: () => setState(() => _stars = i),
                        iconSize: AppSpacing.xl,
                        icon: Icon(
                          i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: i <= _stars ? AppColors.warning : AppColors.divider,
                        ),
                        tooltip: l10n.starsLabel('$i'),
                      ),
                  ],
                ),
                Text(
                  _stars == 0 ? l10n.pickStars : l10n.starsLabel('$_stars'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: _stars == 0 ? AppColors.inkMuted : null,
                  ),
                ),
                // The low-rating warning belongs to a rating that exists: at zero
                // stars there is nothing to warn about yet, only a choice to make.
                if (_stars > 0 && _stars < AppLimits.reviewThreshold) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.lowRatingHint,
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
              minLines: AppContent.reviewMin,
              maxLines: AppContent.reviewLines,
              maxLength: AppLimits.reviewLength,
              // The card title already says "add a comment"; the field hints at what to
              // write instead of saying the same words again.
              decoration: InputDecoration(hintText: l10n.ratingCommentFieldHint),
            ),
          ),
        ],
            ),
          ),
          // The one action on this screen stays within thumb reach instead of floating
          // halfway up a page that ends in blank space.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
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
            height: AppSpacing.touchLarge,
            busy: _busy,
            onPressed: _busy || _stars == 0 ? null : _submit,
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
