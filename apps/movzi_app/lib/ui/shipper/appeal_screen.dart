import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/appeal.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/section_card.dart';
import '../shared/wide_page.dart';

/// An appeal against a decided complaint.
///
/// A complaint is decided once and that decision is never rewritten; an appeal is
/// the second look the customer is owed, and the server owns the rules: the window,
/// how many appeals a complaint gets, and whether this one is still open. This
/// screen reads those rules and shows what is left, rather than deciding for itself
/// whether the button belongs here.
class AppealScreen extends ConsumerStatefulWidget {
  const AppealScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends ConsumerState<AppealScreen> {
  final TextEditingController _reason = TextEditingController();
  bool _sending = false;
  AppealState? _submitted;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send(AppLocalizations l10n) async {
    final String reason = _reason.text.trim();
    if (reason.length < 10) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.appealReasonTooShort)));
      return;
    }
    setState(() => _sending = true);
    try {
      final AppealState state =
          await ref.read(jobRepositoryProvider).appeal(jobId: widget.jobId, reason: reason);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submitted = state;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.appealSent)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appealTitle)),
      body: WidePage(
        maxWidth: AppWide.accountPage,
        child: FutureBuilder<AppealState>(
          future: ref.read(jobRepositoryProvider).appealState(widget.jobId),
          builder: (BuildContext context, AsyncSnapshot<AppealState> snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(snapshot.error.toString(), textAlign: TextAlign.center),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final AppealState state = _submitted ?? snapshot.data!;
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                Text(l10n.appealIntro, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                if (state.appeal != null) _appealCard(context, l10n, theme, state),
                if (state.eligible && state.appeal == null) ...<Widget>[
                  SectionCard(
                    title: l10n.appealReasonTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          controller: _reason,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 1000,
                          decoration: InputDecoration(hintText: l10n.appealReasonHint),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.appealWindowNote('${state.windowHours}'),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: _sending ? null : () => _send(l10n),
                          child: _sending
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(l10n.appealSend),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!state.eligible && state.appeal == null) ...<Widget>[
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(_closedReason(l10n, state), style: theme.textTheme.bodyMedium),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const _SupportContactScreen(),
                            ),
                          ),
                          child: Text(l10n.appealContactSupport),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _appealCard(
      BuildContext context, AppLocalizations l10n, ThemeData theme, AppealState state) {
    final Appeal appeal = state.appeal!;
    final (String title, Color tone) = appeal.isOpen
        ? (l10n.appealUnderReview, AppColors.warning)
        : appeal.isOverturned
            ? (l10n.appealOverturned, AppColors.success)
            : (l10n.appealUpheld, AppColors.inkMuted);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(appeal.isOpen ? Icons.hourglass_top_rounded : Icons.gavel_rounded,
                  size: 18, color: tone),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(title,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: tone, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(appeal.reason, style: theme.textTheme.bodyMedium),
          if (appeal.decidedAt != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              l10n.appealDecidedOn(CairoDate.relative(appeal.decidedAt!, arabic: l10n.isArabic)),
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          if (appeal.decisionNote != null && appeal.decisionNote!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(appeal.decisionNote!, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  String _closedReason(AppLocalizations l10n, AppealState state) {
    return switch (state.reason) {
      'window_closed' => l10n.appealWindowClosed('${state.windowHours}'),
      'already_appealed' => l10n.appealAlreadyUsed,
      'not_resolved' => l10n.appealNotResolved,
      _ => l10n.appealNoComplaint,
    };
  }
}

/// Support, for the customer whose window has closed.
class _SupportContactScreen extends StatelessWidget {
  const _SupportContactScreen();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appealContactSupport)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(l10n.appealSupportBody, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
