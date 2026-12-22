import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/models/rating.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/job_card.dart';
import '../shared/primary_action_button.dart';
import '../shared/responsive_sheet.dart';
import '../shared/vehicle_class_icon.dart';
import 'dispute_dialog.dart';
import '../shared/section_card.dart';
import '../shared/wide_page.dart';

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

  /// The three groups the spec asks for, chosen by the rating the customer just
  /// gave. Changing group clears the tags from the other one: a chip that praised
  /// the driver has no business sitting under "what went wrong".
  static const List<String> _positive = <String>[
    'on_time',
    'careful',
    'polite',
    'helped',
    'good_value',
    'easy_contact',
  ];
  static const List<String> _neutral = <String>[
    'punctuality',
    'manner',
    'care',
    'price',
    'communication',
    'booking_ease',
  ];
  static const List<String> _negative = <String>[
    'late_driver',
    'damaged',
    'bad_manner',
    'price_issue',
    'contact_issue',
    'other_issue',
  ];

  List<String> get _groupFor {
    if (_stars >= 4) return _positive;
    if (_stars == 3) return _neutral;
    return _negative;
  }

  String _groupQuestion(AppLocalizations l10n) {
    if (_stars >= 4) return l10n.ratingTagsPositiveQ;
    if (_stars == 3) return l10n.ratingTagsNeutralQ;
    return l10n.ratingTagsNegativeQ;
  }

  String _feedback(AppLocalizations l10n) {
    switch (_stars) {
      case 1:
        return l10n.ratingFeedback1;
      case 2:
        return l10n.ratingFeedback2;
      case 3:
        return l10n.ratingFeedback3;
      case 4:
        return l10n.ratingFeedback4;
      case 5:
        return l10n.ratingFeedback5;
      default:
        return l10n.pickStars;
    }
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
      case 'easy_contact':
        return l10n.tagEasyContact;
      case 'punctuality':
        return l10n.tagPunctuality;
      case 'manner':
        return l10n.tagManner;
      case 'care':
        return l10n.tagCare;
      case 'price':
        return l10n.tagPrice;
      case 'communication':
        return l10n.tagCommunication;
      case 'booking_ease':
        return l10n.tagBookingEase;
      case 'late_driver':
        return l10n.tagLateDriver;
      case 'damaged':
        return l10n.tagDamaged;
      case 'bad_manner':
        return l10n.tagBadManner;
      case 'price_issue':
        return l10n.tagPriceIssue;
      case 'contact_issue':
        return l10n.tagContactIssue;
      case 'other_issue':
        return l10n.tagOtherIssue;
      default:
        return tag;
    }
  }

  /// The rating is optional. Skipping leaves the move exactly as it is: no
  /// rating, no flag, nothing recorded.
  void _skip() => Navigator.of(context).pop();

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final JobRating? rating = await ref
        .read(jobDetailProvider(widget.jobId).notifier)
        .rate(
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
                    color: AppColors.warningTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.star_rounded,
                      color: AppColors.star, size: AppSpacing.star),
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
                  onPressed: () => Navigator.of(context)
                      .popUntil((Route<dynamic> route) => route.isFirst),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final Job? job = ref.watch(jobDetailProvider(widget.jobId)).valueOrNull;
    final bool lowRating = _stars > 0 && _stars < AppLimits.reviewThreshold;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.ratingHeader),
        actions: <Widget>[
          // The rating is optional and says so: a skip that is visible is the
          // difference between a choice and a dead end.
          TextButton(
              onPressed: _busy ? null : _skip, child: Text(l10n.ratingSkip)),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            // A rating is a form, and AppWide.form is the width a form gets: on a
            // desk-sized window five stars should sit under the question, not
            // 1400 points apart.
            child: WidePage(
              maxWidth: AppWide.form,
              padding: EdgeInsets.zero,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.md,
                  AppSpacing.screen,
                  AppSpacing.md,
                ),
                children: <Widget>[
                  if (job != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    _DriverRow(job: job, l10n: l10n),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(l10n.ratingTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 1; i <= AppLimits.ratingMax; i++)
                        IconButton(
                          onPressed: () => setState(() {
                            _stars = i;
                            // Keep only what still belongs to this rating's group.
                            _tags.removeWhere(
                                (String t) => !_groupFor.contains(t));
                          }),
                          iconSize: AppSpacing.xxl,
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          constraints: const BoxConstraints(
                            minWidth: AppSpacing.touchMin,
                            minHeight: AppSpacing.touchMin,
                          ),
                          icon: Icon(
                            i <= _stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            // Gold for a chosen star, a visible neutral
                            // outline for one that is not: the old pair put
                            // amber on a hairline grey, which read as disabled
                            // (Hassan, section 9).
                            color: i <= _stars ? AppColors.starFill : AppColors.outline,
                          ),
                          tooltip: l10n.starsLabel('$i'),
                        ),
                    ],
                  ),
                  Center(
                    child: Text(
                      _feedback(l10n),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: _stars == 0
                            ? AppColors.inkMuted
                            : AppColors.deepGreen,
                      ),
                    ),
                  ),
                  // Tags belong to a rating that exists: asking "what did you like"
                  // before anything is picked is a question with no referent.
                  if (_stars > 0) ...<Widget>[
                    const SizedBox(height: AppSpacing.lg),
                    Text(_groupQuestion(l10n),
                        style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        for (final String tag in _groupFor)
                          FilterChip(
                            label: Text(_tagLabel(l10n, tag)),
                            selected: _tags.contains(tag),
                            showCheckmark: false,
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
                  ],
                  // A low rating is the moment something may still be wrong. The
                  // link is offered; nothing is filed for them, and no complaint is
                  // created from a star count.
                  if (lowRating) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.warningTint,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(l10n.ratingSupportTitle,
                                style: theme.textTheme.bodyMedium),
                          ),
                          TextButton(
                            onPressed: () => showSheet<Job>(
                              context,
                              showDragHandle: true,
                              builder: (_) =>
                                  DisputeDialog(jobId: widget.jobId),
                            ),
                            child: Text(l10n.reportProblem),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(l10n.ratingCommentHint,
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: _comment,
                    minLines: AppContent.reviewMin,
                    maxLines: AppContent.reviewLines,
                    maxLength: AppLimits.reviewLength,
                    decoration:
                        InputDecoration(hintText: l10n.ratingCommentFieldHint),
                  ),
                ],
              ),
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
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: AppColors.danger)),
                    ),
                  ),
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

/// Who drove it, in one row: the face, the name, the vehicle and the move's own
/// reference. A rating is about a person, so the person is named.
class _DriverRow extends StatelessWidget {
  const _DriverRow({required this.job, required this.l10n});

  final Job job;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? vehicle = job.vehicleCode == null
        ? null
        : VehicleCatalog.byCode(job.vehicleCode!)?.name(arabic: l10n.isArabic);
    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: AppSpacing.lg,
          backgroundColor: AppColors.greenTint,
          child: Text(
            (job.driverName ?? '').trim().isEmpty
                ? '؟'
                : (job.driverName!.trim().characters.first),
            style: theme.textTheme.titleMedium
                ?.copyWith(color: AppColors.deepGreen),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(job.driverName ?? l10n.driverLabel,
                  style: theme.textTheme.titleSmall),
              if (vehicle != null)
                Text(vehicle,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkMuted)),
            ],
          ),
        ),
        MoveRef(id: job.id),
      ],
    );
  }
}
