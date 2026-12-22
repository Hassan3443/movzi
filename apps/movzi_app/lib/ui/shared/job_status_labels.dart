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
      // The driver recorded it; the customer has not confirmed yet. Telling the
      // customer "delivered" while a confirm button sits under the same screen
      // is the move being finished by someone else's word.
      return asDriver ? l10n.statusDelivered : l10n.statusDriverRecorded;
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

/// What colour a state wears, from one table (Hassan, section 4).
///
/// The work in progress is information, not success: searching, assigned,
/// heading to the pickup, loaded, on the road and at the door are all the same
/// blue, because the customer's question at that point is "where is it", not
/// "did it work". Amber is the one state that is waiting on a person - the
/// driver has recorded the delivery and the customer has not confirmed it.
/// Green is a finished move. Red is a dispute. A cancelled move is neutral:
/// nothing failed, it stopped.
Color jobStatusColor(JobStatus status, {bool asDriver = false}) {
  switch (status) {
    case JobStatus.completed:
      return AppColors.success;
    case JobStatus.cancelled:
    case JobStatus.expired:
    case JobStatus.draft:
    case JobStatus.quoted:
      return AppColors.inkMuted;
    case JobStatus.disputed:
      return AppColors.danger;
    case JobStatus.delivered:
      // The driver recorded it: his own screen can call that done, but the
      // customer's move is waiting on him, so it is amber until he confirms.
      return asDriver ? AppColors.success : AppColors.warning;
    default:
      return AppColors.info;
  }
}

Color jobStatusFill(JobStatus status, {bool asDriver = false}) {
  switch (status) {
    case JobStatus.completed:
      return AppColors.successTint;
    case JobStatus.delivered:
      return asDriver ? AppColors.successTint : AppColors.warningTint;
    case JobStatus.cancelled:
    case JobStatus.expired:
    case JobStatus.draft:
    case JobStatus.quoted:
      return AppColors.greenTint;
    case JobStatus.disputed:
      return AppColors.dangerTint;
    default:
      return AppColors.infoTint;
  }
}

/// The icon a state wears. Colour alone never carries a status (Hassan,
/// section 4), so every state has a shape beside its words.
IconData jobStatusIcon(JobStatus status, {bool asDriver = false}) {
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
      // The driver's own screen gets the check: he finished his part. The
      // customer's gets the parcel, because their part has not happened yet.
      return asDriver ? Icons.check_circle_rounded : Icons.inventory_2_outlined;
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
