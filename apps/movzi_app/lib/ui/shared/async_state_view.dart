import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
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
      ),
    );
  }
}

/// Turns an exception into the sentence the user should read. The API's own
/// message is used when it has one, because it is written for a person.
String errorMessage(BuildContext context, Object error) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String raw = error.toString();
  if (raw.contains('ApiFailure.network')) {
    return l10n.errNetwork;
  }
  if (raw.contains('ApiFailure.timeout')) {
    return l10n.errTimeout;
  }
  if (raw.contains('ApiFailure.unauthorized')) {
    return l10n.errUnauthorized;
  }
  if (raw.contains('ApiFailure.forbidden')) {
    return l10n.errForbidden;
  }
  if (raw.contains('ApiFailure.notFound')) {
    return l10n.errNotFound;
  }
  if (raw.contains('ApiFailure.conflict')) {
    return l10n.errConflict;
  }
  if (raw.contains('ApiFailure.validation')) {
    return l10n.errValidation;
  }
  if (raw.contains('ApiFailure.server')) {
    return l10n.errServer;
  }
  if (raw.startsWith('ApiException(')) {
    // The exception's message is after the closing parenthesis.
    final int split = raw.indexOf('): ');
    if (split > 0 && split + 3 < raw.length) {
      return raw.substring(split + 3);
    }
  }
  return l10n.errUnknown;
}

class LoadingView extends StatelessWidget {
  const LoadingView({this.label, super.key});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: AppSpacing.md),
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

class ErrorView extends StatelessWidget {
  const ErrorView({required this.message, required this.onRetry, super.key});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.inkMuted),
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
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({required this.title, required this.body, this.action, super.key});

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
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
              child: const Icon(Icons.inbox_rounded, color: AppColors.deepGreen, size: 30),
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

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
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
    );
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
