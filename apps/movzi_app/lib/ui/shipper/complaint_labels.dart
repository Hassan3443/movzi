import 'package:movzi_app/core/material.dart';

import '../../l10n/app_localizations.dart';
import '../shared/status_badge.dart';

/// The words a customer reads for values the server stores as keys.
///
/// A key this build does not know returns null rather than printing the token:
/// a customer must never see `upheld_shipper` on their own complaint. Callers
/// leave the row out when the label is null.

/// The problem type the customer picked when they reported it.
String? disputeCategoryLabel(AppLocalizations l10n, String? id) {
  switch (id) {
    case 'damaged':
      return l10n.disputeCatDamaged;
    case 'missing':
      return l10n.disputeCatMissing;
    case 'not_delivered':
      return l10n.disputeCatNotDelivered;
    case 'amount':
      return l10n.disputeCatAmount;
    case 'driver':
      return l10n.disputeCatDriver;
    case 'other':
      return l10n.disputeCatOther;
    default:
      return null;
  }
}

/// What ops decided, in the customer's words.
String? complaintOutcomeLabel(AppLocalizations l10n, String? outcome) {
  switch (outcome) {
    case 'upheld_shipper':
      return l10n.complaintOutcomeShipper;
    case 'upheld_driver':
      return l10n.complaintOutcomeDriver;
    case 'split':
      return l10n.complaintOutcomeSplit;
    case 'no_action':
      return l10n.complaintOutcomeNone;
    default:
      return null;
  }
}

/// The complaint's own state: the three the system records, not a guess.
String complaintStateLabel(AppLocalizations l10n, String state) {
  switch (state) {
    // The case is not being reviewed right now: it is with the customer, and the
    // word beside it says so. "Under review" would be a small lie about who is
    // holding the case.
    case 'awaiting_info':
      return l10n.complaintAwaitingInfoTitle;
    case 'resolved':
      return l10n.complaintFilterResolved;
    case 'appealed':
      return l10n.complaintFilterAppealed;
    default:
      return l10n.complaintFilterOpen;
  }
}

/// Colour beside the word, never instead of it.
StatusTone complaintStateTone(String state) {
  switch (state) {
    case 'awaiting_info':
      return StatusTone.progress;
    case 'resolved':
      return StatusTone.success;
    case 'appealed':
      return StatusTone.progress;
    default:
      return StatusTone.pending;
  }
}

/// One step of the complaint timeline, in the customer's words.
String complaintStepLabel(AppLocalizations l10n, String type) {
  switch (type) {
    case 'dispute_raised':
      return l10n.complaintStepRaised;
    case 'dispute_opened':
      return l10n.complaintStepOpened;
    case 'dispute_resolved':
      return l10n.complaintStepResolved;
    case 'dispute_settlement':
      return l10n.complaintStepSettlement;
    case 'appeal_raised':
      return l10n.complaintStepAppealRaised;
    case 'appeal_decided':
      return l10n.complaintStepAppealDecided;
    default:
      return l10n.complaintStepDecisionPending;
  }
}

IconData complaintStepIcon(String type) {
  switch (type) {
    case 'dispute_raised':
      return Icons.mark_email_read_outlined;
    case 'dispute_opened':
      return Icons.search_rounded;
    case 'dispute_resolved':
      return Icons.gavel_rounded;
    case 'dispute_settlement':
      return Icons.payments_outlined;
    case 'appeal_raised':
      return Icons.campaign_outlined;
    case 'appeal_decided':
      return Icons.fact_check_outlined;
    default:
      return Icons.flag_outlined;
  }
}
