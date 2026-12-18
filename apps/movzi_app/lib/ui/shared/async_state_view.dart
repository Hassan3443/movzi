import 'package:flutter/semantics.dart';
import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';

/// Renders the four states every screen in this app must have: loading,
/// error, empty, populated. Screens pass their own populated builder and,
/// optionally, their own empty copy; everything else is one implementation.
class AsyncStateView<T> extends StatelessWidget {
  const AsyncStateView({
    required this.value,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyTitle,
    this.emptyBody,
    this.emptyAction,
    this.loadingLabel,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;
  final String? emptyTitle;
  final String? emptyBody;
  final Widget? emptyAction;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: (T data) {
        if (isEmpty != null && isEmpty!(data)) {
          return EmptyView(
            title: emptyTitle ?? AppLocalizations.of(context).emptyTitle,
            body: emptyBody ?? AppLocalizations.of(context).emptyBody,
            action: emptyAction,
          );
        }
        return builder(context, data);
      },
      loading: () => LoadingView(label: loadingLabel),
      error: (Object error, StackTrace stack) => ErrorView(
        message: errorMessage(context, error),
        onRetry: onRetry,
        // An auth failure is terminal: retrying it forever is the dead end a
        // signed-in driver hit tonight. Those states get a way out of the session.
        terminal: error is ApiException &&
            (error.failure == ApiFailure.unauthorized || error.failure == ApiFailure.forbidden),
      ),
    );
  }
}

/// Map failures to localized copy without exposing exception strings.
/// Says the message out loud, instead of leaving it to be heard only if focus
/// happens to sit in the field that failed. A validation message that is drawn
/// but not announced is a message a screen-reader user never gets.
void announceError(BuildContext context, String message) {
  SemanticsService.sendAnnouncement(
    View.of(context),
    message,
    Directionality.of(context),
  );
}

String errorMessage(BuildContext context, Object error) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  if (error is! ApiException) return l10n.errUnknown;
  if (error.code == 'pod_condition' || error.code == 'condition_required') {
    return l10n.conditionRetry;
  }
  return switch (error.failure) {
    ApiFailure.network => l10n.errNetwork,
    ApiFailure.timeout => l10n.errTimeout,
    ApiFailure.unauthorized => l10n.errUnauthorized,
    ApiFailure.forbidden => l10n.errForbidden,
    ApiFailure.notFound => l10n.errNotFound,
    ApiFailure.conflict => l10n.errConflict,
    ApiFailure.validation => l10n.errValidation,
    ApiFailure.server => l10n.errServer,
    ApiFailure.unknown => l10n.errUnknown,
  };
}

class LoadingView extends StatelessWidget {
  const LoadingView({this.label, this.rows = 3, super.key});

  final String? label;

  /// How many greyed rows to show. A list screen passes the number of rows it
  /// expects, so the loading state is the shape of what is coming rather than a
  /// single bar in the middle of the screen.
  final int rows;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SkeletonList(rows: rows),
            Text(
              label ?? l10n.loading,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class ErrorView extends ConsumerWidget {
  const ErrorView(
      {required this.message, required this.onRetry, this.terminal = false, super.key});

  final String message;
  final VoidCallback onRetry;

  /// A failure the person cannot fix by retrying: an expired session, or an
  /// account the server refuses. Those screens offer a way out of the session,
  /// not just the same button again.
  final bool terminal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.dangerTint,
                child: Icon(Icons.sync_problem_rounded, size: 28, color: AppColors.danger)),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.errorTitle,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(l10n.retry),
            ),
            if (terminal) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                icon: const Icon(Icons.logout_rounded, size: AppSpacing.iconMd),
                label: Text(l10n.logout),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(
      {required this.title,
      required this.body,
      this.icon = Icons.inbox_rounded,
      this.action,
      super.key});

  final String title;
  final String body;
  final Widget? action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.greenTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.deepGreen, size: 30),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.inkMuted,
                  ),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Placeholder rows shaped like the list that is coming, so the page does not jump when
/// the data lands. Same idea as the web's skeletons: a block for the title, a line for the
/// subtitle and a shorter line for the meta.
class SkeletonList extends StatefulWidget {
  const SkeletonList({this.rows = 3, super.key});

  final int rows;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
        label: AppLocalizations.of(context).loading,
        child: FadeTransition(
          opacity: MediaQuery.disableAnimationsOf(context)
              ? const AlwaysStoppedAnimation<double>(1)
              : Tween<double>(begin: 0.45, end: 1).animate(_pulse),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < widget.rows; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _bar(widthFactor: 0.42, height: 16),
                        const SizedBox(height: AppSpacing.sm),
                        _bar(widthFactor: 0.78, height: 12),
                        const SizedBox(height: AppSpacing.xs),
                        _bar(widthFactor: 0.3, height: 12),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ));
  }

  Widget _bar({required double widthFactor, required double height}) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.divider,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}
