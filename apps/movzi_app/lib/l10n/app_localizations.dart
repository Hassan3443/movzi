// GENERATED from lib/l10n/app_ar.arb and app_en.arb. Do not edit by hand.
// Regenerate by running the repo's own generator from lib/l10n:
//   python3 ../../tool/gen_l10n.py
// Check that a regeneration changes nothing:
//   python3 ../../tool/gen_l10n.py --check
// There is deliberately no l10n.yaml: Flutter's gen-l10n emits a different class
// without the isArabic getter that the app calls, so `pub get` must not touch
// this file.
//
// Arabic is the default: [supportedLocales] puts ar first, and the fallback
// catalogue is Arabic. English is complete, not a partial translation.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/formatting/money_format.dart';
import '../core/formatting/plural.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? instance =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(
      instance != null,
      'AppLocalizations.of() called with a context that has no '
      'AppLocalizations above it. Wrap the app in MaterialApp with '
      'AppLocalizations.delegate.',
    );
    return instance!;
  }

  /// True when the active locale is Arabic. Screens use this only for
  /// formatters and for choosing between Arabic and Latin numerals; layout
  /// direction comes from [Directionality], never from this flag.
  bool get isArabic => locale.languageCode == 'ar';

  String _s(String key) {
    final Map<String, String> table =
        _catalog[locale.languageCode] ?? _catalog['ar']!;
    return table[key] ?? _catalog['en']![key] ?? key;
  }

  String get appName => _s("appName");
  String get appTagline => _s("appTagline");
  String get roleShipper => _s("roleShipper");
  String get roleDriver => _s("roleDriver");
  String get continueLabel => _s("continueLabel");
  String get back => _s("back");
  String get cancel => _s("cancel");
  String get confirm => _s("confirm");
  String get retry => _s("retry");
  String get save => _s("save");
  String get close => _s("close");
  String get done => _s("done");
  String get next => _s("next");
  String get add => _s("add");
  String get remove => _s("remove");
  String get edit => _s("edit");
  String get loading => _s("loading");
  String get errorTitle => _s("errorTitle");
  String get errorBody => _s("errorBody");
  String get emptyTitle => _s("emptyTitle");
  String get emptyBody => _s("emptyBody");
  String get offlineTitle => _s("offlineTitle");
  String get offlineBody => _s("offlineBody");
  String get syncing => _s("syncing");
  String get synced => _s("synced");
  String pendingSync(String count) => _s("pendingSync").replaceAll('{count}', count);
  String syncFailed(String count) => _s("syncFailed").replaceAll('{count}', count);
  String get syncFailedAction => _s("syncFailedAction");
  String get requiredField => _s("requiredField");
  String get invalidPhone => _s("invalidPhone");
  String get invalidCode => _s("invalidCode");
  String get logout => _s("logout");
  String get language => _s("language");
  String get accountTitle => _s("accountTitle");
  String get signInTitle => _s("signInTitle");
  String get signInSubtitle => _s("signInSubtitle");
  String get demoSignIn => _s("demoSignIn");
  String get demoSignInHint => _s("demoSignInHint");
  String get demoUnavailable => _s("demoUnavailable");
  String get phoneLabel => _s("phoneLabel");
  String get phoneHint => _s("phoneHint");
  String get sendCode => _s("sendCode");
  String get otpTitle => _s("otpTitle");
  String otpSubtitle(String phone) => _s("otpSubtitle").replaceAll('{phone}', phone);
  String get otpLabel => _s("otpLabel");
  String get conditionTitle => _s("conditionTitle");
  String get conditionBody => _s("conditionBody");
  String get conditionAddPhoto => _s("conditionAddPhoto");
  String get conditionSave => _s("conditionSave");
  String get conditionSaved => _s("conditionSaved");
  String get conditionQueued => _s("conditionQueued");
  String get conditionRequired => _s("conditionRequired");
  String get conditionMaxReached => _s("conditionMaxReached");
  String get verifyCode => _s("verifyCode");
  String get resendCode => _s("resendCode");
  String devCodeNotice(String code) => _s("devCodeNotice").replaceAll('{code}', code);
  String get nameLabel => _s("nameLabel");
  String get nameHint => _s("nameHint");
  String get signInAsDriver => _s("signInAsDriver");
  String get signInAsShipper => _s("signInAsShipper");
  String get driverSignInHint => _s("driverSignInHint");
  String get shipperHomeTitle => _s("shipperHomeTitle");
  String shipperGreeting(String name) => _s("shipperGreeting").replaceAll('{name}', name);
  String get newMove => _s("newMove");
  String get newMoveBody => _s("newMoveBody");
  String get activeMove => _s("activeMove");
  String get requestedMove => _s("requestedMove");
  String get noActiveMove => _s("noActiveMove");
  String get noActiveMoveBody => _s("noActiveMoveBody");
  String get recentMoves => _s("recentMoves");
  String get seeAll => _s("seeAll");
  String priceFrom(String amount) => _s("priceFrom").replaceAll('{amount}', amount);
  String get howItWorksTitle => _s("howItWorksTitle");
  String get howItWorks1 => _s("howItWorks1");
  String get howItWorks2 => _s("howItWorks2");
  String get howItWorks3 => _s("howItWorks3");
  String stepOf(String step, String total) => _s("stepOf").replaceAll('{step}', step).replaceAll('{total}', total);
  String get stepWhat => _s("stepWhat");
  String get stepWhere => _s("stepWhere");
  String get stepWhen => _s("stepWhen");
  String get stepPrice => _s("stepPrice");
  String get stepConfirm => _s("stepConfirm");
  String get whatTitle => _s("whatTitle");
  String get whatSubtitle => _s("whatSubtitle");
  String get itemCategoryLabel => _s("itemCategoryLabel");
  String get addItem => _s("addItem");
  String get itemQuantity => _s("itemQuantity");
  String itemCount(String count) => _s("itemCount").replaceAll('{count}', count);
  String get pricePending => _s("pricePending");
  String get itemDimensions => _s("itemDimensions");
  String get itemLength => _s("itemLength");
  String get itemWidth => _s("itemWidth");
  String get itemHeight => _s("itemHeight");
  String get itemWeight => _s("itemWeight");
  String get categoryFurniture => _s("categoryFurniture");
  String get furnitureWhat => _s("furnitureWhat");
  String get furnitureSofa => _s("furnitureSofa");
  String get furnitureBed => _s("furnitureBed");
  String get furnitureWardrobe => _s("furnitureWardrobe");
  String get furnitureOther => _s("furnitureOther");
  String get categoryAppliance => _s("categoryAppliance");
  String get categoryCartons => _s("categoryCartons");
  String get categoryStock => _s("categoryStock");
  String get categoryOther => _s("categoryOther");
  String get photosTitle => _s("photosTitle");
  String get photosSubtitle => _s("photosSubtitle");
  String get addPhoto => _s("addPhoto");
  String photosCount(String count) => _s("photosCount").replaceAll('{count}', count);
  String get needsLoadingHelp => _s("needsLoadingHelp");
  String get needsLoadingHelpHint => _s("needsLoadingHelpHint");
  String get stairsLabel => _s("stairsLabel");
  String get stairsHint => _s("stairsHint");
  String get whereTitle => _s("whereTitle");
  String get whereSubtitle => _s("whereSubtitle");
  String get pickupLabel => _s("pickupLabel");
  String get pickupHint => _s("pickupHint");
  String get dropoffLabel => _s("dropoffLabel");
  String get dropoffHint => _s("dropoffHint");
  String get pickupAddressLabel => _s("pickupAddressLabel");
  String get pickupAddressHint => _s("pickupAddressHint");
  String get dropoffAddressLabel => _s("dropoffAddressLabel");
  String get dropoffAddressHint => _s("dropoffAddressHint");
  String get selectZone => _s("selectZone");
  String get zoneSearchHint => _s("zoneSearchHint");
  String get distanceLabel => _s("distanceLabel");
  String get sameZoneWarning => _s("sameZoneWarning");
  String get whenTitle => _s("whenTitle");
  String get whenSubtitle => _s("whenSubtitle");
  String get whenNow => _s("whenNow");
  String get whenNowHint => _s("whenNowHint");
  String get whenScheduled => _s("whenScheduled");
  String get whenScheduledHint => _s("whenScheduledHint");
  String get pickDate => _s("pickDate");
  String get dayToday => _s("dayToday");
  String get dayTomorrow => _s("dayTomorrow");
  String get slotsTitle => _s("slotsTitle");
  String get slotGoneNotice => _s("slotGoneNotice");
  String takeNearestSlot(String when) => _s("takeNearestSlot").replaceAll('{when}', when);
  String get slotPastHint => _s("slotPastHint");
  String get pickTime => _s("pickTime");
  String scheduledFor(String when) => _s("scheduledFor").replaceAll('{when}', when);
  String get priceTitle => _s("priceTitle");
  String get priceSubtitle => _s("priceSubtitle");
  String get recommendedVehicle => _s("recommendedVehicle");
  String get nearCeilingTitle => _s("nearCeilingTitle");
  String get nearCeilingBody => _s("nearCeilingBody");
  String get nearCeilingAction => _s("nearCeilingAction");
  String get whyThisVehicle => _s("whyThisVehicle");
  String whyThisVehicleBody(String volume, String weight, String vehicle, String capacity, String payload) => _s("whyThisVehicleBody").replaceAll('{volume}', volume).replaceAll('{weight}', weight).replaceAll('{vehicle}', vehicle).replaceAll('{capacity}', capacity).replaceAll('{payload}', payload);
  String get changeVehicle => _s("changeVehicle");
  String vehicleCapacity(String payload, String volume) => _s("vehicleCapacity").replaceAll('{payload}', payload).replaceAll('{volume}', volume);
  String get stageRequested => _s("stageRequested");
  String get stageComingToPickup => _s("stageComingToPickup");
  String get stageOnTheWay => _s("stageOnTheWay");
  String get stageDelivered => _s("stageDelivered");
  String get stageRequestedShort => _s("stageRequestedShort");
  String get stageComingToPickupShort => _s("stageComingToPickupShort");
  String get stageOnTheWayShort => _s("stageOnTheWayShort");
  String get stageDeliveredShort => _s("stageDeliveredShort");
  String get stageCancelled => _s("stageCancelled");
  String get stageDisputed => _s("stageDisputed");
  String get statusNow => _s("statusNow");
  String get loadLabel => _s("loadLabel");
  String get sizeDecidesClass => _s("sizeDecidesClass");
  String get loadOverMax => _s("loadOverMax");
  String get priceFixed => _s("priceFixed");
  String get priceBreakdownTitle => _s("priceBreakdownTitle");
  String get baseFare => _s("baseFare");
  String get distanceCharge => _s("distanceCharge");
  String get loadingHelp => _s("loadingHelp");
  String get stairsCharge => _s("stairsCharge");
  String get waitingCharge => _s("waitingCharge");
  String get returnLeg => _s("returnLeg");
  String get totalLabel => _s("totalLabel");
  String get commissionLabel => _s("commissionLabel");
  String get driverPayoutLabel => _s("driverPayoutLabel");
  String get alternativesTitle => _s("alternativesTitle");
  String quoteExpiresIn(String time) => _s("quoteExpiresIn").replaceAll('{time}', time);
  String get quoteExpired => _s("quoteExpired");
  String get refreshQuote => _s("refreshQuote");
  String get getPrice => _s("getPrice");
  String get returnLegAvailable => _s("returnLegAvailable");
  String get returnLegNote => _s("returnLegNote");
  String get confirmTitle => _s("confirmTitle");
  String get confirmSubtitle => _s("confirmSubtitle");
  String get paymentMethod => _s("paymentMethod");
  String get payCash => _s("payCash");
  String get payCashHint => _s("payCashHint");
  String get payOnline => _s("payOnline");
  String get payOnlineHint => _s("payOnlineHint");
  String get payOnlineUnavailable => _s("payOnlineUnavailable");
  String get receiverName => _s("receiverName");
  String get senderTitle => _s("senderTitle");
  String get receiverTitle => _s("receiverTitle");
  String get receiverPhone => _s("receiverPhone");
  String get notesLabel => _s("notesLabel");
  String get notesHint => _s("notesHint");
  String get summaryTitle => _s("summaryTitle");
  String get detailsUnavailable => _s("detailsUnavailable");
  String staleSummary(String when) => _s("staleSummary").replaceAll('{when}', when);
  String get summaryEmpty => _s("summaryEmpty");
  String get confirmBooking => _s("confirmBooking");
  String get quoteExpiredNotice => _s("quoteExpiredNotice");
  String quotePriceChanged(String now, String was) => _s("quotePriceChanged").replaceAll('{now}', now).replaceAll('{was}', was);
  String get bookingSuccess => _s("bookingSuccess");
  String get bookingSuccessBody => _s("bookingSuccessBody");
  String get viewTracking => _s("viewTracking");
  String get trackingTitle => _s("trackingTitle");
  String get statusTimeline => _s("statusTimeline");
  String get statusDraft => _s("statusDraft");
  String get statusQuoted => _s("statusQuoted");
  String get statusRequested => _s("statusRequested");
  String get statusAssigned => _s("statusAssigned");
  String get statusEnRoutePickup => _s("statusEnRoutePickup");
  String get statusAtPickup => _s("statusAtPickup");
  String get statusLoaded => _s("statusLoaded");
  String get statusInTransit => _s("statusInTransit");
  String get statusAtDropoff => _s("statusAtDropoff");
  String get statusDelivered => _s("statusDelivered");
  String get statusCompleted => _s("statusCompleted");
  String get statusCancelled => _s("statusCancelled");
  String get statusExpired => _s("statusExpired");
  String get statusDisputed => _s("statusDisputed");
  String get driverLabel => _s("driverLabel");
  String get callDriver => _s("callDriver");
  String get jobOtpTitle => _s("jobOtpTitle");
  String get jobOtpBody => _s("jobOtpBody");
  String cancelCardTitle(String when) => _s("cancelCardTitle").replaceAll('{when}', when);
  String get cancelFeeLabel => _s("cancelFeeLabel");
  String get cancelPaidLabel => _s("cancelPaidLabel");
  String get cancelRefundLabel => _s("cancelRefundLabel");
  String get cancelNothingPaid => _s("cancelNothingPaid");
  String rebookedFrom(String ref) => _s("rebookedFrom").replaceAll('{ref}', ref);
  String get rebookAction => _s("rebookAction");
  String get searchAgainAction => _s("searchAgainAction");
  String get returnTitle => _s("returnTitle");
  String get returnBody => _s("returnBody");
  String get openReturnRoute => _s("openReturnRoute");
  String get recordReturn => _s("recordReturn");
  String get returnRecorded => _s("returnRecorded");
  String get returnAddressLabel => _s("returnAddressLabel");
  String get compensationLabel => _s("compensationLabel");
  String get cancelJob => _s("cancelJob");
  String get cancelJobTitle => _s("cancelJobTitle");
  String get cancelJobBody => _s("cancelJobBody");
  String get cancelReasonLabel => _s("cancelReasonLabel");
  String get keepJob => _s("keepJob");
  String get cancelConfirm => _s("cancelConfirm");
  String requestedAt(String when) => _s("requestedAt").replaceAll('{when}', when);
  String get trackPositionOld => _s("trackPositionOld");
  String lastSyncAt(String when) => _s("lastSyncAt").replaceAll('{when}', when);
  String trackLastUpdate(String when) => _s("trackLastUpdate").replaceAll('{when}', when);
  String get awaitingDriver => _s("awaitingDriver");
  String get awaitingDriverBody => _s("awaitingDriverBody");
  String get noTrackYet => _s("noTrackYet");
  String get trackAwaitingDriver => _s("trackAwaitingDriver");
  String get pickupLabelShort => _s("pickupLabelShort");
  String get dropoffLabelShort => _s("dropoffLabelShort");
  String get otpShareHint => _s("otpShareHint");
  String get otpFallback => _s("otpFallback");
  String get deliveryConfirmTitle => _s("deliveryConfirmTitle");
  String get deliveryConfirmBody => _s("deliveryConfirmBody");
  String get deliveryConfirmState => _s("deliveryConfirmState");
  String get confirmReceipt => _s("confirmReceipt");
  String get reportProblem => _s("reportProblem");
  String get proofPhotos => _s("proofPhotos");
  String deliveredAt(String when) => _s("deliveredAt").replaceAll('{when}', when);
  String get rateDriver => _s("rateDriver");
  String get ratingTitle => _s("ratingTitle");
  String get ratingSubtitle => _s("ratingSubtitle");
  String get ratingCommentHint => _s("ratingCommentHint");
  String get ratingCommentFieldHint => _s("ratingCommentFieldHint");
  String get ratingTagsTitle => _s("ratingTagsTitle");
  String get tagOnTime => _s("tagOnTime");
  String get tagCareful => _s("tagCareful");
  String get tagPolite => _s("tagPolite");
  String get tagGoodValue => _s("tagGoodValue");
  String get tagHelped => _s("tagHelped");
  String get submitRating => _s("submitRating");
  String get ratingThanks => _s("ratingThanks");
  String get ratingThanksBody => _s("ratingThanksBody");
  String get backToHome => _s("backToHome");
  String starsLabel(String count) => _s("starsLabel").replaceAll('{count}', count);
  String get historyTitle => _s("historyTitle");
  String get historyEmpty => _s("historyEmpty");
  String get historyEmptyBody => _s("historyEmptyBody");
  String get filterAll => _s("filterAll");
  String get filterActive => _s("filterActive");
  String get filterCompleted => _s("filterCompleted");
  String get filterCancelled => _s("filterCancelled");
  String jobNumber(String id) => _s("jobNumber").replaceAll('{id}', id);
  String get repeatJob => _s("repeatJob");
  String get onboardingTitle => _s("onboardingTitle");
  String get onboardingSubtitle => _s("onboardingSubtitle");
  String get kycTitle => _s("kycTitle");
  String get kycSubtitle => _s("kycSubtitle");
  String get kycIdFront => _s("kycIdFront");
  String get kycIdBack => _s("kycIdBack");
  String get kycLicence => _s("kycLicence");
  String get kycVehicleRegistration => _s("kycVehicleRegistration");
  String get kycVehiclePhoto => _s("kycVehiclePhoto");
  String get kycVehicleClass => _s("kycVehicleClass");
  String get kycPlate => _s("kycPlate");
  String get plateHint => _s("plateHint");
  String get kycSubmit => _s("kycSubmit");
  String get kycSubmittedTitle => _s("kycSubmittedTitle");
  String get kycSubmittedBody => _s("kycSubmittedBody");
  String get kycPendingTitle => _s("kycPendingTitle");
  String get kycPendingBody => _s("kycPendingBody");
  String get kycRejectedTitle => _s("kycRejectedTitle");
  String get kycRejectedBody => _s("kycRejectedBody");
  String get kycApprovedTitle => _s("kycApprovedTitle");
  String get kycApprovedBody => _s("kycApprovedBody");
  String get kycAllRequired => _s("kycAllRequired");
  String get kycPhotoHint => _s("kycPhotoHint");
  String get kycRetake => _s("kycRetake");
  String get feedTitle => _s("feedTitle");
  String get feedAvailable => _s("feedAvailable");
  String get feedUnavailable => _s("feedUnavailable");
  String feedAvailableBody(String zone) => _s("feedAvailableBody").replaceAll('{zone}', zone);
  String get feedUnavailableBody => _s("feedUnavailableBody");
  String get feedEmpty => _s("feedEmpty");
  String get feedEmptyBody => _s("feedEmptyBody");
  String get acceptJob => _s("acceptJob");
  String get bidJob => _s("bidJob");
  String get bidAmount => _s("bidAmount");
  String get bidSubmit => _s("bidSubmit");
  String get bidPlaced => _s("bidPlaced");
  String jobDistance(String km) => _s("jobDistance").replaceAll('{km}', km);
  String jobPayout(String amount) => _s("jobPayout").replaceAll('{amount}', amount);
  String get offeredJobs => _s("offeredJobs");
  String get myActiveJobs => _s("myActiveJobs");
  String get biddable => _s("biddable");
  String get noActiveJobs => _s("noActiveJobs");
  String get noActiveJobsBody => _s("noActiveJobsBody");
  String get activeJobTitle => _s("activeJobTitle");
  String get jobActionsTitle => _s("jobActionsTitle");
  String get advanceToEnRoute => _s("advanceToEnRoute");
  String get advanceToAtPickup => _s("advanceToAtPickup");
  String get advanceToLoaded => _s("advanceToLoaded");
  String get advanceToInTransit => _s("advanceToInTransit");
  String get advanceToAtDropoff => _s("advanceToAtDropoff");
  String get confirmAdvanceTitle => _s("confirmAdvanceTitle");
  String get confirmAdvanceBody => _s("confirmAdvanceBody");
  String get callShipper => _s("callShipper");
  String get shipperLabel => _s("shipperLabel");
  String get mapButton => _s("mapButton");
  String get kycStatusLabel => _s("kycStatusLabel");
  String get driverVehicleTitle => _s("driverVehicleTitle");
  String get kycNotStarted => _s("kycNotStarted");
  String get navigationHint => _s("navigationHint");
  String waitingTimer(String time) => _s("waitingTimer").replaceAll('{time}', time);
  String get waitingStart => _s("waitingStart");
  String get jobCompletedTitle => _s("jobCompletedTitle");
  String get jobCompletedBody => _s("jobCompletedBody");
  String get statusLocked => _s("statusLocked");
  String get podStart => _s("podStart");
  String get podTitle => _s("podTitle");
  String get podStepOtp => _s("podStepOtp");
  String get podStepPhotos => _s("podStepPhotos");
  String get podStepSignature => _s("podStepSignature");
  String get podOtpTitle => _s("podOtpTitle");
  String get podOtpBody => _s("podOtpBody");
  String get podOtpHint => _s("podOtpHint");
  String get podOtpVerify => _s("podOtpVerify");
  String get podOtpWrong => _s("podOtpWrong");
  String get podOtpOk => _s("podOtpOk");
  String get podPhotosTitle => _s("podPhotosTitle");
  String get podPhotosBody => _s("podPhotosBody");
  String get podPhotoUnavailable => _s("podPhotoUnavailable");
  String get podPhotoFromGallery => _s("podPhotoFromGallery");
  String get podSignatureTitle => _s("podSignatureTitle");
  String get podSignatureBody => _s("podSignatureBody");
  String get podSignatureClear => _s("podSignatureClear");
  String get podSignatureRequired => _s("podSignatureRequired");
  String get podSubmit => _s("podSubmit");
  String get podSubmittedTitle => _s("podSubmittedTitle");
  String get podSubmittedBody => _s("podSubmittedBody");
  String get podOfflineQueued => _s("podOfflineQueued");
  String podGeofenceWarning(String meters) => _s("podGeofenceWarning").replaceAll('{meters}', meters);
  String get podGeofenceOk => _s("podGeofenceOk");
  String get podRetrySync => _s("podRetrySync");
  String get walletTitle => _s("walletTitle");
  String get walletBalance => _s("walletBalance");
  String get walletBalanceHint => _s("walletBalanceHint");
  String get walletPending => _s("walletPending");
  String get walletCommissionOwed => _s("walletCommissionOwed");
  String get walletEntries => _s("walletEntries");
  String get walletEmpty => _s("walletEmpty");
  String get walletEmptyBody => _s("walletEmptyBody");
  String get earningsToday => _s("earningsToday");
  String get earningsWeek => _s("earningsWeek");
  String get earningsMonth => _s("earningsMonth");
  String get jobEarnings => _s("jobEarnings");
  String get withdrawalInfo => _s("withdrawalInfo");
  String get commissionCapWarning => _s("commissionCapWarning");
  String get entryCommission => _s("entryCommission");
  String get entryPayout => _s("entryPayout");
  String get entryBonus => _s("entryBonus");
  String get entryAdjustment => _s("entryAdjustment");
  String get entryCashCommissionOwed => _s("entryCashCommissionOwed");
  String get entryPayoutSettled => _s("entryPayoutSettled");
  String get entryDeduction => _s("entryDeduction");
  String get entryDeductionReason => _s("entryDeductionReason");
  String get entryRemittance => _s("entryRemittance");
  String get entryReversal => _s("entryReversal");
  String get entryCancellationFee => _s("entryCancellationFee");
  String get errNetwork => _s("errNetwork");
  String get errTimeout => _s("errTimeout");
  String get errUnauthorized => _s("errUnauthorized");
  String get errForbidden => _s("errForbidden");
  String get errNotFound => _s("errNotFound");
  String get errConflict => _s("errConflict");
  String get errValidation => _s("errValidation");
  String get errServer => _s("errServer");
  String get errUnknown => _s("errUnknown");
  String get errQuoteExpired => _s("errQuoteExpired");
  String get errOfflineQueued => _s("errOfflineQueued");
  String get errLocationDenied => _s("errLocationDenied");
  String get sendLocationNow => _s("sendLocationNow");
  String get errCameraDenied => _s("errCameraDenied");
  String get reportProblemBody => _s("reportProblemBody");
  String get reportProblemSent => _s("reportProblemSent");
  String get podSignatureHint => _s("podSignatureHint");
  String get driverKycWaiting => _s("driverKycWaiting");
  String get feedZoneLabel => _s("feedZoneLabel");
  String get bidAmountHint => _s("bidAmountHint");
  String get earningsEmpty => _s("earningsEmpty");
  String get earningsEmptyBody => _s("earningsEmptyBody");
  String get walletPayout => _s("walletPayout");
  String get activeJobNone => _s("activeJobNone");
  String get availabilityOn => _s("availabilityOn");
  String get availabilityOff => _s("availabilityOff");
  String get plateRequired => _s("plateRequired");
  String get vehicleRequired => _s("vehicleRequired");
  String get payUnknown => _s("payUnknown");
  String get moreMoves => _s("moreMoves");
  String get noFilterMoves => _s("noFilterMoves");
  String get firstItem => _s("firstItem");
  String get futureTime => _s("futureTime");
  String get reviewMove => _s("reviewMove");
  String get selectedVehicle => _s("selectedVehicle");
  String get lastPosition => _s("lastPosition");
  String get trackFailed => _s("trackFailed");
  String get ratingFailed => _s("ratingFailed");
  String get photoMissing => _s("photoMissing");
  String get checkStatus => _s("checkStatus");
  String get documentsReady => _s("documentsReady");
  String get bidInvalid => _s("bidInvalid");
  String get bidFailed => _s("bidFailed");
  String get moreOffers => _s("moreOffers");
  String get goOnline => _s("goOnline");
  String get availabilityFailed => _s("availabilityFailed");
  String get callReceiver => _s("callReceiver");
  String get compareVehicles => _s("compareVehicles");
  String get comparisonOnly => _s("comparisonOnly");
  String get backToQuote => _s("backToQuote");
  String get comparisonPrice => _s("comparisonPrice");
  String get conditionRecovery => _s("conditionRecovery");
  String get conditionRetry => _s("conditionRetry");
  String get verificationStatus => _s("verificationStatus");
  String get navHome => _s("navHome");
  String get navJobs => _s("navJobs");
  String get navActive => _s("navActive");
  String get navOffers => _s("navOffers");
  String get moveNow => _s("moveNow");
  String get startHint => _s("startHint");
  String get paymentHistory => _s("paymentHistory");
  String get paymentHistoryHint => _s("paymentHistoryHint");
  String get routeHint => _s("routeHint");
  String get mapMissing => _s("mapMissing");
  String get cashEarnings => _s("cashEarnings");
  String get pendingEarnings => _s("pendingEarnings");
  String get noPayments => _s("noPayments");
  String get otherCharge => _s("otherCharge");
  String get loginCodeError => _s("loginCodeError");
  String get unreachable => _s("unreachable");
  String get notVerified => _s("notVerified");
  String get photoAddHint => _s("photoAddHint");
  String get tripCount => _s("tripCount");
  String get reloadMap => _s("reloadMap");
  String get lowRatingHint => _s("lowRatingHint");
  String get shipperSpentLabel => _s("shipperSpentLabel");
  String get shipperSpentHint => _s("shipperSpentHint");
  String get shipperExpected => _s("shipperExpected");
  String get shipperCompletedMoves => _s("shipperCompletedMoves");
  String get payCashShort => _s("payCashShort");
  String get payOnlineShort => _s("payOnlineShort");
  String get deliveryDisputedState => _s("deliveryDisputedState");
  String get deliveryDisputedBody => _s("deliveryDisputedBody");
  String cancelFeeBody(String amount) => _s("cancelFeeBody").replaceAll('{amount}', amount);
  String get driverCancelledTitle => _s("driverCancelledTitle");
  String driverCancelledBody(String amount) => _s("driverCancelledBody").replaceAll('{amount}', amount);
  String get cancelReasonRequired => _s("cancelReasonRequired");
  String driverCancelledReturn(String address) => _s("driverCancelledReturn").replaceAll('{address}', address);
  String get driverCancelledReturnNoAddress => _s("driverCancelledReturnNoAddress");
  String shipperCancelledPaidTitle(String amount) => _s("shipperCancelledPaidTitle").replaceAll('{amount}', amount);
  String get shipperCancelledPaidBody => _s("shipperCancelledPaidBody");
  String get shipperCancelledReasonLabel => _s("shipperCancelledReasonLabel");
  String get moveRefLabel => _s("moveRefLabel");
  String get trackCancelledNoMap => _s("trackCancelledNoMap");
  String get trackExpiredNoMap => _s("trackExpiredNoMap");
  String trackCancelledAt(String time) => _s("trackCancelledAt").replaceAll('{time}', time);
  String trackExpiredAt(String time) => _s("trackExpiredAt").replaceAll('{time}', time);
  String get editProfile => _s("editProfile");
  String get profileNameLabel => _s("profileNameLabel");
  String get profileEmailLabel => _s("profileEmailLabel");
  String get profileEmailHint => _s("profileEmailHint");
  String get profileSave => _s("profileSave");
  String get profileSaved => _s("profileSaved");
  String get profileNameRequired => _s("profileNameRequired");
  String get phoneChangeTitle => _s("phoneChangeTitle");
  String get phoneChangeBody => _s("phoneChangeBody");
  String get phoneChangeNew => _s("phoneChangeNew");
  String get phoneChangeSend => _s("phoneChangeSend");
  String get phoneChangeCode => _s("phoneChangeCode");
  String get phoneChangeConfirm => _s("phoneChangeConfirm");
  String get phoneChanged => _s("phoneChanged");
  String get phoneChangeLabel => _s("phoneChangeLabel");
  String get phoneChangeTaken => _s("phoneChangeTaken");
  String get accountDelete => _s("accountDelete");
  String get accountDeleteBody => _s("accountDeleteBody");
  String get accountDeleteBlockedMove => _s("accountDeleteBlockedMove");
  String get accountDeleteBlockedMoney => _s("accountDeleteBlockedMoney");
  String get accountDeleteConfirm => _s("accountDeleteConfirm");
  String get payTitle => _s("payTitle");
  String get payCod => _s("payCod");
  String get payUpdates => _s("payUpdates");
  String get walletStatement => _s("walletStatement");
  String get opsQueueTitle => _s("opsQueueTitle");
  String get opsApprove => _s("opsApprove");
  String get opsReject => _s("opsReject");
  String get opsRejectTitle => _s("opsRejectTitle");
  String get opsRejectReason => _s("opsRejectReason");
  String get opsRejectPaper => _s("opsRejectPaper");
  String get opsRejectAllPapers => _s("opsRejectAllPapers");
  String get opsReasonRequired => _s("opsReasonRequired");
  String get opsDocuments => _s("opsDocuments");
  String get opsStatusPending => _s("opsStatusPending");
  String get opsColName => _s("opsColName");
  String get opsColVehicle => _s("opsColVehicle");
  String get opsColSubmitted => _s("opsColSubmitted");
  String get opsColState => _s("opsColState");
  String opsApproveUnseen(String label) => _s("opsApproveUnseen").replaceAll('{label}', label);
  String get opsApproveUnseenGo => _s("opsApproveUnseenGo");
  String get opsPaperUnavailable => _s("opsPaperUnavailable");
  String get opsPaperUnavailableBody => _s("opsPaperUnavailableBody");
  String get opsPlate => _s("opsPlate");
  String get opsClass => _s("opsClass");
  String get opsSubmitted => _s("opsSubmitted");
  String get opsEmpty => _s("opsEmpty");
  String get opsApprovedToast => _s("opsApprovedToast");
  String get opsRejectedToast => _s("opsRejectedToast");
  String get opsWaiting => _s("opsWaiting");
  String get docIdFront => _s("docIdFront");
  String get docIdBack => _s("docIdBack");
  String get docLicence => _s("docLicence");
  String get docRegistration => _s("docRegistration");
  String get docVehiclePhoto => _s("docVehiclePhoto");
  String get receiptOpen => _s("receiptOpen");
  String get handoverCode => _s("handoverCode");
  String liveMovesCount(String count) => _s("liveMovesCount").replaceAll('{count}', count);
  String get conditionNeedTwo => _s("conditionNeedTwo");
  String conditionPhotoRule(String count) => _s("conditionPhotoRule").replaceAll('{count}', count);
  String get requestArrivedBeforePause => _s("requestArrivedBeforePause");
  String get nameRequired => _s("nameRequired");
  String kycMissingNext(String items) => _s("kycMissingNext").replaceAll('{items}', items);
  String get kycReviewTitle => _s("kycReviewTitle");
  String get kycStageIdentity => _s("kycStageIdentity");
  String get kycStageVehicle => _s("kycStageVehicle");
  String get kycNext => _s("kycNext");
  String get kycBack => _s("kycBack");
  String get kycPaperApproved => _s("kycPaperApproved");
  String get kycPaperPending => _s("kycPaperPending");
  String get kycPaperRejected => _s("kycPaperRejected");
  String get kycPaperKept => _s("kycPaperKept");
  String get kycPaperRetake => _s("kycPaperRetake");
  String get kycReviewNote => _s("kycReviewNote");
  String itemLine(String category, String count) => _s("itemLine").replaceAll('{category}', category).replaceAll('{count}', count);
  String get piecesOne => _s("piecesOne");
  String get piecesTwo => _s("piecesTwo");
  String piecesCount(String count) => _s("piecesCount").replaceAll('{count}', count);
  String get iamReceiver => _s("iamReceiver");
  String get iamReceiverHint => _s("iamReceiverHint");
  String get receiverElseHint => _s("receiverElseHint");
  String get cancelPolicyTitle => _s("cancelPolicyTitle");
  String get cancelPolicyBody => _s("cancelPolicyBody");
  String confirmBookingAmount(String amount) => _s("confirmBookingAmount").replaceAll('{amount}', amount);
  String aboutPct(String pct) => _s("aboutPct").replaceAll('{pct}', pct);
  String get refresh => _s("refresh");
  String mapRouteDescription(String from, String to) => _s("mapRouteDescription").replaceAll('{from}', from).replaceAll('{to}', to);
  String get itemRemoved => _s("itemRemoved");
  String get photoRemoved => _s("photoRemoved");
  String get undo => _s("undo");
  String get statusAssignedToMe => _s("statusAssignedToMe");
  String get disputeTitle => _s("disputeTitle");
  String get disputeReasonHint => _s("disputeReasonHint");
  String get disputeReasonRequired => _s("disputeReasonRequired");
  String get disputePhotosOptional => _s("disputePhotosOptional");
  String get disputeAddPhoto => _s("disputeAddPhoto");
  String get disputeSubmit => _s("disputeSubmit");
  String get disputeSent => _s("disputeSent");
  String get disputeBanner => _s("disputeBanner");
  String get disputeUnderReview => _s("disputeUnderReview");
  String get disputeResolvedLabel => _s("disputeResolvedLabel");
  String get opsTabKyc => _s("opsTabKyc");
  String get opsTabReturns => _s("opsTabReturns");
  String get opsReturnsEmpty => _s("opsReturnsEmpty");
  String get opsDriverShare => _s("opsDriverShare");
  String get opsReturnBack => _s("opsReturnBack");
  String get opsReturnOut => _s("opsReturnOut");
  String get opsTabDisputes => _s("opsTabDisputes");
  String get opsDisputesEmpty => _s("opsDisputesEmpty");
  String get opsDisputeOpen => _s("opsDisputeOpen");
  String get opsDisputeResolved => _s("opsDisputeResolved");
  String get opsDisputeResolve => _s("opsDisputeResolve");
  String get opsDisputeOutcome => _s("opsDisputeOutcome");
  String get opsDisputeOutcomeHint => _s("opsDisputeOutcomeHint");
  String get opsDisputeResolveToast => _s("opsDisputeResolveToast");
  String get opsDisputeReasonLabel => _s("opsDisputeReasonLabel");
  String get opsDisputePhotos => _s("opsDisputePhotos");
  String get opsDisputeRaisedBy => _s("opsDisputeRaisedBy");
  String get opsOutcomeShipper => _s("opsOutcomeShipper");
  String get opsOutcomeDriver => _s("opsOutcomeDriver");
  String get opsOutcomeSplit => _s("opsOutcomeSplit");
  String get opsOutcomeNone => _s("opsOutcomeNone");
  String get opsDisputePickOutcome => _s("opsDisputePickOutcome");
  String get pickStars => _s("pickStars");
  String get searchMovesHint => _s("searchMovesHint");
  String get dateFilterAll => _s("dateFilterAll");
  String get dateFilterToday => _s("dateFilterToday");
  String get dateFilterWeek => _s("dateFilterWeek");
  String get dateFilterMonth => _s("dateFilterMonth");
  String get dateFilterTooltip => _s("dateFilterTooltip");
  String get searchClear => _s("searchClear");
  String get refCopied => _s("refCopied");
  String get plateInvalid => _s("plateInvalid");
  String get takePhotoWithCamera => _s("takePhotoWithCamera");
  String get editPapers => _s("editPapers");
  String get podWaivePhotos => _s("podWaivePhotos");
  String get podWaiveTitle => _s("podWaiveTitle");
  String get podWaiveBody => _s("podWaiveBody");
  String get podWaiveConfirm => _s("podWaiveConfirm");
  String get podWaivedNotice => _s("podWaivedNotice");
  String get proofPhotosWaived => _s("proofPhotosWaived");
  String get proofWaivedNoCamera => _s("proofWaivedNoCamera");
  String get proofWaivedPermission => _s("proofWaivedPermission");
  String get proofWaivedCaptureFailed => _s("proofWaivedCaptureFailed");
  String get proofWaivedNote => _s("proofWaivedNote");
  String get reviewProof => _s("reviewProof");
  String get preflightTitle => _s("preflightTitle");
  String get preflightCondition => _s("preflightCondition");
  String get preflightLocation => _s("preflightLocation");
  String get preflightCode => _s("preflightCode");
  String get preflightOk => _s("preflightOk");
  String get preflightMissing => _s("preflightMissing");
  String get preflightChecking => _s("preflightChecking");
  String get preflightCodeHint => _s("preflightCodeHint");
  String get openLocationSettings => _s("openLocationSettings");
  String get podReceiverFallback => _s("podReceiverFallback");
  String podAgreement(String name) => _s("podAgreement").replaceAll('{name}', name);
  String podCashToDriver(String amount) => _s("podCashToDriver").replaceAll('{amount}', amount);
  String get podProblem => _s("podProblem");
  String get podProblemTitle => _s("podProblemTitle");
  String get podProblemBody => _s("podProblemBody");
  String get podProblemNoNumber => _s("podProblemNoNumber");
  String get podSignFirst => _s("podSignFirst");
  String get myPayments => _s("myPayments");
  String walletBalanceAround(String before, String after) => _s("walletBalanceAround").replaceAll('{before}', before).replaceAll('{after}', after);
  String get payoutStateRequested => _s("payoutStateRequested");
  String get payoutStateProcessing => _s("payoutStateProcessing");
  String get payoutStatePaid => _s("payoutStatePaid");
  String payoutRequestedOn(String at) => _s("payoutRequestedOn").replaceAll('{at}', at);
  String payoutPaidOn(String at) => _s("payoutPaidOn").replaceAll('{at}', at);
  String get payoutTitle => _s("payoutTitle");
  String get payoutUnavailable => _s("payoutUnavailable");
  String payoutTerms(String min, String fee) => _s("payoutTerms").replaceAll('{min}', min).replaceAll('{fee}', fee);
  String payoutTermsFree(String min) => _s("payoutTermsFree").replaceAll('{min}', min);
  String get payoutRequest => _s("payoutRequest");
  String payoutSheetBody(String amount) => _s("payoutSheetBody").replaceAll('{amount}', amount);
  String get payoutBank => _s("payoutBank");
  String get payoutBankAccount => _s("payoutBankAccount");
  String get payoutStateFailed => _s("payoutStateFailed");
  String payoutFailedReason(String reason) => _s("payoutFailedReason").replaceAll('{reason}', reason);
  String payoutAvailableNow(String amount) => _s("payoutAvailableNow").replaceAll('{amount}', amount);
  String get payoutInstapay => _s("payoutInstapay");
  String get payoutWallet => _s("payoutWallet");
  String get payoutInstapayHandle => _s("payoutInstapayHandle");
  String get payoutWalletNumber => _s("payoutWalletNumber");
  String get payoutConfirm => _s("payoutConfirm");
  String payoutBelowMinimum(String min) => _s("payoutBelowMinimum").replaceAll('{min}', min);
  String get arrivalDistanceUnknown => _s("arrivalDistanceUnknown");
  String get newRequest => _s("newRequest");
  String lastUpdate(String when) => _s("lastUpdate").replaceAll('{when}', when);
  String get collectCashTitle => _s("collectCashTitle");
  String get collectCashCollected => _s("collectCashCollected");
  String get collectPrepaidTitle => _s("collectPrepaidTitle");
  String get collectPrepaidBody => _s("collectPrepaidBody");
  String get vehicleShort => _s("vehicleShort");
  String get unitFurnitureOne => _s("unitFurnitureOne");
  String get unitFurnitureTwo => _s("unitFurnitureTwo");
  String unitFurnitureFew(String count) => _s("unitFurnitureFew").replaceAll('{count}', count);
  String unitFurnitureMany(String count) => _s("unitFurnitureMany").replaceAll('{count}', count);
  String get unitApplianceOne => _s("unitApplianceOne");
  String get unitApplianceTwo => _s("unitApplianceTwo");
  String unitApplianceFew(String count) => _s("unitApplianceFew").replaceAll('{count}', count);
  String unitApplianceMany(String count) => _s("unitApplianceMany").replaceAll('{count}', count);
  String get unitCartonOne => _s("unitCartonOne");
  String get unitCartonTwo => _s("unitCartonTwo");
  String unitCartonFew(String count) => _s("unitCartonFew").replaceAll('{count}', count);
  String unitCartonMany(String count) => _s("unitCartonMany").replaceAll('{count}', count);
  String piecesFew(String count) => _s("piecesFew").replaceAll('{count}', count);
  String piecesMany(String count) => _s("piecesMany").replaceAll('{count}', count);
  String get receiverNameRow => _s("receiverNameRow");
  String get receiverPhoneRow => _s("receiverPhoneRow");
  String lastPositionFrom(String when) => _s("lastPositionFrom").replaceAll('{when}', when);
  String get opsEmptyBody => _s("opsEmptyBody");
  String get opsRefresh => _s("opsRefresh");
  String get opsDisputesEmptyBody => _s("opsDisputesEmptyBody");
  String get opsDisputeReview => _s("opsDisputeReview");
  String opsDisputeCardTitle(String ref, String kind) => _s("opsDisputeCardTitle").replaceAll('{ref}', ref).replaceAll('{kind}', kind);
  String opsDisputeKindRating(String stars) => _s("opsDisputeKindRating").replaceAll('{stars}', stars);
  String get opsDisputeKindShipment => _s("opsDisputeKindShipment");
  String opsDisputeAmount(String amount) => _s("opsDisputeAmount").replaceAll('{amount}', amount);
  String opsDisputeReviewTitle(String ref) => _s("opsDisputeReviewTitle").replaceAll('{ref}', ref);
  String get statusArrivedMyself => _s("statusArrivedMyself");
  String get keepMove => _s("keepMove");
  String get deliveryConfirmBodyWaived => _s("deliveryConfirmBodyWaived");
  String get receiptQuestion => _s("receiptQuestion");
  String get receiptConfirmBody => _s("receiptConfirmBody");
  String get receiptConfirmYes => _s("receiptConfirmYes");
  String get feedOfflineTitle => _s("feedOfflineTitle");
  String photosUploadFailed(String done, String total) => _s("photosUploadFailed").replaceAll('{done}', done).replaceAll('{total}', total);
  String get photoUploaded => _s("photoUploaded");
  String get otpNoSms => _s("otpNoSms");
  String get otpSendFailed => _s("otpSendFailed");
  String get savedAddresses => _s("savedAddresses");
  String get addressSaveTitle => _s("addressSaveTitle");
  String get addressSaveBody => _s("addressSaveBody");
  String get addressSaveYes => _s("addressSaveYes");
  String get addressSaveNo => _s("addressSaveNo");
  String addressUseSaved(String address) => _s("addressUseSaved").replaceAll('{address}', address);

// Hand-written localisation logic, spliced into lib/l10n/app_localizations.dart by
// tool/gen_l10n.py. The strings themselves live in app_ar.arb / app_en.arb; what is here
// is the plural selection and the few switches that are code rather than copy. Keeping it
// in its own file means a regeneration cannot silently delete it (which is how the
// previous generator lost 222 keys), and it is reviewed like any other source.

  String countedPieces(int count) => _plural(
        count,
        zero: 'مفيش قطع',
        one: piecesOne,
        two: piecesTwo,
        few: piecesFew('$count'),
        many: piecesMany('$count'),
        other: piecesMany('$count'),
        enZero: 'No pieces',
        enOne: '1 piece',
        enMany: '$count pieces',
      );

  String countedUnit(
    int count, {
    required String one,
    required String two,
    required String few,
    required String many,
  }) =>
      _plural(
        count,
        zero: 'مفيش',
        one: one,
        two: two,
        few: few,
        many: many,
        other: many,
        enZero: 'None',
        enOne: '1',
        enMany: '$count',
      );

  String photosAdded(int count) => _plural(
        count,
        zero: 'مفيش صور لسه',
        one: 'صورة واحدة',
        two: 'صورتين',
        few: '$count صور',
        many: '$count صورة',
        other: '$count صورة',
        enZero: 'No photos yet',
        enOne: '1 photo',
        enMany: '$count photos',
      );

  String _plural(
    int count, {
    required String zero,
    required String one,
    required String two,
    required String few,
    required String many,
    required String other,
    required String enZero,
    required String enOne,
    required String enMany,
  }) {
    if (!isArabic) {
      if (count == 0) return enZero;
      if (count == 1) return enOne;
      return enMany;
    }
    switch (arabicPluralOf(count)) {
      case ArabicPlural.zero:
        return zero;
      case ArabicPlural.one:
        return one;
      case ArabicPlural.two:
        return two;
      case ArabicPlural.few:
        return few;
      case ArabicPlural.many:
        return many;
      case ArabicPlural.other:
        return other;
    }
  }

  String driverCancelledReturnAt(String address) =>
      _s("driverCancelledReturn").replaceAll('{address}', address);

  String payoutTermsLine(String min, int fee) => fee == 0
      ? _s("payoutTermsFree").replaceAll('{min}', min)
      : payoutTerms(min, MoneyFormat.egp(fee, arabic: isArabic));

  String payoutReasonLine(String reason) => _s("payoutFailedReason").replaceAll('{reason}', reason);

  String payoutState(String status) {
    switch (status) {
      case 'processing':
        return _s("payoutStateProcessing");
      case 'paid':
        return _s("payoutStatePaid");
      case 'failed':
        return _s("payoutStateFailed");
      default:
        return _s("payoutStateRequested");
    }
  }

  static const Map<String, Map<String, String>> _catalog = <String, Map<String, String>>{
    'ar': <String, String>{
      "appName": "موفزي",
      "appTagline": "نقل بضائعك داخل مصر",
      "roleShipper": "عميل",
      "roleDriver": "سائق",
      "continueLabel": "التالي",
      "back": "رجوع",
      "cancel": "إلغاء",
      "confirm": "تأكيد",
      "retry": "حاول تاني",
      "save": "حفظ",
      "close": "إغلاق",
      "done": "تم",
      "next": "التالي",
      "add": "إضافة",
      "remove": "حذف",
      "edit": "تعديل",
      "loading": "جاري التحميل…",
      "errorTitle": "مقدرناش نحمل البيانات",
      "errorBody": "معرفناش نحمل البيانات. اتأكد من الإنترنت وجرّب تاني",
      "emptyTitle": "مفيش نتائج",
      "emptyBody": "جرّب تاني بعد شوية",
      "offlineTitle": "لا يوجد اتصال بالإنترنت",
      "offlineBody": "سنرسل البيانات المحفوظة عند عودة الاتصال",
      "syncing": "جارٍ إرسال البيانات المحفوظة",
      "synced": "تم الإرسال",
      "pendingSync": "{count} في انتظار الإرسال",
      "syncFailed": "مقدرناش نرسل {count} من الطلبات، راجع بيانات النقلة",
      "syncFailedAction": "مراجعة النقلة",
      "requiredField": "الحقل ده مطلوب",
      "invalidPhone": "اكتب رقم الموبايل زي 01012345678",
      "invalidCode": "اكتب الكود المكوّن من 4 أرقام",
      "logout": "تسجيل الخروج",
      "language": "اللغة",
      "accountTitle": "الحساب",
      "signInTitle": "تسجيل الدخول",
      "signInSubtitle": "هنبعتلك رمز على موبايلك",
      "demoSignIn": "دخول تجريبي",
      "demoSignInHint": "يفتح حساب تجريبي جاهز، من غير رمز",
      "demoUnavailable": "الدخول التجريبي مش متاح على السيرفر ده",
      "phoneLabel": "رقم الموبايل",
      "phoneHint": "01012345678",
      "sendCode": "ابعت كود الدخول",
      "otpTitle": "اكتب كود الدخول",
      "otpSubtitle": "أرسلنا الكود إلى {phone}",
      "otpLabel": "كود الدخول",
      "conditionTitle": "توثيق حالة البضاعة",
      "conditionBody": "صوّر البضاعة قبل التحميل لتوثيق حالتها",
      "conditionAddPhoto": "إضافة صورة",
      "conditionSave": "حفظ صورة الحالة",
      "conditionSaved": "تم رفع صور الحالة",
      "conditionQueued": "تم حفظ الصورة على الموبايل لإرسالها عند عودة الاتصال",
      "conditionRequired": "ضيف صورة لحالة البضاعة الأول",
      "conditionMaxReached": "الحد الأقصى 4 صور",
      "verifyCode": "تأكيد",
      "resendCode": "ابعت الكود تاني",
      "devCodeNotice": "كود النسخة التجريبية {code}",
      "nameLabel": "اسمك",
      "nameHint": "محمد عادل",
      "signInAsDriver": "اشتغل كسواق",
      "signInAsShipper": "احجز نقلة",
      "driverSignInHint": "تابع نقلتك وسجّل التسليم وراجع مستحقاتك",
      "shipperHomeTitle": "احجز نقلة جديدة",
      "shipperGreeting": "أهلًا يا {name}",
      "newMove": "حجز نقلة",
      "newMoveBody": "حدّد البضاعة والعناوين لمعرفة السعر",
      "activeMove": "نقلتك الحالية",
      "requestedMove": "طلبك الحالي",
      "noActiveMove": "مفيش نقلة جارية",
      "noActiveMoveBody": "تقدر تتابع النقلة هنا بعد الحجز",
      "recentMoves": "آخر النقلات",
      "seeAll": "عرض الكل",
      "priceFrom": "من {amount}",
      "howItWorksTitle": "إزاي موفزي بيشتغل؟",
      "howItWorks1": "حدّد نوع البضاعة وكميتها",
      "howItWorks2": "اختار عنوان التحميل والتسليم والموعد",
      "howItWorks3": "راجع السعر وأكّد الحجز",
      "stepOf": "خطوة {step} من {total}",
      "stepWhat": "هتنقل إيه؟",
      "stepWhere": "العناوين",
      "stepWhen": "تحب ننقل إمتى؟",
      "stepPrice": "العربية",
      "stepConfirm": "تأكيد الحجز",
      "whatTitle": "هتنقل إيه؟",
      "whatSubtitle": "ضيف كل نوع على حدة، الصور تساعدنا في تقدير الحجم",
      "itemCategoryLabel": "نوع الحمولة",
      "addItem": "ضيف حاجة",
      "itemQuantity": "العدد",
      "itemCount": "العدد {count}",
      "pricePending": "السعر لسه بيتحسب",
      "itemDimensions": "المقاس بالسنتيمتر (اختياري)",
      "itemLength": "الطول",
      "itemWidth": "العرض",
      "itemHeight": "الارتفاع",
      "itemWeight": "الوزن بالكيلو (اختياري)",
      "categoryFurniture": "أثاث",
      "furnitureWhat": "إيه اللي هتنقله؟",
      "furnitureSofa": "كنبة",
      "furnitureBed": "سرير",
      "furnitureWardrobe": "دواليب",
      "furnitureOther": "غير كده",
      "categoryAppliance": "أجهزة",
      "categoryCartons": "كراتين",
      "categoryStock": "بضاعة محل",
      "categoryOther": "أخرى",
      "photosTitle": "صور البضاعة",
      "photosSubtitle": "صورة واضحة لأكبر قطعة تكفي، وتقدر تضيف لحد 4 صور",
      "addPhoto": "صوّر",
      "photosCount": "{count} من 4",
      "needsLoadingHelp": "محتاج مساعد في التحميل؟",
      "needsLoadingHelpHint": "يحضر عامل مع السائق مقابل 100 جنيه إضافية",
      "stairsLabel": "عدد الأدوار",
      "stairsHint": "اكتب 0 للدور الأرضي، وتُضاف 40 جنيهًا لكل دور بعد الأول. العدد من غير أسانسير.",
      "whereTitle": "العناوين",
      "whereSubtitle": "اختار المنطقة ثم اكتب الشارع ورقم العمارة، يظهر العنوان للسائق بعد قبول النقلة",
      "pickupLabel": "منطقة التحميل",
      "pickupHint": "اختار منطقة التحميل",
      "dropoffLabel": "منطقة التسليم",
      "dropoffHint": "اختار منطقة التسليم",
      "pickupAddressLabel": "عنوان التحميل",
      "pickupAddressHint": "الشارع، العمارة، الدور",
      "dropoffAddressLabel": "عنوان التسليم",
      "dropoffAddressHint": "الشارع، العمارة، الدور",
      "selectZone": "اختار المنطقة",
      "zoneSearchHint": "دوّر على منطقة",
      "distanceLabel": "المسافة",
      "sameZoneWarning": "التحميل والتسليم في نفس المنطقة",
      "whenTitle": "تحب ننقل إمتى؟",
      "whenSubtitle": "يمكن للسائق التحرك فور قبول النقلة أو في الموعد المحدد",
      "whenNow": "دلوقتي",
      "whenNowHint": "هنبدأ ندور على سواق أول ما تأكد الحجز، وهنوضح وقت وصوله لما يقبل النقلة.",
      "whenScheduled": "اختار ميعاد",
      "whenScheduledHint": "الموعد اللي تختاره هو وقت التحميل، وبنبدأ ندور على سواق قبله.",
      "pickDate": "اختار التاريخ",
      "dayToday": "النهاردة",
      "dayTomorrow": "بكرة",
      "slotsTitle": "اختار الساعة",
      "slotGoneNotice": "الموعد اللي اخترته عدّى. باقي البيانات زي ما هي.",
      "takeNearestSlot": "خد أقرب ميعاد {when}",
      "slotPastHint": "الوقت ده عدّى",
      "pickTime": "اختار الساعة",
      "scheduledFor": "محدد {when}",
      "priceTitle": "العربية",
      "priceSubtitle": "السعر ثابت لمدة 15 دقيقة",
      "recommendedVehicle": "العربية الأنسب لنقلتك",
      "nearCeilingTitle": "الحمولة قريبة من آخر العربية",
      "nearCeilingBody": "اكتب مقاس أكبر قطعة قبل ما تأكد، عشان نتأكد إن العربية دي هي الصح.",
      "nearCeilingAction": "اكتب المقاس",
      "whyThisVehicle": "ليه اخترناها؟",
      "whyThisVehicleBody": "حجم البضاعة نحو {volume} م³ ووزنها {weight} كجم، وسعة {vehicle} تصل إلى {capacity} م³ بحمولة {payload} كجم",
      "changeVehicle": "غيّر السيارة",
      "vehicleCapacity": "حتى {payload} كجم و{volume} م³",
      "stageRequested": "تم الطلب",
      "stageComingToPickup": "السواق في طريقه للتحميل",
      "stageOnTheWay": "في الطريق",
      "stageDelivered": "تم التسليم",
      "stageRequestedShort": "الطلب",
      "stageComingToPickupShort": "جاي للتحميل",
      "stageOnTheWayShort": "في الطريق",
      "stageDeliveredShort": "تم التسليم",
      "stageCancelled": "النقلة ملغية",
      "stageDisputed": "فيه شكوى مفتوحة",
      "statusNow": "الحالة الحالية",
      "loadLabel": "الحمولة",
      "sizeDecidesClass": "الحجم يحدّد فئة السيارة",
      "loadOverMax": "الحمولة أكبر من الجامبو",
      "priceFixed": "السعر ثابت",
      "priceBreakdownTitle": "السعر اتحسب إزاي",
      "baseFare": "أجرة الأساس",
      "distanceCharge": "المسافة",
      "loadingHelp": "مساعد تحميل",
      "stairsCharge": "السلم",
      "waitingCharge": "الانتظار",
      "returnLeg": "نقلة الرجوع",
      "totalLabel": "الإجمالي",
      "commissionLabel": "عمولة موفزي",
      "driverPayoutLabel": "صافي أرباحك",
      "alternativesTitle": "سيارات أخرى",
      "quoteExpiresIn": "السعر ثابت لمدة {time}",
      "quoteExpired": "السعر خلص، اطلب سعر جديد",
      "refreshQuote": "احسب السعر تاني",
      "getPrice": "احسب التكلفة",
      "returnLegAvailable": "فيه نقلة رجوع متاحة",
      "returnLegNote": "توجد سيارة عائدة في نفس الاتجاه، تقدر تطلب نقلة رجوع بسعر أقل",
      "confirmTitle": "تأكيد الحجز",
      "confirmSubtitle": "راجع بيانات النقلة قبل تأكيد الحجز",
      "paymentMethod": "طريقة الدفع",
      "payCash": "كاش عند التسليم",
      "payCashHint": "ادفع للسائق عند التسليم",
      "payOnline": "الدفع الإلكتروني",
      "payOnlineHint": "الدفع بالبطاقة غير متاح دلوقتي",
      "payOnlineUnavailable": "اختار الدفع كاش عند التسليم",
      "receiverName": "اسم المستلم",
      "senderTitle": "صاحب الشحنة — بترجع له",
      "receiverTitle": "مين هيستلم النقلة؟",
      "receiverPhone": "موبايل المستلم",
      "notesLabel": "ملاحظات للسائق",
      "notesHint": "رمز البوابة، أي مدخل، قابل للكسر، اتصل قبل ما توصل",
      "summaryTitle": "الملخص",
      "detailsUnavailable": "تعذر تحميل التفاصيل",
      "staleSummary": "ده آخر سعر مؤكد · آخر تحديث {when}",
      "summaryEmpty": "لسه محددتش",
      "confirmBooking": "أكد الحجز",
      "quoteExpiredNotice": "صلاحية السعر انتهت. حدّث السعر قبل الحجز.",
      "quotePriceChanged": "السعر اتحدّث من {was} لـ {now} ج.م. راجع السعر الجديد قبل التأكيد",
      "bookingSuccess": "اتحجزت",
      "bookingSuccessBody": "نعرض نقلتك على السائقين القريبين، وتقدر تتابع موقع السائق بعد القبول",
      "viewTracking": "تابع النقلة",
      "trackingTitle": "نقلتك",
      "statusTimeline": "المراحل",
      "statusDraft": "مسودة",
      "statusQuoted": "تم تحديد السعر",
      "statusRequested": "بندوّر على سواق قريب",
      "statusAssigned": "السواق قبل النقلة",
      "statusEnRoutePickup": "السواق في طريقه للتحميل",
      "statusAtPickup": "السائق عند التحميل",
      "statusLoaded": "تم التحميل",
      "statusInTransit": "في الطريق للتسليم",
      "statusAtDropoff": "السواق وصل لمكان التسليم",
      "statusDelivered": "تم التسليم",
      "statusCompleted": "مكتملة",
      "statusCancelled": "ملغية",
      "statusExpired": "ملقيناش سواق قريب",
      "statusDisputed": "تحت المراجعة",
      "driverLabel": "السائق",
      "callDriver": "اتصل بالسائق",
      "jobOtpTitle": "كود الاستلام",
      "jobOtpBody": "يستخدم السائق كود الاستلام لتأكيد التسليم",
      "cancelCardTitle": "النقلة اتلغت {when}",
      "cancelFeeLabel": "رسوم الإلغاء",
      "cancelPaidLabel": "المدفوع",
      "cancelRefundLabel": "المسترجع",
      "cancelNothingPaid": "مفيش مبلغ مدفوع، الدفع كان كاش عند التسليم",
      "rebookedFrom": "جاي من نقلة {ref}",
      "rebookAction": "احجز تاني",
      "searchAgainAction": "دوّر تاني",
      "returnTitle": "رجّع الحاجة",
      "returnBody": "النقلة اتلغت بعد ما حمّلت. رجّع الحاجة لعنوان التحميل، والمستحقات بتاعتك محسوبة لوحدها.",
      "openReturnRoute": "افتح طريق الرجوع",
      "recordReturn": "سجّل إرجاع الحاجة",
      "returnRecorded": "الإرجاع اتسجل",
      "returnAddressLabel": "عنوان الرجوع",
      "compensationLabel": "مستحقاتك عن النقلة",
      "cancelJob": "إلغاء النقلة",
      "cancelJobTitle": "تأكيد إلغاء النقلة؟",
      "cancelJobBody": "تقدر تلغي مجانًا قبل تحميل البضاعة",
      "cancelReasonLabel": "سبب الإلغاء",
      "keepJob": "سيب النقلة زي ما هي",
      "cancelConfirm": "أكّد الإلغاء",
      "requestedAt": "طلبت النقلة {when}",
      "trackPositionOld": "الموقع ده قديم، حدّثه",
      "lastSyncAt": "آخر اتصال بالسيرفر {when}",
      "trackLastUpdate": "آخر تحديث للمشوار {when}",
      "awaitingDriver": "بندوّر على سواق قريب",
      "awaitingDriverBody": "نعرض طلبك على السائقين القريبين",
      "noTrackYet": "موقع السواق مش متاح حاليًا",
      "trackAwaitingDriver": "هنعرض موقع السواق هنا أول ما يقبل النقلة",
      "pickupLabelShort": "التحميل",
      "dropoffLabelShort": "التسليم",
      "otpShareHint": "شارك كود الاستلام مع السائق بعد استلام البضاعة فقط",
      "otpFallback": "لو المستلم مش قادر يديك الكود، كلّم الدعم وهما يقدرروا يأكدوا الاستلام بدلًا منه.",
      "deliveryConfirmTitle": "استلمت حاجتك كاملة وسليمة؟",
      "deliveryConfirmBody": "راجع الصور وأكّد الاستلام",
      "deliveryConfirmState": "السائق سجّل التسليم",
      "confirmReceipt": "أكّد الاستلام",
      "reportProblem": "بلّغ عن مشكلة",
      "proofPhotos": "صور التسليم",
      "deliveredAt": "تم التسليم {when}",
      "rateDriver": "قيّم السائق",
      "ratingTitle": "النقلة كانت عاملة إيه؟",
      "ratingSubtitle": "يساعدنا تقييمك في تحسين الخدمة",
      "ratingCommentHint": "اكتب تعليقك (اختياري)",
      "ratingCommentFieldHint": "اكتب ملاحظتك هنا",
      "ratingTagsTitle": "إيه أكتر حاجة عجبتك؟",
      "tagOnTime": "في الميعاد",
      "tagCareful": "حافظ على البضاعة",
      "tagPolite": "مؤدب",
      "tagGoodValue": "سعر عادل",
      "tagHelped": "ساعد في التحميل",
      "submitRating": "ابعت تقييمك",
      "ratingThanks": "شكرًا",
      "ratingThanksBody": "شكرًا لمشاركة تجربتك معنا",
      "backToHome": "ارجع للرئيسية",
      "starsLabel": "{count} من 5",
      "historyTitle": "نقلاتك",
      "historyEmpty": "مفيش نقلات حتى الآن",
      "historyEmptyBody": "احجز أول نقلة لمتابعة تفاصيلها هنا",
      "filterAll": "الكل",
      "filterActive": "جارية",
      "filterCompleted": "مكتملة",
      "filterCancelled": "ملغية",
      "jobNumber": "نقلة {id}",
      "repeatJob": "تكرار الحجز",
      "onboardingTitle": "اشتغل مع موفزي",
      "onboardingSubtitle": "أرسل 5 صور وبيانات السيارة للمراجعة",
      "kycTitle": "المستندات",
      "kycSubtitle": "صوّر المستند بالكامل في إضاءة واضحة دون انعكاس",
      "kycIdFront": "وجه بطاقة الرقم القومي",
      "kycIdBack": "ظهر بطاقة الرقم القومي",
      "kycLicence": "رخصة القيادة",
      "kycVehicleRegistration": "رخصة السيارة",
      "kycVehiclePhoto": "صورة السيارة",
      "kycVehicleClass": "فئة السيارة",
      "kycPlate": "رقم اللوحة",
      "plateHint": "س ط ع 1234",
      "kycSubmit": "ابعت للمراجعة",
      "kycSubmittedTitle": "مستنداتك اتبعتت",
      "kycSubmittedBody": "ستظهر الطلبات بعد الموافقة على المستندات",
      "kycPendingTitle": "تحت المراجعة",
      "kycPendingBody": "المستندات قيد المراجعة، وتقدر تتابع الحالة هنا",
      "kycRejectedTitle": "محتاجين صور أوضح",
      "kycRejectedBody": "راجع وضوح الصور وبيانات السيارة وبعدين ابعت تاني",
      "kycApprovedTitle": "تمت الموافقة",
      "kycApprovedBody": "فعّل استقبال الطلبات",
      "kycAllRequired": "ضيف الصور الخمس ورقم اللوحة",
      "kycPhotoHint": "اضغط للتصوير",
      "kycRetake": "صوّر تاني",
      "feedTitle": "نقلات قريبة",
      "feedAvailable": "استقبال الطلبات مفعّل",
      "feedUnavailable": "استقبال الطلبات متوقف",
      "feedAvailableBody": "ظاهر للعملاء في {zone}",
      "feedUnavailableBody": "فعّل الاستقبال لعرض النقلات المتاحة",
      "feedEmpty": "مفيش نقلات دلوقتي",
      "feedEmptyBody": "اترك الاستقبال مفعّلًا واسحب لتحديث الطلبات",
      "acceptJob": "اقبل النقلة",
      "bidJob": "قدّم سعر",
      "bidAmount": "سعرك بالجنيه",
      "bidSubmit": "ابعت العرض",
      "bidPlaced": "أرسلنا عرضك للعميل",
      "jobDistance": "{km}",
      "jobPayout": "صافي الأجر {amount}",
      "offeredJobs": "الطلبات المتاحة",
      "myActiveJobs": "نقلاتي الجارية",
      "biddable": "مفتوحة للعروض",
      "noActiveJobs": "مفيش نقلة جارية",
      "noActiveJobsBody": "اختار نقلة من الطلبات المتاحة لتبدأ الشغل",
      "activeJobTitle": "النقلة الحالية",
      "jobActionsTitle": "الخطوة الجاية",
      "advanceToEnRoute": "أنا في الطريق للتحميل",
      "advanceToAtPickup": "وصلت مكان التحميل",
      "advanceToLoaded": "تم تحميل البضاعة",
      "advanceToInTransit": "أنا على الطريق",
      "advanceToAtDropoff": "وصلت مكان التسليم",
      "confirmAdvanceTitle": "تأكيد تحديث الحالة؟",
      "confirmAdvanceBody": "سيظهر التحديث للعميل فورًا ولا يمكن التراجع عنه",
      "callShipper": "اتصل بالعميل",
      "shipperLabel": "العميل",
      "mapButton": "الخريطة",
      "kycStatusLabel": "حالة الأوراق",
      "driverVehicleTitle": "المركبة والأوراق",
      "kycNotStarted": "لم تبدأ",
      "navigationHint": "افتح العنوان في الخرائط",
      "waitingTimer": "انتظار {time}",
      "waitingStart": "ابدأ عداد الانتظار",
      "jobCompletedTitle": "تم تسليم النقلة",
      "jobCompletedBody": "راجع تفاصيل الأجر والعمولة في المحفظة",
      "statusLocked": "كمّل الخطوة الحالية الأول",
      "podStart": "سجّل إثبات التسليم",
      "podTitle": "إثبات التسليم",
      "podStepOtp": "كود الاستلام",
      "podStepPhotos": "الصور",
      "podStepSignature": "التوقيع",
      "podOtpTitle": "كود الاستلام",
      "podOtpBody": "اطلب من المستلم كود الاستلام المكوّن من 4 أرقام",
      "podOtpHint": "4 أرقام",
      "podOtpVerify": "اتأكد من كود الاستلام",
      "podOtpWrong": "الكود مش صحيح، راجعه وجرّب تاني",
      "podOtpOk": "تم التحقق من كود الاستلام",
      "podPhotosTitle": "صور البضاعة بعد التسليم",
      "podPhotosBody": "ضيف صورة أو أكتر لحد 4 صور توضح البضاعة ومكان التسليم",
      "podPhotoUnavailable": "مقدرناش نفتح الكاميرا ولا الصور. اسمح للكاميرا من إعدادات الموبايل، أو اختار صورة من المعرض.",
      "podPhotoFromGallery": "من المعرض",
      "podSignatureTitle": "توقيع على الشاشة",
      "podSignatureBody": "اطلب من المستلم التوقيع على الشاشة",
      "podSignatureClear": "امسح",
      "podSignatureRequired": "التوقيع مطلوب",
      "podSubmit": "أكّد التسليم",
      "podSubmittedTitle": "تم تسجيل التسليم",
      "podSubmittedBody": "تقدر تراجع المستحقات في المحفظة",
      "podOfflineQueued": "تم حفظ الإثبات على الموبايل لإرساله عند عودة الاتصال",
      "podGeofenceWarning": "إنت بعيد {meters} متر عن عنوان التسليم، اقرب من الموقع لتأكيد التسليم",
      "podGeofenceOk": "أنت في موقع التسليم",
      "podRetrySync": "ابعت دلوقتي",
      "walletTitle": "المحفظة",
      "walletBalance": "الرصيد المتاح",
      "walletBalanceHint": "الأجر اللي دخل المحفظة. الأجر النقدي اللي خدته في إيدك مش محسوب هنا.",
      "walletPending": "قيد التسوية",
      "walletCommissionOwed": "عمولة مستحقة عليك",
      "walletEntries": "كشف الحساب",
      "walletEmpty": "مفيش حركات حتى الآن",
      "walletEmptyBody": "ستظهر تفاصيل الأجر والعمولة بعد إتمام أول نقلة",
      "earningsToday": "اليوم",
      "earningsWeek": "آخر 7 أيام",
      "earningsMonth": "هذا الشهر",
      "jobEarnings": "أرباح النقلات",
      "withdrawalInfo": "راجع الرصيد المتاح قبل طلب التحويل",
      "commissionCapWarning": "سدّد العمولة المستحقة لتجنب توقف استقبال الطلبات",
      "entryCommission": "عمولة",
      "entryPayout": "أجر النقلة",
      "entryBonus": "مكافأة",
      "entryAdjustment": "تسوية",
      "entryCashCommissionOwed": "عمولة كاش مستحقة",
      "entryPayoutSettled": "إضافة أرباح النقلة",
      "entryDeduction": "خصم عمولة من الرصيد",
      "entryDeductionReason": "بيسدد عمولة الكاش المستحقة على نقلات سابقة، وهي مسجلة على النقلات دي.",
      "entryRemittance": "سداد عمولة",
      "entryReversal": "استرداد",
      "entryCancellationFee": "تعويض إلغاء",
      "errNetwork": "النت مش واصل، اتأكد من الاتصال وجرّب تاني",
      "errTimeout": "الطلب خد وقت طويل، جرّب تاني",
      "errUnauthorized": "الجلسة خلصت، سجّل الدخول تاني",
      "errForbidden": "مش مسموح تنفّذ الطلب ده",
      "errNotFound": "مالقيناش البيانات المطلوبة",
      "errConflict": "تغيّرت حالة النقلة، حدّث الصفحة",
      "errValidation": "راجع البيانات وجرّب تاني",
      "errServer": "الخدمة غير متاحة دلوقتي، جرّب تاني بعد شوية",
      "errUnknown": "مقدرناش نكمّل الطلب، جرّب تاني",
      "errQuoteExpired": "السعر خلص، اطلب سعر جديد",
      "errOfflineQueued": "حفظنا الطلب لإرساله عند عودة الاتصال",
      "errLocationDenied": "فعّل الموقع واسمح للتطبيق يستخدمه وجرّب تاني",
      "sendLocationNow": "ابعت موقعي دلوقتي",
      "errCameraDenied": "اسمح باستخدام الكاميرا من الإعدادات وجرّب تاني",
      "reportProblemBody": "احتفظ برقم النقلة وصور التسليم للتواصل مع خدمة العملاء، لم يتم إرسال بلاغ من هذه الشاشة",
      "reportProblemSent": "تم تسجيل البلاغ",
      "podSignatureHint": "توقيع المستلم هنا",
      "driverKycWaiting": "تقدر تتابع حالة المراجعة هنا",
      "feedZoneLabel": "منطقة الشغل",
      "bidAmountHint": "مثال 850",
      "earningsEmpty": "مفيش نقلات في الفترة دي",
      "earningsEmptyBody": "اختار فترة تانية لعرض أرباحك",
      "walletPayout": "تحويل على محفظتك",
      "activeJobNone": "اختار نقلة من القائمة",
      "availabilityOn": "الاستقبال شغال",
      "availabilityOff": "الاستقبال مقفول",
      "plateRequired": "اكتب رقم اللوحة",
      "vehicleRequired": "اختار فئة السيارة",
      "payUnknown": "صافي الأجر غير متاح",
      "moreMoves": "عرض نقلات أكتر",
      "noFilterMoves": "مفيش نقلات بالاختيار ده",
      "firstItem": "ابدأ بأكبر قطعة وبعدين ضيف باقي البضاعة",
      "futureTime": "اختار موعد بعد الوقت الحالي",
      "reviewMove": "راجع الحجز",
      "selectedVehicle": "السيارة المختارة",
      "lastPosition": "آخر تحديث للموقع",
      "trackFailed": "مقدرناش نحدّث موقع السائق",
      "ratingFailed": "مقدرناش نرسل التقييم، جرّب تاني",
      "photoMissing": "الصورة غير متاحة",
      "checkStatus": "راجع حالة الطلب",
      "documentsReady": "الصور الجاهزة",
      "bidInvalid": "اكتب مبلغ بالجنيه أكبر من صفر",
      "bidFailed": "مقدرناش نرسل العرض، راجع المبلغ وجرّب تاني",
      "moreOffers": "عرض طلبات أكتر",
      "goOnline": "استقبل طلبات",
      "availabilityFailed": "مقدرناش نحدّث الحالة، جرّب تاني",
      "callReceiver": "اتصل بالمستلم",
      "compareVehicles": "قارن السيارات",
      "comparisonOnly": "الأسعار دي للمقارنة فقط، الحجز بالسيارة المقترحة والسعر الأصلي",
      "backToQuote": "ارجع للسعر الأصلي",
      "comparisonPrice": "سعر للمقارنة",
      "conditionRecovery": "صوّر الحالة الحالية للبضاعة واحفظ الصورة قبل إثبات التسليم",
      "conditionRetry": "ارجع للنقلة الحالية واحفظ صورة حالة البضاعة وجرّب تاني",
      "verificationStatus": "حالة التحقق",
      "navHome": "الرئيسية",
      "navJobs": "النقلات",
      "navActive": "نقلتي",
      "navOffers": "الطلبات",
      "moveNow": "ابدأ نقلة جديدة",
      "startHint": "حدّد البضاعة والعناوين واعرف السعر قبل الحجز",
      "paymentHistory": "مدفوعات النقلات",
      "paymentHistoryHint": "قيمة كل نقلة مكتملة وطريقة الدفع",
      "routeHint": "مكان التحميل والتسليم",
      "mapMissing": "موقع النقلة غير متاح دلوقتي",
      "cashEarnings": "صافي الأجر نقدًا",
      "pendingEarnings": "أجر قيد التسوية",
      "noPayments": "بعد أول نقلة هتلاقي تفاصيل الدفع هنا",
      "otherCharge": "رسوم أخرى",
      "loginCodeError": "راجع كود الدخول أو اطلب كود جديد",
      "unreachable": "مقدرناش نوصل لموفزي",
      "notVerified": "لسه ما اتأكدش",
      "photoAddHint": "صوّر البضاعة بوضوح قبل حفظ الحالة",
      "tripCount": "عدد النقلات",
      "reloadMap": "حمّل الخريطة تاني",
      "lowRatingHint": "اكتب تفاصيل المشكلة لمساعدة فريقنا في مراجعة النقلة",
      "shipperSpentLabel": "إجمالي المدفوعات",
      "shipperSpentHint": "مجموع اللي دفعته على النقلات اللي خلصت. اللي لسه شغالة مش محسوب هنا.",
      "shipperExpected": "قيمة النقلات الجارية",
      "shipperCompletedMoves": "نقلات مكتملة",
      "payCashShort": "كاش",
      "payOnlineShort": "أونلاين",
      "deliveryDisputedState": "انت بلّغت عن مشكلة",
      "deliveryDisputedBody": "النقلة مش هتقفل غير لما الشكوى تتحل",
      "cancelFeeBody": "البضاعة اتحمّلت، فالسايق بياخد {amount} تعويض عن النقلة. ومش هينفع ترجع في الإلغاء.",
      "driverCancelledTitle": "النقلة اتلغت",
      "driverCancelledBody": "العميل لغى النقلة بعد التحميل. تعويضك {amount}.",
      "cancelReasonRequired": "اكتب سبب الإلغاء الأول، السايق هيقراه",
      "driverCancelledReturn": "البضاعة بترجع لعنوان التحميل: {address}، والتعويض بيغطي المشوار ده.",
      "driverCancelledReturnNoAddress": "البضاعة بترجع لعنوان التحميل اللي استلمتها منه، والتعويض بيغطي المشوار ده.",
      "shipperCancelledPaidTitle": "اتلغت ودفعت {amount}",
      "shipperCancelledPaidBody": "التعويض ده راح للسايق عن النقلة اللي اتحمّلت. البضاعة بترجع لعنوان التحميل، والتعويض بيغطي مشوار الرجوع.",
      "shipperCancelledReasonLabel": "السبب اللي كتبته",
      "moveRefLabel": "نقلة",
      "trackCancelledNoMap": "النقلة اتلغت، ومفيش موقع بيتحدّث بعد كده",
      "trackExpiredNoMap": "مفيش سائق على النقلة، فمفيش موقع",
      "trackCancelledAt": "{time}",
      "trackExpiredAt": "{time}",
      "editProfile": "تعديل البيانات",
      "profileNameLabel": "الاسم",
      "profileEmailLabel": "البريد الإلكتروني (اختياري)",
      "profileEmailHint": "بنرد عليه لو محتاجين نتواصل معاك",
      "profileSave": "حفظ",
      "profileSaved": "البيانات اتحدّثت",
      "profileNameRequired": "الاسم لازم حرفين على الأقل",
      "phoneChangeTitle": "تغيير رقم الموبايل",
      "phoneChangeBody": "هنبعت كود على الرقم الجديد. رقمك الحالي هيفضل شغال لحد ما تأكّد.",
      "phoneChangeNew": "الرقم الجديد",
      "phoneChangeSend": "ابعت كود الدخول",
      "phoneChangeCode": "الكود اللي وصلك",
      "phoneChangeConfirm": "تأكيد الرقم",
      "phoneChanged": "رقمك اتغيّر",
      "phoneChangeLabel": "رقم الموبايل",
      "phoneChangeTaken": "الرقم ده عليه حساب بالفعل، جرّب رقم تاني",
      "accountDelete": "حذف الحساب",
      "accountDeleteBody": "هيتقفل حسابك ومش هتقدر تدخل بيه تاني. النقلات اللي خلصت بتفضل في سجل الطرف التاني.",
      "accountDeleteBlockedMove": "عندك نقلة لسه مخلصتش. خلّصها أو الغيها الأول، وبعدين ارجع احذف الحساب.",
      "accountDeleteBlockedMoney": "لسه عليك فلوس في المحفظة. سدّدها الأول وبعدين ارجع احذف الحساب.",
      "accountDeleteConfirm": "احذف الحساب",
      "payTitle": "الدفع",
      "payCod": "كاش عند التسليم",
      "payUpdates": "تحديثات النقلة بتوصلك هنا في التطبيق.",
      "walletStatement": "كشف المحفظة والمستحقات",
      "opsQueueTitle": "طلبات السائقين",
      "opsApprove": "اعتمد",
      "opsReject": "ارفض",
      "opsRejectTitle": "سبب الرفض",
      "opsRejectReason": "اكتب السبب اللي السواق هيشوفه",
      "opsRejectPaper": "السبب على أنهي ورقة؟",
      "opsRejectAllPapers": "كل الأوراق",
      "opsReasonRequired": "اكتب سبب واضح، 3 حروف على الأقل",
      "opsDocuments": "الأوراق",
      "opsStatusPending": "قيد المراجعة",
      "opsColName": "الاسم",
      "opsColVehicle": "العربية",
      "opsColSubmitted": "تاريخ التقديم",
      "opsColState": "الحالة",
      "opsApproveUnseen": "«{label}» لسه ما اتفتحتش. الاعتماد من غير ما تشوفها قرار على العمياني. متأكد؟",
      "opsApproveUnseenGo": "اعتمد برضه",
      "opsPaperUnavailable": "تعذر فتح الصورة",
      "opsPaperUnavailableBody": "الصورة نفسها ممكن تكون سليمة والمشكلة في التحميل. جرّب تاني قبل ما ترفض الورقة.",
      "opsPlate": "اللوحة",
      "opsClass": "الفئة",
      "opsSubmitted": "اتقدم",
      "opsEmpty": "مفيش طلبات مستنية دلوقتي",
      "opsApprovedToast": "تم الاعتماد، السواق يقدر يستلم نقلات",
      "opsRejectedToast": "تم الرفض، السبب وصل للسواق",
      "opsWaiting": "مستني مراجعة",
      "docIdFront": "البطاقة (وش)",
      "docIdBack": "البطاقة (ضهر)",
      "docLicence": "رخصة القيادة",
      "docRegistration": "رخصة السيارة",
      "docVehiclePhoto": "صورة السيارة",
      "receiptOpen": "افتح الإيصال",
      "handoverCode": "كود التسليم لصاحب الصلاحية",
      "liveMovesCount": "عندك {count} نقلات جارية",
      "conditionNeedTwo": "صورتين على الأقل عشان الحالة تتحفظ",
      "conditionPhotoRule": "عندك {count} — صورتين كفاية، و4 الحد الأقصى",
      "requestArrivedBeforePause": "وصل قبل الإيقاف",
      "nameRequired": "اكتب اسمك، هو اللي العميل هيشوفه",
      "kycMissingNext": "ناقص: {items}",
      "kycReviewTitle": "المراجعة",
      "kycStageIdentity": "الهوية",
      "kycStageVehicle": "العربية",
      "kycNext": "التالي",
      "kycBack": "السابق",
      "kycPaperApproved": "مقبول",
      "kycPaperPending": "تحت المراجعة",
      "kycPaperRejected": "مرفوض",
      "kycPaperKept": "صورة محفوظة عندنا",
      "kycPaperRetake": "لازم ترفعها تاني",
      "kycReviewNote": "مستنداتك بيشوفها فريق موفزي بس، للتحقق منك قبل ما تستلم نقلات.",
      "itemLine": "{category} • {count}",
      "piecesOne": "قطعة واحدة",
      "piecesTwo": "قطعتين",
      "piecesCount": "{count} قطع",
      "iamReceiver": "أنا المستلم",
      "iamReceiverHint": "هيستلم البضاعة على نفس الرقم اللي بتحجز منه.",
      "receiverElseHint": "اكتب اسم ورقم اللي هيستلم البضاعة.",
      "cancelPolicyTitle": "سياسة الإلغاء",
      "cancelPolicyBody": "تقدر تلغي مجانًا قبل تحميل البضاعة.",
      "confirmBookingAmount": "تأكيد الحجز — {amount}",
      "aboutPct": "{pct} تقريبًا",
      "refresh": "حدّث",
      "mapRouteDescription": "خريطة المسار من {from} إلى {to}",
      "itemRemoved": "شيلنا القطعة",
      "photoRemoved": "شيلنا الصورة",
      "undo": "تراجع",
      "statusAssignedToMe": "النقلة معاك",
      "disputeTitle": "إيه اللي حصل؟",
      "disputeReasonHint": "اكتب المشكلة بالتفصيل: إيه الناقص أو التالف",
      "disputeReasonRequired": "لازم تكتب المشكلة الأول",
      "disputePhotosOptional": "صور (اختياري)",
      "disputeAddPhoto": "ضيف صورة",
      "disputeSubmit": "ابعت البلاغ",
      "disputeSent": "تم تسجيل البلاغ، وMOVZI هيراجعه",
      "disputeBanner": "النقلة عليها شكوى",
      "disputeUnderReview": "فريق MOVZI بيراجع الشكوى، مش محتاج تعمل حاجة",
      "disputeResolvedLabel": "الشكوى اتحلت",
      "opsTabKyc": "التحقق",
      "opsTabReturns": "المرتجعات",
      "opsReturnsEmpty": "مفيش نقلات اتلغت بعد التحميل",
      "opsDriverShare": "مستحقات السواق عن النقلة",
      "opsReturnBack": "الحاجة رجعت",
      "opsReturnOut": "الحاجة لسه مع السواق",
      "opsTabDisputes": "الشكاوى",
      "opsDisputesEmpty": "مفيش شكاوى مفتوحة",
      "opsDisputeOpen": "مفتوحة",
      "opsDisputeResolved": "اتحلت",
      "opsDisputeResolve": "حل الشكوى",
      "opsDisputeOutcome": "نتيجة المراجعة",
      "opsDisputeOutcomeHint": "اكتب اللي اتعمل في الشكوى",
      "opsDisputeResolveToast": "اتحلت الشكوى",
      "opsDisputeReasonLabel": "الشكوى",
      "opsDisputePhotos": "صور الشكوى",
      "opsDisputeRaisedBy": "اللي رفعها",
      "opsOutcomeShipper": "الشكوى صح: العميل بياخد فلوسه",
      "opsOutcomeDriver": "الشكوى غلط: السائق بياخد مستحقاته",
      "opsOutcomeSplit": "المسؤولية مقسومة: الفلوس بينهم",
      "opsOutcomeNone": "مفيش تعويض: مفيش فلوس بتتحرك",
      "opsDisputePickOutcome": "اختار النتيجة",
      "pickStars": "اختار كام نجمة الأول",
      "searchMovesHint": "دوّر برقم النقلة أو العنوان",
      "dateFilterAll": "كل التواريخ",
      "dateFilterToday": "النهارده",
      "dateFilterWeek": "آخر 7 أيام",
      "dateFilterMonth": "الشهر ده",
      "dateFilterTooltip": "فلتر التاريخ",
      "searchClear": "امسح البحث",
      "refCopied": "اتنسخ المرجع",
      "plateInvalid": "رقم اللوحة لازم حروف وبعده رقمين على الأقل، زي: س ط ع 1234",
      "takePhotoWithCamera": "صوّر بالكاميرا",
      "editPapers": "عدّل مستنداتك",
      "podWaivePhotos": "مفيش كاميرا؟ كمّل من غير صور",
      "podWaiveTitle": "تسليم من غير صور؟",
      "podWaiveBody": "هنكمّل التسليم من غير صور البضاعة، وهنسجّل على النقلة إن التسليم تم من غير صور. المكتب والعميل هيشوفوا كده.",
      "podWaiveConfirm": "أيوة، كمّل",
      "podWaivedNotice": "هيتسجّل على النقلة إن التسليم تم من غير صور.",
      "proofPhotosWaived": "التسليم تم من غير صور",
      "proofWaivedNoCamera": "الكاميرا مش متاحة على الموبايل",
      "proofWaivedPermission": "إذن الكاميرا مرفوض على الموبايل",
      "proofWaivedCaptureFailed": "محاولة التصوير فشلت",
      "proofWaivedNote": "السواق أكّد إنه مقدرش ياخد صورة، والتسليم اتسجل من غيرها.",
      "reviewProof": "راجع إثبات التسليم",
      "preflightTitle": "قبل ما تبدأ",
      "preflightCondition": "صور حالة البضاعة",
      "preflightLocation": "الموقع",
      "preflightCode": "كود الاستلام",
      "preflightOk": "تمام",
      "preflightMissing": "ناقصة",
      "preflightChecking": "بنتأكد…",
      "preflightCodeHint": "هتجيبه من المستلم",
      "openLocationSettings": "افتح إعدادات الموقع",
      "podReceiverFallback": "المستلم",
      "podAgreement": "{name}، توقيعك معناه إن النقلة وصلت ومطابقة للوصف اللي اتحجز.",
      "podCashToDriver": "وبتسلّم السواق {amount} كاش قبل ما تمشي.",
      "podProblem": "فيه مشكلة",
      "podProblemTitle": "المستلم مش راضي يستلم أو يمضي",
      "podProblemBody": "التسليم مش بيتقفل من غير توقيع. كلّم صاحب الشحنة، وهو اللي بيقرر يعمل إيه.",
      "podProblemNoNumber": "مفيش رقم لصاحب الشحنة على النقلة دي.",
      "podSignFirst": "وقّع في المربع الأول، وبعدها أكّد التسليم.",
      "myPayments": "مدفوعاتي",
      "walletBalanceAround": "الرصيد قبلها {before} · بعدها {after}",
      "payoutStateRequested": "مطلوب",
      "payoutStateProcessing": "قيد التنفيذ",
      "payoutStatePaid": "اتم",
      "payoutRequestedOn": "اتطلب {at}",
      "payoutPaidOn": "اتدفع {at}",
      "payoutTitle": "سحب الرصيد",
      "payoutUnavailable": "مقدرناش نجيب بيانات السحب دلوقتي. جرّب تاني.",
      "payoutTerms": "بيتحوّل على إنستاباي أو محفظة موبايل، من {min}، والرسوم {fee}، ويوصل تاني يوم عمل.",
      "payoutTermsFree": "بيتحوّل على إنستاباي أو محفظة موبايل، من {min}، من غير رسوم، ويوصل تاني يوم عمل.",
      "payoutRequest": "اطلب سحب",
      "payoutSheetBody": "هيتبعت {amount} كامل. اختار فين يتحوّل.",
      "payoutBank": "تحويل بنكي",
      "payoutBankAccount": "رقم الحساب أو الـIBAN",
      "payoutStateFailed": "اترفض",
      "payoutFailedReason": "السبب: {reason}",
      "payoutAvailableNow": "المتاح للسحب {amount}",
      "payoutInstapay": "إنستاباي",
      "payoutWallet": "محفظة موبايل",
      "payoutInstapayHandle": "عنوان إنستاباي",
      "payoutWalletNumber": "رقم المحفظة",
      "payoutConfirm": "أكّد الطلب",
      "payoutBelowMinimum": "الحد الأدنى للسحب {min}.",
      "arrivalDistanceUnknown": "مسافة الوصول للتحميل مش متاحة",
      "newRequest": "طلب جديد",
      "lastUpdate": "آخر تحديث {when}",
      "collectCashTitle": "هتحصّل من المستلم",
      "collectCashCollected": "اتحصّل من المستلم",
      "collectPrepaidTitle": "مدفوع",
      "collectPrepaidBody": "مدفوع — مفيش تحصيل كاش",
      "vehicleShort": "العربية",
      "unitFurnitureOne": "قطعة أثاث واحدة",
      "unitFurnitureTwo": "قطعتين أثاث",
      "unitFurnitureFew": "{count} قطع أثاث",
      "unitFurnitureMany": "{count} قطع أثاث",
      "unitApplianceOne": "جهاز واحد",
      "unitApplianceTwo": "جهازين",
      "unitApplianceFew": "{count} أجهزة",
      "unitApplianceMany": "{count} أجهزة",
      "unitCartonOne": "كرتونة واحدة",
      "unitCartonTwo": "كرتونتين",
      "unitCartonFew": "{count} كراتين",
      "unitCartonMany": "{count} كراتين",
      "piecesFew": "{count} قطع",
      "piecesMany": "{count} قطعة",
      "receiverNameRow": "الاسم",
      "receiverPhoneRow": "الموبايل",
      "lastPositionFrom": "آخر موقع وصلنا من السواق {when}",
      "opsEmptyBody": "طلبات التحقق بتوصل هنا أول ما السواق يبعت أوراقه. لو مستني طلب ومش ظاهر، جرّب تحدّث القائمة.",
      "opsRefresh": "حدّث القائمة",
      "opsDisputesEmptyBody": "الشكاوى بتظهر هنا أول ما عميل أو سواق يبلّغ عن مشكلة في نقلة. مفيش حاجة مفتوحة دلوقتي.",
      "opsDisputeReview": "راجع الشكوى",
      "opsDisputeCardTitle": "شكوى على نقلة {ref} · {kind}",
      "opsDisputeKindRating": "تقييم {stars} من 5",
      "opsDisputeKindShipment": "شكوى على الشحنة",
      "opsDisputeAmount": "المبلغ {amount}",
      "opsDisputeReviewTitle": "الشكوى على نقلة {ref}",
      "statusArrivedMyself": "وصلت لمكان التسليم",
      "keepMove": "كمّل النقلة",
      "deliveryConfirmBodyWaived": "مفيش صور على النقلة دي، أكّد الاستلام وخلاص",
      "receiptQuestion": "استلمت حاجتك كاملة وسليمة؟",
      "receiptConfirmBody": "التأكيد بيقفل النقلة. لو فيه حاجة ناقصة أو تالفة، قولنا الأول من «فيه مشكلة».",
      "receiptConfirmYes": "أيوه، استلمتها كاملة",
      "feedOfflineTitle": "مش بنعرض عليك طلبات دلوقتي",
      "photosUploadFailed": "اترفع {done} من {total} صور. جرّب رفع الباقي قبل ما تأكّد.",
      "photoUploaded": "الصور مرفوعة",
      "otpNoSms": "مفيش رسايل SMS متظبطة على السيرفر دلوقتي. الكود بيظهر هنا وبس",
      "otpSendFailed": "مقدرناش نبعت الكود. جرّب تاني أو غيّر الرقم",
      "savedAddresses": "عناوين محفوظة",
      "addressSaveTitle": "تحفظ العناوين دي؟",
      "addressSaveBody": "هيظهروا كاختصارات في الحجز الجاي. إحنا مش بنحفظ عنوان من غير ما نسألك.",
      "addressSaveYes": "احفظهم",
      "addressSaveNo": "مش دلوقتي",
      "addressUseSaved": "استخدم العنوان المحفوظ {address}",
    },
    'en': <String, String>{
      "appName": "MOVZI",
      "appTagline": "You Book. We Move.",
      "roleShipper": "I'm sending something",
      "roleDriver": "I'm a driver",
      "continueLabel": "Continue",
      "back": "Back",
      "cancel": "Cancel",
      "confirm": "Confirm",
      "retry": "Try again",
      "save": "Save",
      "close": "Close",
      "done": "Done",
      "next": "Next",
      "add": "Add",
      "remove": "Remove",
      "edit": "Edit",
      "loading": "Loading…",
      "errorTitle": "Something went wrong",
      "errorBody": "We could not load this. Check your connection and try again.",
      "emptyTitle": "Nothing here yet",
      "emptyBody": "New items will appear here.",
      "offlineTitle": "You are offline",
      "offlineBody": "We saved your work. It will send itself when the signal comes back.",
      "syncing": "Sending saved work…",
      "synced": "All saved work is sent",
      "pendingSync": "{count} waiting to send",
      "syncFailed": "Could not send {count} requests. Review your trip.",
      "syncFailedAction": "Review trip",
      "requiredField": "This field is required",
      "invalidPhone": "Enter a phone number like 01012345678",
      "invalidCode": "Enter the 4 digits",
      "logout": "Sign out",
      "language": "Language",
      "accountTitle": "Account",
      "signInTitle": "Sign in to MOVZI",
      "signInSubtitle": "We’ll text a 4-digit code to your phone",
      "demoSignIn": "Demo sign-in",
      "demoSignInHint": "Opens a ready demo account, no code",
      "demoUnavailable": "Demo sign-in is not available on this server",
      "phoneLabel": "Mobile number",
      "phoneHint": "01012345678",
      "sendCode": "Send the code",
      "otpTitle": "Enter the code",
      "otpSubtitle": "Sent to {phone}",
      "otpLabel": "4-digit code",
      "conditionTitle": "Goods at pickup",
      "conditionBody": "Photograph the goods before loading. These are the photos a damage claim is judged against.",
      "conditionAddPhoto": "Add a photo",
      "conditionSave": "Save the pickup photos",
      "conditionSaved": "Photos uploaded",
      "conditionQueued": "Saved on the phone; it uploads when the signal is back",
      "conditionRequired": "Add at least one photo",
      "conditionMaxReached": "Four photos is the limit",
      "verifyCode": "Verify",
      "resendCode": "Send again",
      "devCodeNotice": "Test build: the code is {code}",
      "nameLabel": "Your name",
      "nameHint": "Mohamed Adel",
      "signInAsDriver": "Work as a driver",
      "signInAsShipper": "Book a move",
      "driverSignInHint": "Follow your move, record the delivery and review your dues.",
      "shipperHomeTitle": "Book a new move",
      "shipperGreeting": "Hello, {name}",
      "newMove": "New move",
      "newMoveBody": "Photos, two addresses, a price in a minute.",
      "activeMove": "Happening now",
      "requestedMove": "Your request",
      "noActiveMove": "No move in progress",
      "noActiveMoveBody": "When you book, you can follow the van here.",
      "recentMoves": "Recent moves",
      "seeAll": "See all",
      "priceFrom": "From {amount}",
      "howItWorksTitle": "How MOVZI works",
      "howItWorks1": "Say what you are moving and how much.",
      "howItWorks2": "Pick the pickup, the drop-off and the time.",
      "howItWorks3": "Check the price and confirm the booking.",
      "stepOf": "Step {step} of {total}",
      "stepWhat": "What are you moving?",
      "stepWhere": "From where, to where?",
      "stepWhen": "When?",
      "stepPrice": "Your vehicle and price",
      "stepConfirm": "Confirm the booking",
      "whatTitle": "What are you moving?",
      "whatSubtitle": "Add each kind of item. Photos help us size it right.",
      "itemCategoryLabel": "Kind of item",
      "addItem": "Add another kind",
      "itemQuantity": "How many",
      "itemCount": "Qty {count}",
      "pricePending": "Price not ready yet",
      "itemDimensions": "Size in cm (optional)",
      "itemLength": "Length",
      "itemWidth": "Width",
      "itemHeight": "Height",
      "itemWeight": "Weight in kg (optional)",
      "categoryFurniture": "Furniture",
      "furnitureWhat": "What is it?",
      "furnitureSofa": "Sofa",
      "furnitureBed": "Bed",
      "furnitureWardrobe": "Wardrobes",
      "furnitureOther": "Something else",
      "categoryAppliance": "Appliance",
      "categoryCartons": "Cartons",
      "categoryStock": "Shop stock",
      "categoryOther": "Something else",
      "photosTitle": "Photos of the load",
      "photosSubtitle": "Up to 4. One clear photo of the biggest item is enough.",
      "addPhoto": "Take a photo",
      "photosCount": "{count} of 4 added",
      "needsLoadingHelp": "I need help loading",
      "needsLoadingHelpHint": "Adds 100 EGP. The driver brings a second pair of hands.",
      "stairsLabel": "Floors with stairs",
      "stairsHint": "Ground floor is 0. Each floor after the first adds 40 EGP.",
      "whereTitle": "From where, to where?",
      "whereSubtitle": "Pick the area, then the street and building. The driver sees the exact address only after taking the job.",
      "pickupLabel": "Pickup area",
      "pickupHint": "Choose the area you are moving from",
      "dropoffLabel": "Drop-off area",
      "dropoffHint": "Choose the area you are moving to",
      "pickupAddressLabel": "Pickup address",
      "pickupAddressHint": "Street, building, floor",
      "dropoffAddressLabel": "Drop-off address",
      "dropoffAddressHint": "Street, building, floor",
      "selectZone": "Choose an area",
      "zoneSearchHint": "Search areas",
      "distanceLabel": "Distance",
      "sameZoneWarning": "Pickup and drop-off are the same area. That is fine for a short move.",
      "whenTitle": "When should we come?",
      "whenSubtitle": "The driver can move as soon as they accept, or at the time you pick.",
      "whenNow": "Now",
      "whenNowHint": "We start looking for a driver as soon as you confirm, and tell you when they arrive once they take the job.",
      "whenScheduled": "Pick a time",
      "whenScheduledHint": "The time you pick is the pickup time. We start looking for a driver before it.",
      "pickDate": "Date",
      "dayToday": "Today",
      "dayTomorrow": "Tomorrow",
      "slotsTitle": "Pick a time",
      "slotGoneNotice": "The time you picked has passed. Everything else is kept.",
      "takeNearestSlot": "Take {when} instead",
      "slotPastHint": "That time has passed",
      "pickTime": "Time",
      "scheduledFor": "Scheduled for {when}",
      "priceTitle": "Your vehicle and price",
      "priceSubtitle": "One price, no haggling. It holds for 15 minutes.",
      "recommendedVehicle": "We recommend",
      "nearCeilingTitle": "The load is close to this vehicle's ceiling",
      "nearCeilingBody": "Add the size of the biggest piece before you confirm, so the class is the right one.",
      "nearCeilingAction": "Add the size",
      "whyThisVehicle": "Why we picked it",
      "whyThisVehicleBody": "Your load is about {volume} m³ and {weight} kg. A {vehicle} carries up to {capacity} m³ and {payload} kg, so it fits.",
      "changeVehicle": "Change the vehicle",
      "vehicleCapacity": "{payload} kg · {volume} m³",
      "stageRequested": "Requested",
      "stageComingToPickup": "Coming to pick up",
      "stageOnTheWay": "On the way",
      "stageDelivered": "Delivered",
      "stageRequestedShort": "Requested",
      "stageComingToPickupShort": "To pickup",
      "stageOnTheWayShort": "On the way",
      "stageDeliveredShort": "Delivered",
      "stageCancelled": "This move was cancelled",
      "stageDisputed": "A dispute is open",
      "statusNow": "Status now",
      "loadLabel": "Load",
      "sizeDecidesClass": "Size is what picks the class",
      "loadOverMax": "Load is larger than the jumbo",
      "priceFixed": "The price stays as shown",
      "priceBreakdownTitle": "How the price is built",
      "baseFare": "Base fare",
      "distanceCharge": "Distance",
      "loadingHelp": "Loading help",
      "stairsCharge": "Stairs",
      "waitingCharge": "Waiting",
      "returnLeg": "Return leg",
      "totalLabel": "Total",
      "commissionLabel": "MOVZI commission",
      "driverPayoutLabel": "The driver gets",
      "alternativesTitle": "Other vehicles",
      "quoteExpiresIn": "Price held for {time}",
      "quoteExpired": "This price expired. Get a fresh one.",
      "refreshQuote": "Get the price again",
      "getPrice": "Calculate the price",
      "returnLegAvailable": "Return trip available",
      "returnLegNote": "A van is already going back that way. Ask for a return load at a lower price.",
      "confirmTitle": "Confirm the booking",
      "confirmSubtitle": "Check the details. The driver calls the receiver before arriving.",
      "paymentMethod": "How you pay",
      "payCash": "Cash on delivery",
      "payCashHint": "Pay the driver when the load arrives. MOVZI takes its commission from the driver.",
      "payOnline": "Online at booking",
      "payOnlineHint": "Card payment is not live yet. Choose cash for now.",
      "payOnlineUnavailable": "Card payment opens in the next release. Book with cash today.",
      "receiverName": "Who receives it",
      "senderTitle": "The sender — the load goes back to him",
      "receiverTitle": "Receiver",
      "receiverPhone": "Receiver's mobile",
      "notesLabel": "Anything the driver should know",
      "notesHint": "Gate code, which entrance, fragile, call before arriving",
      "summaryTitle": "Summary",
      "detailsUnavailable": "Could not load the details",
      "staleSummary": "Last confirmed price · updated {when}",
      "summaryEmpty": "Nothing set yet",
      "confirmBooking": "Confirm the booking",
      "quoteExpiredNotice": "The price has expired. Fetch the current price before booking.",
      "quotePriceChanged": "{now} EGP now, was {was}",
      "bookingSuccess": "Booked",
      "bookingSuccessBody": "We are offering your move to drivers nearby. You will see the van on the map as soon as one accepts.",
      "viewTracking": "Follow the move",
      "trackingTitle": "Your move",
      "statusTimeline": "Progress",
      "statusDraft": "Draft",
      "statusQuoted": "Priced",
      "statusRequested": "Finding a driver",
      "statusAssigned": "The driver took the move",
      "statusEnRoutePickup": "Driver on the way",
      "statusAtPickup": "Driver at pickup",
      "statusLoaded": "Loaded",
      "statusInTransit": "On the road",
      "statusAtDropoff": "At the drop-off",
      "statusDelivered": "Delivered",
      "statusCompleted": "Completed",
      "statusCancelled": "Cancelled",
      "statusExpired": "No driver found nearby",
      "statusDisputed": "Under review",
      "driverLabel": "Driver",
      "callDriver": "Call the driver",
      "jobOtpTitle": "Give this code to the driver",
      "jobOtpBody": "The driver types it at your door. It is how we know the load arrived.",
      "cancelCardTitle": "Cancelled {when}",
      "cancelFeeLabel": "Cancellation fee",
      "cancelPaidLabel": "Paid",
      "cancelRefundLabel": "Refunded",
      "cancelNothingPaid": "Nothing was paid — this was cash on delivery",
      "rebookedFrom": "Started from move {ref}",
      "rebookAction": "Book it again",
      "searchAgainAction": "Search again",
      "returnTitle": "Take the goods back",
      "returnBody": "This move was cancelled after you loaded it. Take the goods back to the pickup address; your compensation is counted separately.",
      "openReturnRoute": "Open the way back",
      "recordReturn": "Record the return",
      "returnRecorded": "The return is recorded",
      "returnAddressLabel": "Return address",
      "compensationLabel": "Your share of the move",
      "cancelJob": "Cancel the move",
      "cancelJobTitle": "Cancel this move?",
      "cancelJobBody": "You can cancel free until the van is loaded. After that the driver is already carrying your load.",
      "cancelReasonLabel": "Why are you cancelling?",
      "keepJob": "Keep the move",
      "cancelConfirm": "Yes, cancel",
      "requestedAt": "Requested {when}",
      "trackPositionOld": "This position is old — refresh it",
      "lastSyncAt": "Last contact with the server {when}",
      "trackLastUpdate": "Move updated {when}",
      "awaitingDriver": "Waiting for a driver",
      "awaitingDriverBody": "Drivers nearby have your request. Usually one accepts within ten minutes.",
      "noTrackYet": "The driver's location is not available yet",
      "trackAwaitingDriver": "His location shows here as soon as a driver takes the move",
      "pickupLabelShort": "Pickup",
      "dropoffLabelShort": "Drop-off",
      "otpShareHint": "Share it only when the load is in your hands.",
      "otpFallback": "If the receiver cannot read it out, support can confirm the delivery instead.",
      "deliveryConfirmTitle": "Did your load arrive complete and undamaged?",
      "deliveryConfirmBody": "Check the photos, then confirm you have the goods",
      "deliveryConfirmState": "The driver marked it delivered",
      "confirmReceipt": "Yes, it arrived",
      "reportProblem": "Something went wrong",
      "proofPhotos": "Delivery photos",
      "deliveredAt": "Delivered {when}",
      "rateDriver": "Rate the driver",
      "ratingTitle": "How was the move?",
      "ratingSubtitle": "Your rating helps us improve the service.",
      "ratingCommentHint": "A sentence helps the next customer",
      "ratingCommentFieldHint": "Write your note here",
      "ratingTagsTitle": "What went well?",
      "tagOnTime": "On time",
      "tagCareful": "Careful with the load",
      "tagPolite": "Polite",
      "tagGoodValue": "Fair price",
      "tagHelped": "Helped carry",
      "submitRating": "Send the rating",
      "ratingThanks": "Thank you",
      "ratingThanksBody": "Thanks for sharing your experience with us.",
      "backToHome": "Back to home",
      "starsLabel": "{count} out of 5",
      "historyTitle": "Your moves",
      "historyEmpty": "No moves yet",
      "historyEmptyBody": "Book your first move and it will show up here with its price and driver.",
      "filterAll": "All",
      "filterActive": "Active",
      "filterCompleted": "Completed",
      "filterCancelled": "Cancelled",
      "jobNumber": "Job {id}",
      "repeatJob": "Book it again",
      "onboardingTitle": "Drive with MOVZI",
      "onboardingSubtitle": "Five photos and your vehicle. We review in one working day.",
      "kycTitle": "Your papers",
      "kycSubtitle": "Photograph each one flat, all four corners visible, no glare.",
      "kycIdFront": "National ID, front",
      "kycIdBack": "National ID, back",
      "kycLicence": "Driving licence",
      "kycVehicleRegistration": "Vehicle registration",
      "kycVehiclePhoto": "Photo of the vehicle",
      "kycVehicleClass": "Vehicle class",
      "kycPlate": "Plate number",
      "plateHint": "س ط ع 1234",
      "kycSubmit": "Send for review",
      "kycSubmittedTitle": "Papers sent",
      "kycSubmittedBody": "We review within one working day. You can watch your loads as soon as we approve.",
      "kycPendingTitle": "Under review",
      "kycPendingBody": "Your papers are with our team. Nothing else to do.",
      "kycRejectedTitle": "We need better photos",
      "kycRejectedBody": "Something in your papers was not readable. Send them again.",
      "kycApprovedTitle": "You are approved",
      "kycApprovedBody": "Turn on availability and loads start coming in.",
      "kycAllRequired": "All five photos and the plate are required",
      "kycPhotoHint": "Tap to photograph",
      "kycRetake": "Retake",
      "feedTitle": "Loads near you",
      "feedAvailable": "Taking loads",
      "feedUnavailable": "Not taking loads",
      "feedAvailableBody": "You are visible to customers in {zone}",
      "feedUnavailableBody": "Turn availability on to see loads.",
      "feedEmpty": "No loads right now",
      "feedEmptyBody": "We will show new loads here. Keep availability on.",
      "acceptJob": "Accept this load",
      "bidJob": "Offer a price",
      "bidAmount": "Your price in EGP",
      "bidSubmit": "Send the offer",
      "bidPlaced": "Offer sent. The customer picks.",
      "jobDistance": "{km}",
      "jobPayout": "You get {amount}",
      "offeredJobs": "Offered to you",
      "myActiveJobs": "Your active loads",
      "biddable": "Open to offers",
      "noActiveJobs": "No load in hand",
      "noActiveJobsBody": "Take one from the feed and it appears here with the next step.",
      "activeJobTitle": "Current load",
      "jobActionsTitle": "Next step",
      "advanceToEnRoute": "I'm heading to pickup",
      "advanceToAtPickup": "I've arrived at pickup",
      "advanceToLoaded": "Load is on the truck",
      "advanceToInTransit": "I'm on the road",
      "advanceToAtDropoff": "I've arrived at drop-off",
      "confirmAdvanceTitle": "Update the load?",
      "confirmAdvanceBody": "The customer sees this straight away. It cannot be undone.",
      "callShipper": "Call the customer",
      "shipperLabel": "Customer",
      "mapButton": "Map",
      "kycStatusLabel": "Document status",
      "driverVehicleTitle": "Vehicle and documents",
      "kycNotStarted": "Not started",
      "navigationHint": "Open the address in your maps app",
      "waitingTimer": "Waiting {time}",
      "waitingStart": "Start waiting clock",
      "jobCompletedTitle": "Load delivered",
      "jobCompletedBody": "Your payout is in the wallet. Commission is already deducted.",
      "statusLocked": "Finish the current step first",
      "podStart": "Capture proof of delivery",
      "podTitle": "Proof of delivery",
      "podStepOtp": "Code",
      "podStepPhotos": "Photos",
      "podStepSignature": "Signature",
      "podOtpTitle": "The receiver's code",
      "podOtpBody": "Ask the person receiving the load for the 4-digit code. It is on their phone.",
      "podOtpHint": "4 digits",
      "podOtpVerify": "Check the code",
      "podOtpWrong": "That code is not right. Ask the receiver again.",
      "podOtpOk": "Code accepted",
      "podPhotosTitle": "Photos of the delivered load",
      "podPhotosBody": "One to four. Shoot the load where it was put down, with the building in frame.",
      "podPhotoUnavailable": "The camera and the photo library both failed to open. Allow camera access in settings, or pick a photo from the gallery.",
      "podPhotoFromGallery": "From the gallery",
      "podSignatureTitle": "Signature on screen",
      "podSignatureBody": "Ask the receiver to sign with a finger.",
      "podSignatureClear": "Clear",
      "podSignatureRequired": "A signature is required",
      "podSubmit": "Finish the delivery",
      "podSubmittedTitle": "Delivery recorded",
      "podSubmittedBody": "The customer confirms and rates. Your payout lands in the wallet.",
      "podOfflineQueued": "Saved on the phone. It sends itself when the signal returns.",
      "podGeofenceWarning": "You are {meters} m from the drop-off. Move closer so you can confirm the delivery.",
      "podGeofenceOk": "You are at the drop-off",
      "podRetrySync": "Send now",
      "walletTitle": "Wallet",
      "walletBalance": "Available",
      "walletBalanceHint": "Earnings that reached the wallet. Cash you took at the door is not counted here.",
      "walletPending": "On the way",
      "walletCommissionOwed": "Commission you owe",
      "walletEntries": "Statement",
      "walletEmpty": "Nothing in the wallet yet",
      "walletEmptyBody": "Your first completed load puts money here.",
      "earningsToday": "Today",
      "earningsWeek": "Last 7 days",
      "earningsMonth": "This month",
      "jobEarnings": "Trip earnings",
      "withdrawalInfo": "Payouts go to your wallet number every evening, Sunday to Thursday.",
      "commissionCapWarning": "Your commission balance is high. Clear it to keep taking loads.",
      "entryCommission": "Commission",
      "entryPayout": "Trip earnings",
      "entryBonus": "Bonus",
      "entryAdjustment": "Adjustment",
      "entryCashCommissionOwed": "Cash commission owed",
      "entryPayoutSettled": "Payout credited to wallet",
      "entryDeduction": "Commission deducted from payout",
      "entryDeductionReason": "Settles the cash commission owed on earlier moves, listed under those moves.",
      "entryRemittance": "Commission paid back",
      "entryReversal": "Reversal",
      "entryCancellationFee": "Cancellation compensation",
      "errNetwork": "No connection. We saved what you did.",
      "errTimeout": "The server took too long. Try again.",
      "errUnauthorized": "Your session ended. Sign in again.",
      "errForbidden": "Your account cannot do this.",
      "errNotFound": "We could not find this.",
      "errConflict": "Someone else moved this first. Pull to refresh.",
      "errValidation": "Check the details and try again.",
      "errServer": "MOVZI had a problem. Try again in a minute.",
      "errUnknown": "Something unexpected happened.",
      "errQuoteExpired": "This price expired. Get a fresh one.",
      "errOfflineQueued": "No connection. Saved to send later.",
      "errLocationDenied": "Turn on location for this to work.",
      "sendLocationNow": "Send my location now",
      "errCameraDenied": "Camera permission is off. Enable it in settings.",
      "reportProblemBody": "Keep the trip number and delivery photos for support. This screen does not submit a report.",
      "reportProblemSent": "Case opened. Our team calls you within the hour.",
      "podSignatureHint": "Receiver signs here with a finger",
      "driverKycWaiting": "Your papers are with our team. You can still look around.",
      "feedZoneLabel": "Working area",
      "bidAmountHint": "e.g. 850",
      "earningsEmpty": "No loads in this period",
      "earningsEmptyBody": "Finish a load and its payout appears here.",
      "walletPayout": "Payout to your wallet",
      "activeJobNone": "Pick a load from the feed first",
      "availabilityOn": "Availability is on",
      "availabilityOff": "Availability is off",
      "plateRequired": "Enter the plate number",
      "vehicleRequired": "Choose your vehicle class",
      "payUnknown": "Earnings unavailable",
      "moreMoves": "Load more moves",
      "noFilterMoves": "No moves match this filter",
      "firstItem": "Start with your largest item. You can add more below.",
      "futureTime": "Choose a time later than now.",
      "reviewMove": "Review move",
      "selectedVehicle": "Selected vehicle",
      "lastPosition": "Last location update",
      "trackFailed": "Could not update the driver’s location.",
      "ratingFailed": "Your rating was not sent. Try again below.",
      "photoMissing": "Photo unavailable",
      "checkStatus": "Check approval status",
      "documentsReady": "Photos ready",
      "bidInvalid": "Enter a positive whole amount in EGP.",
      "bidFailed": "Offer not sent. Check the amount and try again.",
      "moreOffers": "Load more offers",
      "goOnline": "Start taking loads",
      "availabilityFailed": "Availability did not change. Try again.",
      "callReceiver": "Call receiver",
      "compareVehicles": "Compare vehicles",
      "comparisonOnly": "For comparison only. Booking uses the recommended vehicle and the original price.",
      "backToQuote": "Back to the quoted price",
      "comparisonPrice": "Comparison price",
      "conditionRecovery": "Photograph the goods now and save the photo before delivery proof",
      "conditionRetry": "Return to the job and save a condition photo before trying again",
      "verificationStatus": "Verification status",
      "navHome": "Home",
      "navJobs": "Jobs",
      "navActive": "My job",
      "navOffers": "Offers",
      "moveNow": "Start a new move",
      "startHint": "Describe the load and route to see your price before booking",
      "paymentHistory": "Trip payments",
      "paymentHistoryHint": "Completed moves and their payment methods",
      "routeHint": "Pickup and drop-off",
      "mapMissing": "Move location unavailable",
      "cashEarnings": "Net cash earnings",
      "pendingEarnings": "Pending earnings",
      "noPayments": "No completed trips yet",
      "otherCharge": "Other charges",
      "loginCodeError": "Check the 4-digit sign-in code or request another",
      "unreachable": "Can’t reach MOVZI",
      "notVerified": "Not verified",
      "photoAddHint": "Take a clear photo before saving",
      "tripCount": "Trips",
      "reloadMap": "Reload map",
      "lowRatingHint": "Describe the problem to help our team review the trip",
      "shipperSpentLabel": "Spent on moves",
      "shipperSpentHint": "The total for moves that finished. Moves still running are not counted here.",
      "shipperExpected": "Expected to pay",
      "shipperCompletedMoves": "Completed moves",
      "payCashShort": "Cash",
      "payOnlineShort": "Online",
      "deliveryDisputedState": "You reported a problem",
      "deliveryDisputedBody": "This move will not close until the dispute is resolved.",
      "cancelFeeBody": "The load is on the van, so the driver is paid {amount} for the trip. The cancel cannot be undone.",
      "driverCancelledTitle": "The move was cancelled",
      "driverCancelledBody": "The customer cancelled after loading. Your compensation is {amount}.",
      "cancelReasonRequired": "Say why you are cancelling first - the driver reads it",
      "driverCancelledReturn": "The goods go back to the pickup address: {address}, and that fee covers the trip.",
      "driverCancelledReturnNoAddress": "The goods go back to the pickup address you collected them from, and that fee covers the trip.",
      "shipperCancelledPaidTitle": "Cancelled - you paid {amount}",
      "shipperCancelledPaidBody": "That is the driver's compensation for the trip you had already loaded. The goods go back to the pickup address, and the fee covers that return trip.",
      "shipperCancelledReasonLabel": "What you wrote",
      "moveRefLabel": "Move",
      "trackCancelledNoMap": "This move was cancelled, so there is no live location",
      "trackExpiredNoMap": "No driver took this move, so there is no live location",
      "trackCancelledAt": "{time}",
      "trackExpiredAt": "{time}",
      "editProfile": "Edit details",
      "profileNameLabel": "Name",
      "profileEmailLabel": "Email (optional)",
      "profileEmailHint": "Support replies here when it needs to reach you",
      "profileSave": "Save",
      "profileSaved": "Your details were updated",
      "profileNameRequired": "The name needs at least two letters",
      "phoneChangeTitle": "Change your phone",
      "phoneChangeBody": "We will send a code to the new number. Your current number keeps working until you confirm.",
      "phoneChangeNew": "The new number",
      "phoneChangeSend": "Send the code",
      "phoneChangeCode": "The code you got",
      "phoneChangeConfirm": "Confirm the number",
      "phoneChanged": "Your number was changed",
      "phoneChangeLabel": "Phone number",
      "phoneChangeTaken": "That number already has an account",
      "accountDelete": "Delete account",
      "accountDeleteBody": "Your account closes and this number can no longer sign in. Completed moves stay in the other side's history.",
      "accountDeleteBlockedMove": "You have a move that has not finished. Finish or cancel it first, then come back to close the account.",
      "accountDeleteBlockedMoney": "You still owe money on the wallet. Settle it first, then come back to close the account.",
      "accountDeleteConfirm": "Delete account",
      "payTitle": "Payment",
      "payCod": "Cash on delivery",
      "payUpdates": "Move updates reach you here in the app.",
      "walletStatement": "Wallet and what is owed",
      "opsQueueTitle": "Driver applications",
      "opsApprove": "Approve",
      "opsReject": "Reject",
      "opsRejectTitle": "Why is it rejected",
      "opsRejectReason": "The reason the driver will see",
      "opsRejectPaper": "Which paper is it about?",
      "opsRejectAllPapers": "All papers",
      "opsReasonRequired": "Write a clear reason, at least 3 characters",
      "opsDocuments": "Papers",
      "opsStatusPending": "In review",
      "opsColName": "Name",
      "opsColVehicle": "Vehicle",
      "opsColSubmitted": "Submitted",
      "opsColState": "State",
      "opsApproveUnseen": "\"{label}\" never opened. Approving without seeing it is a blind call. Are you sure?",
      "opsApproveUnseenGo": "Approve anyway",
      "opsPaperUnavailable": "Could not open the image",
      "opsPaperUnavailableBody": "The paper may be fine and the download may have failed. Try again before rejecting it.",
      "opsPlate": "Plate",
      "opsClass": "Class",
      "opsSubmitted": "Submitted",
      "opsEmpty": "Nothing waiting right now",
      "opsApprovedToast": "Approved - the driver can take moves",
      "opsRejectedToast": "Rejected - the driver sees the reason",
      "opsWaiting": "Waiting for review",
      "docIdFront": "ID (front)",
      "docIdBack": "ID (back)",
      "docLicence": "Driving licence",
      "docRegistration": "Vehicle registration",
      "docVehiclePhoto": "Vehicle photo",
      "receiptOpen": "Open receipt",
      "handoverCode": "Handover code for the receiver",
      "liveMovesCount": "You have {count} moves running",
      "conditionNeedTwo": "Two photos at least, or the condition is not saved",
      "conditionPhotoRule": "{count} so far: two is enough, four is the most",
      "requestArrivedBeforePause": "Arrived before you paused",
      "nameRequired": "Enter your name - it is what the customer sees",
      "kycMissingNext": "Missing: {items}",
      "kycReviewTitle": "Review",
      "kycStageIdentity": "Identity",
      "kycStageVehicle": "Vehicle",
      "kycNext": "Next",
      "kycBack": "Back",
      "kycPaperApproved": "Accepted",
      "kycPaperPending": "Under review",
      "kycPaperRejected": "Rejected",
      "kycPaperKept": "On file with us",
      "kycPaperRetake": "Needs a new photo",
      "kycReviewNote": "Your documents are seen only by the MOVZI team, to verify you before you can take jobs.",
      "itemLine": "{category} • {count}",
      "piecesOne": "1 piece",
      "piecesTwo": "2 pieces",
      "piecesCount": "{count} pieces",
      "iamReceiver": "I am the receiver",
      "iamReceiverHint": "The goods come to the number you are booking from.",
      "receiverElseHint": "Name and number of whoever takes the delivery.",
      "cancelPolicyTitle": "Cancellation policy",
      "cancelPolicyBody": "Cancel free until the van is loaded.",
      "confirmBookingAmount": "Book the move — {amount}",
      "aboutPct": "about {pct}",
      "refresh": "Refresh",
      "mapRouteDescription": "Route map from {from} to {to}",
      "itemRemoved": "Item removed",
      "photoRemoved": "Photo removed",
      "undo": "Undo",
      "statusAssignedToMe": "This move is yours",
      "disputeTitle": "What went wrong?",
      "disputeReasonHint": "Say what happened: what is missing or damaged",
      "disputeReasonRequired": "Say what went wrong first",
      "disputePhotosOptional": "Photos (optional)",
      "disputeAddPhoto": "Add a photo",
      "disputeSubmit": "Send the report",
      "disputeSent": "Report sent. MOVZI is reviewing it.",
      "disputeBanner": "This move is under dispute",
      "disputeUnderReview": "MOVZI ops is reviewing it. There is nothing for you to do.",
      "disputeResolvedLabel": "Dispute resolved",
      "opsTabKyc": "Verification",
      "opsTabReturns": "Returns",
      "opsReturnsEmpty": "No moves cancelled after pickup",
      "opsDriverShare": "The driver's share of the move",
      "opsReturnBack": "Goods came back",
      "opsReturnOut": "Still with the driver",
      "opsTabDisputes": "Disputes",
      "opsDisputesEmpty": "No disputes waiting",
      "opsDisputeOpen": "Open",
      "opsDisputeResolved": "Resolved",
      "opsDisputeResolve": "Resolve",
      "opsDisputeOutcome": "Outcome",
      "opsDisputeOutcomeHint": "Say what was decided",
      "opsDisputeResolveToast": "Dispute resolved",
      "opsDisputeReasonLabel": "The complaint",
      "opsDisputePhotos": "Dispute photos",
      "opsDisputeRaisedBy": "Raised by",
      "opsOutcomeShipper": "Upheld: the shipper is refunded",
      "opsOutcomeDriver": "Upheld: the driver keeps his pay",
      "opsOutcomeSplit": "Split: the money is shared",
      "opsOutcomeNone": "No refund: no money moves",
      "opsDisputePickOutcome": "Pick the outcome",
      "pickStars": "Pick a star rating first",
      "searchMovesHint": "Search by move number or address",
      "dateFilterAll": "All dates",
      "dateFilterToday": "Today",
      "dateFilterWeek": "Last 7 days",
      "dateFilterMonth": "This month",
      "dateFilterTooltip": "Filter by date",
      "searchClear": "Clear search",
      "refCopied": "Reference copied",
      "plateInvalid": "A plate needs letters then at least two digits, for example: S T A 1234",
      "takePhotoWithCamera": "Take the photo with the camera",
      "editPapers": "Edit your papers",
      "podWaivePhotos": "No camera? Finish without photos",
      "podWaiveTitle": "Deliver without photos?",
      "podWaiveBody": "The delivery will be completed without photos of the goods, and the job will record that it was closed without them. The office and the customer will see it.",
      "podWaiveConfirm": "Yes, finish",
      "podWaivedNotice": "The job will record that it was delivered without photos.",
      "proofPhotosWaived": "Delivered without photos",
      "proofWaivedNoCamera": "The phone has no working camera",
      "proofWaivedPermission": "Camera permission was denied on the phone",
      "proofWaivedCaptureFailed": "The capture failed",
      "proofWaivedNote": "The driver confirmed he could not take a photo, and the delivery was recorded without one.",
      "reviewProof": "Review the proof of delivery",
      "preflightTitle": "Before you start",
      "preflightCondition": "Pickup condition photos",
      "preflightLocation": "Location",
      "preflightCode": "Receiver code",
      "preflightOk": "Ready",
      "preflightMissing": "Missing",
      "preflightChecking": "Checking…",
      "preflightCodeHint": "The receiver gives it to you",
      "openLocationSettings": "Open location settings",
      "podReceiverFallback": "The receiver",
      "podAgreement": "{name}, your signature means the load arrived and matches the booking.",
      "podCashToDriver": "You hand the driver {amount} in cash before you leave.",
      "podProblem": "Something is wrong",
      "podProblemTitle": "The receiver will not accept the load or sign",
      "podProblemBody": "A delivery cannot be closed without a signature. Call the shipper; they decide what happens next.",
      "podProblemNoNumber": "This move has no shipper number.",
      "podSignFirst": "Sign in the box first, then confirm the delivery.",
      "myPayments": "My payments",
      "walletBalanceAround": "Before {before} · after {after}",
      "payoutStateRequested": "Requested",
      "payoutStateProcessing": "In progress",
      "payoutStatePaid": "Paid",
      "payoutRequestedOn": "Asked {at}",
      "payoutPaidOn": "Paid {at}",
      "payoutTitle": "Withdraw",
      "payoutUnavailable": "We could not load the payout details. Try again.",
      "payoutTerms": "Paid to InstaPay or a mobile wallet, from {min}. Fee {fee}. Next business day.",
      "payoutTermsFree": "Paid to InstaPay or a mobile wallet, from {min}, with no fee. Next business day.",
      "payoutRequest": "Request a payout",
      "payoutSheetBody": "The whole {amount} goes. Where should it land?",
      "payoutBank": "Bank transfer",
      "payoutBankAccount": "Account number or IBAN",
      "payoutStateFailed": "Rejected",
      "payoutFailedReason": "Reason: {reason}",
      "payoutAvailableNow": "{amount} available to withdraw",
      "payoutInstapay": "InstaPay",
      "payoutWallet": "Mobile wallet",
      "payoutInstapayHandle": "InstaPay handle",
      "payoutWalletNumber": "Wallet number",
      "payoutConfirm": "Confirm the request",
      "payoutBelowMinimum": "Payouts start at {min}.",
      "arrivalDistanceUnknown": "Distance to pickup not available",
      "newRequest": "New request",
      "lastUpdate": "Updated {when}",
      "collectCashTitle": "Collect from the receiver",
      "collectCashCollected": "Collected from the receiver",
      "collectPrepaidTitle": "Already paid",
      "collectPrepaidBody": "Paid - nothing to collect in cash",
      "vehicleShort": "Vehicle",
      "unitFurnitureOne": "one piece of furniture",
      "unitFurnitureTwo": "two pieces of furniture",
      "unitFurnitureFew": "{count} pieces of furniture",
      "unitFurnitureMany": "{count} pieces of furniture",
      "unitApplianceOne": "one appliance",
      "unitApplianceTwo": "two appliances",
      "unitApplianceFew": "{count} appliances",
      "unitApplianceMany": "{count} appliances",
      "unitCartonOne": "one carton",
      "unitCartonTwo": "two cartons",
      "unitCartonFew": "{count} cartons",
      "unitCartonMany": "{count} cartons",
      "piecesFew": "{count} pieces",
      "piecesMany": "{count} pieces",
      "receiverNameRow": "Name",
      "receiverPhoneRow": "Phone",
      "lastPositionFrom": "Last position from the driver {when}",
      "opsEmptyBody": "Verification requests land here as soon as a driver sends their papers. If you are waiting for one and it is not here, refresh the list.",
      "opsRefresh": "Refresh the list",
      "opsDisputesEmptyBody": "Disputes appear here as soon as a customer or driver reports a problem with a move. Nothing is open right now.",
      "opsDisputeReview": "Review the dispute",
      "opsDisputeCardTitle": "Dispute on move {ref} · {kind}",
      "opsDisputeKindRating": "Rated {stars} of 5",
      "opsDisputeKindShipment": "Dispute about the load",
      "opsDisputeAmount": "Amount {amount}",
      "opsDisputeReviewTitle": "Dispute on move {ref}",
      "statusArrivedMyself": "I have arrived at the dropoff",
      "keepMove": "Keep the move",
      "deliveryConfirmBodyWaived": "This move has no photos. Confirm the handover and that is enough.",
      "receiptQuestion": "Did you receive everything, complete and undamaged?",
      "receiptConfirmBody": "Confirming closes the move. If something is missing or damaged, tell us first from the problem button.",
      "receiptConfirmYes": "Yes, I received it complete",
      "feedOfflineTitle": "We are not offering you moves right now",
      "photosUploadFailed": "{done} of {total} photos uploaded. Retry the rest before you confirm.",
      "photoUploaded": "Uploaded",
      "otpNoSms": "No SMS gateway is set up on the server. The code is shown here only",
      "otpSendFailed": "The code could not be sent. Try again or change the number",
      "savedAddresses": "Saved addresses",
      "addressSaveTitle": "Keep these addresses?",
      "addressSaveBody": "They show up as shortcuts next time. Nothing is saved without asking you.",
      "addressSaveYes": "Keep them",
      "addressSaveNo": "Not now",
      "addressUseSaved": "Use the saved address {address}",
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ar' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
