import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';

/// One place that turns a job state into the words and colour a person sees.
///
/// `asDriver` matters for one state: «تم تعيين سائق» is the shipper reading a
/// notification about somebody else. The driver is that somebody, so the same
/// state has to read as his own: the job is his to run.
String jobStatusLabel(AppLocalizations l10n, JobStatus status, {bool asDriver = false}) {
  switch (status) {
    case JobStatus.draft:
      return l10n.statusDraft;
    case JobStatus.quoted:
      return l10n.statusQuoted;
    case JobStatus.requested:
      return l10n.statusRequested;
    case JobStatus.assigned:
      return asDriver ? l10n.statusAssignedToMe : l10n.statusAssigned;
    case JobStatus.enRoutePickup:
      return l10n.statusEnRoutePickup;
    case JobStatus.atPickup:
      return l10n.statusAtPickup;
    case JobStatus.loaded:
      return l10n.statusLoaded;
    case JobStatus.inTransit:
      return l10n.statusInTransit;
    case JobStatus.atDropoff:
      // The customer reads «السواق وصل». The driver is the driver, and telling
      // him that the driver arrived, in the third person, about himself, is the
      // kind of sentence that makes an app feel written about him rather than
      // for him.
      return asDriver ? l10n.statusArrivedMyself : l10n.statusAtDropoff;
    case JobStatus.delivered:
      return l10n.statusDelivered;
    case JobStatus.completed:
      return l10n.statusCompleted;
    case JobStatus.cancelled:
      return l10n.statusCancelled;
    case JobStatus.expired:
      return l10n.statusExpired;
    case JobStatus.disputed:
      return l10n.statusDisputed;
  }
}

Color jobStatusColor(JobStatus status) {
  switch (status) {
    case JobStatus.completed:
      return AppColors.success;
    case JobStatus.cancelled:
    case JobStatus.expired:
      return AppColors.inkMuted;
    case JobStatus.disputed:
      return AppColors.danger;
    case JobStatus.delivered:
      return AppColors.success;
    default:
      return AppColors.deepGreen;
  }
}

Color jobStatusFill(JobStatus status) {
  switch (status) {
    case JobStatus.completed:
    case JobStatus.delivered:
      return AppColors.successTint;
    case JobStatus.cancelled:
    case JobStatus.expired:
      return AppColors.greenTint;
    case JobStatus.disputed:
      return AppColors.dangerTint;
    default:
      return AppColors.limeTint;
  }
}

IconData jobStatusIcon(JobStatus status) {
  switch (status) {
    case JobStatus.requested:
      return Icons.search_rounded;
    case JobStatus.assigned:
      return Icons.person_pin_circle_rounded;
    case JobStatus.enRoutePickup:
      return Icons.directions_car_rounded;
    case JobStatus.atPickup:
      return Icons.place_rounded;
    case JobStatus.loaded:
      return Icons.inventory_2_rounded;
    case JobStatus.inTransit:
      return Icons.local_shipping_rounded;
    case JobStatus.atDropoff:
      return Icons.location_on_rounded;
    case JobStatus.delivered:
      return Icons.check_circle_rounded;
    case JobStatus.completed:
      return Icons.verified_rounded;
    case JobStatus.cancelled:
      return Icons.cancel_rounded;
    case JobStatus.expired:
      return Icons.timer_off_rounded;
    case JobStatus.disputed:
      return Icons.report_problem_rounded;
    default:
      return Icons.receipt_long_rounded;
  }
}
