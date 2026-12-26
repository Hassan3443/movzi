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

  String get proofUnavailable => _s("proofUnavailable");
  String get proofSignatureOnFile => _s("proofSignatureOnFile");
  String trackCompletedAt(String when) => _s("trackCompletedAt").replaceAll('{when}', when);
  String get deliveryCodeTitle => _s("deliveryCodeTitle");
  String get deliveryCodeHint => _s("deliveryCodeHint");
  String get includesLoading => _s("includesLoading");
  String get dayAfterTomorrow => _s("dayAfterTomorrow");
  String get slotExpired => _s("slotExpired");
  String get swapEnds => _s("swapEnds");
  String get pickupDetailsTitle => _s("pickupDetailsTitle");
  String get dropoffDetailsTitle => _s("dropoffDetailsTitle");
  String get floorLabel => _s("floorLabel");
  String get floorGround => _s("floorGround");
  String floorNumber(String n) => _s("floorNumber").replaceAll('{n}', n);
  String get elevatorQuestion => _s("elevatorQuestion");
  String get mapApproximate => _s("mapApproximate");
  String get furnitureTable => _s("furnitureTable");
  String get furnitureChair => _s("furnitureChair");
  String get furnitureDesk => _s("furnitureDesk");
  String get applianceFridge => _s("applianceFridge");
  String get applianceWasher => _s("applianceWasher");
  String get applianceOven => _s("applianceOven");
  String get applianceAc => _s("applianceAc");
  String get applianceTv => _s("applianceTv");
  String get itemsSelectedTitle => _s("itemsSelectedTitle");
  String get addAnotherItem => _s("addAnotherItem");
  String get addToLoad => _s("addToLoad");
  String get saveEdits => _s("saveEdits");
  String get dimensionsToggle => _s("dimensionsToggle");
  String get dimensionsHint => _s("dimensionsHint");
  String get loadingHelpFee => _s("loadingHelpFee");
  String get hintAddItem => _s("hintAddItem");
  String get hintPickupAddress => _s("hintPickupAddress");
  String get hintChooseTime => _s("hintChooseTime");
  String stepCounterCompact(String step, String total) => _s("stepCounterCompact").replaceAll('{step}', step).replaceAll('{total}', total);
  String get bookingStepItems => _s("bookingStepItems");
  String get bookingStepAddresses => _s("bookingStepAddresses");
  String get bookingStepSchedule => _s("bookingStepSchedule");
  String get bookingStepPrice => _s("bookingStepPrice");
  String get actionToAddresses => _s("actionToAddresses");
  String get actionPickTime => _s("actionPickTime");
  String get actionSeePrice => _s("actionSeePrice");
  String get appName => _s("appName");
  String get appTagline => _s("appTagline");
  String get roleShipper => _s("roleShipper");
  String get roleDriver => _s("roleDriver");
  String get continueLabel => _s("continueLabel");
  String get back => _s("back");
  String get capturePreviewTitle => _s("capturePreviewTitle");
  String get captureUse => _s("captureUse");
  String get captureRetake => _s("captureRetake");
  String get captureDeniedTitle => _s("captureDeniedTitle");
  String get captureDeniedBody => _s("captureDeniedBody");
  String get captureNoCameraTitle => _s("captureNoCameraTitle");
  String get captureNoCameraBody => _s("captureNoCameraBody");
  String get captureFailedTitle => _s("captureFailedTitle");
  String get captureFailedBody => _s("captureFailedBody");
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
  String stepOf(String step, String total) => _s("stepOf").replaceAll('{step}', step).replaceAll('{total}', total);
  String get stepWhat => _s("stepWhat");
  String get stepWhere => _s("stepWhere");
  String get stepWhen => _s("stepWhen");
  String get stepPrice => _s("stepPrice");
  String get stepConfirm => _s("stepConfirm");
  String get whatTitle => _s("whatTitle");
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
  String get whenRow => _s("whenRow");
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
  String get stageReceived => _s("stageReceived");
  String get stageRequestedShort => _s("stageRequestedShort");
  String get stageComingToPickupShort => _s("stageComingToPickupShort");
  String get stageOnTheWayShort => _s("stageOnTheWayShort");
  String get stageDeliveredShort => _s("stageDeliveredShort");
  String get stageReceivedShort => _s("stageReceivedShort");
  String get stageAwaitingReceipt => _s("stageAwaitingReceipt");
  String get stageClosedUnconfirmed => _s("stageClosedUnconfirmed");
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
  String get statusDriverRecorded => _s("statusDriverRecorded");
  String get statusDriverRecordedBody => _s("statusDriverRecordedBody");
  String get cancelReturnLabel => _s("cancelReturnLabel");
  String get cancelReturnOpen => _s("cancelReturnOpen");
  String get cancelReturnDone => _s("cancelReturnDone");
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
  String get deliveryConfirmHeader => _s("deliveryConfirmHeader");
  String deliveryPhotosCount(String count) => _s("deliveryPhotosCount").replaceAll('{count}', count);
  String get deliveryVerifiedBadge => _s("deliveryVerifiedBadge");
  String get deliveryDestinationLabel => _s("deliveryDestinationLabel");
  String get deliveryTimeLabel => _s("deliveryTimeLabel");
  String get deliveryTotalLabel => _s("deliveryTotalLabel");
  String get paymentStatusLabel => _s("paymentStatusLabel");
  String get paymentStatusPaid => _s("paymentStatusPaid");
  String get paymentStatusNotRecorded => _s("paymentStatusNotRecorded");
  String get paymentStatusCollected => _s("paymentStatusCollected");
  String paymentStatusPartial(String paid, String due) => _s("paymentStatusPartial").replaceAll('{paid}', paid).replaceAll('{due}', due);
  String get moveRefLabel => _s("moveRefLabel");
  String get copyReference => _s("copyReference");
  String get referenceCopied => _s("referenceCopied");
  String get confirmReceiptPrimary => _s("confirmReceiptPrimary");
  String get confirmReceiptDialogTitle => _s("confirmReceiptDialogTitle");
  String get confirmReceiptDialogBody => _s("confirmReceiptDialogBody");
  String get confirmReceiptFailed => _s("confirmReceiptFailed");
  String get reviewAgain => _s("reviewAgain");
  String get rateAction => _s("rateAction");
  String get receiptConfirmedTitle => _s("receiptConfirmedTitle");
  String get receiptConfirmedBody => _s("receiptConfirmedBody");
  String get deliveryConfirmBody => _s("deliveryConfirmBody");
  String get deliveryConfirmState => _s("deliveryConfirmState");
  String get confirmReceipt => _s("confirmReceipt");
  String get reportProblem => _s("reportProblem");
  String get proofPhotos => _s("proofPhotos");
  String deliveredAt(String when) => _s("deliveredAt").replaceAll('{when}', when);
  String get rateDriver => _s("rateDriver");
  String get ratingHeader => _s("ratingHeader");
  String get ratingSkip => _s("ratingSkip");
  String get ratingFeedback1 => _s("ratingFeedback1");
  String get ratingFeedback2 => _s("ratingFeedback2");
  String get ratingFeedback3 => _s("ratingFeedback3");
  String get ratingFeedback4 => _s("ratingFeedback4");
  String get ratingFeedback5 => _s("ratingFeedback5");
  String get ratingTagsPositiveQ => _s("ratingTagsPositiveQ");
  String get ratingTagsNeutralQ => _s("ratingTagsNeutralQ");
  String get ratingTagsNegativeQ => _s("ratingTagsNegativeQ");
  String get tagEasyContact => _s("tagEasyContact");
  String get tagPunctuality => _s("tagPunctuality");
  String get tagManner => _s("tagManner");
  String get tagCare => _s("tagCare");
  String get tagPrice => _s("tagPrice");
  String get tagCommunication => _s("tagCommunication");
  String get tagBookingEase => _s("tagBookingEase");
  String get tagLateDriver => _s("tagLateDriver");
  String get tagDamaged => _s("tagDamaged");
  String get tagBadManner => _s("tagBadManner");
  String get tagPriceIssue => _s("tagPriceIssue");
  String get tagContactIssue => _s("tagContactIssue");
  String get tagOtherIssue => _s("tagOtherIssue");
  String get ratingSupportTitle => _s("ratingSupportTitle");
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
  String get paymentHistory => _s("paymentHistory");
  String get paymentHistoryHint => _s("paymentHistoryHint");
  String get routeHint => _s("routeHint");
  String get mapMissing => _s("mapMissing");
  String get mapUnavailable => _s("mapUnavailable");
  String get mapUnavailableBody => _s("mapUnavailableBody");
  String get mapRetry => _s("mapRetry");
  String get complaintAwaitingInfoTitle => _s("complaintAwaitingInfoTitle");
  String get complaintAwaitingInfoBody => _s("complaintAwaitingInfoBody");
  String get complaintAddInfoAction => _s("complaintAddInfoAction");
  String get complaintInfoFieldLabel => _s("complaintInfoFieldLabel");
  String get complaintInfoAddPhoto => _s("complaintInfoAddPhoto");
  String get complaintInfoSend => _s("complaintInfoSend");
  String get complaintInfoSent => _s("complaintInfoSent");
  String get complaintInfoSendFailed => _s("complaintInfoSendFailed");
  String opsCaseMoveRef(String ref) => _s("opsCaseMoveRef").replaceAll('{ref}', ref);
  String get opsCaseAssignedTo => _s("opsCaseAssignedTo");
  String get opsCaseUnassigned => _s("opsCaseUnassigned");
  String get opsCaseInfoRequested => _s("opsCaseInfoRequested");
  String get opsCaseWaitingOnCustomer => _s("opsCaseWaitingOnCustomer");
  String get opsCaseRequestInfo => _s("opsCaseRequestInfo");
  String get opsCaseRequestInfoHint => _s("opsCaseRequestInfoHint");
  String get opsCaseRequestInfoSend => _s("opsCaseRequestInfoSend");
  String get opsCaseRequestInfoSent => _s("opsCaseRequestInfoSent");
  String get opsCaseTakeCase => _s("opsCaseTakeCase");
  String get opsCaseReleaseCase => _s("opsCaseReleaseCase");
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
  String get liveMovesZero => _s("liveMovesZero");
  String get liveMovesOne => _s("liveMovesOne");
  String get liveMovesTwo => _s("liveMovesTwo");
  String liveMovesFew(String count) => _s("liveMovesFew").replaceAll('{count}', count);
  String liveMovesMany(String count) => _s("liveMovesMany").replaceAll('{count}', count);
  String liveMovesOther(String count) => _s("liveMovesOther").replaceAll('{count}', count);
  String get waitingMovesZero => _s("waitingMovesZero");
  String get waitingMovesOne => _s("waitingMovesOne");
  String get waitingMovesTwo => _s("waitingMovesTwo");
  String waitingMovesFew(String count) => _s("waitingMovesFew").replaceAll('{count}', count);
  String waitingMovesMany(String count) => _s("waitingMovesMany").replaceAll('{count}', count);
  String waitingMovesOther(String count) => _s("waitingMovesOther").replaceAll('{count}', count);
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
  String get disputeSheetTitle => _s("disputeSheetTitle");
  String get disputeSubtitle => _s("disputeSubtitle");
  String get disputeCategoryLabel => _s("disputeCategoryLabel");
  String get disputeCategoryRequired => _s("disputeCategoryRequired");
  String get disputeCatDamaged => _s("disputeCatDamaged");
  String get disputeCatMissing => _s("disputeCatMissing");
  String get disputeCatNotDelivered => _s("disputeCatNotDelivered");
  String get disputeCatAmount => _s("disputeCatAmount");
  String get disputeCatDriver => _s("disputeCatDriver");
  String get disputeCatOther => _s("disputeCatOther");
  String get disputeDetailsLabel => _s("disputeDetailsLabel");
  String get disputeDetailsHint => _s("disputeDetailsHint");
  String get disputePhotosTitle => _s("disputePhotosTitle");
  String get disputePhotosHelp => _s("disputePhotosHelp");
  String get disputeSuccessTitle => _s("disputeSuccessTitle");
  String get disputeSuccessBody => _s("disputeSuccessBody");
  String get disputeFollowUpAction => _s("disputeFollowUpAction");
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
  String get opsOutcomeShipperHint => _s("opsOutcomeShipperHint");
  String get opsOutcomeDriver => _s("opsOutcomeDriver");
  String get opsOutcomeDriverHint => _s("opsOutcomeDriverHint");
  String get opsOutcomeSplit => _s("opsOutcomeSplit");
  String get opsOutcomeSplitHint => _s("opsOutcomeSplitHint");
  String get opsOutcomeNone => _s("opsOutcomeNone");
  String get opsOutcomeNoneHint => _s("opsOutcomeNoneHint");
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
  String get otpSendFailed => _s("otpSendFailed");
  String get savedAddresses => _s("savedAddresses");
  String get addressSaveTitle => _s("addressSaveTitle");
  String get addressSaveBody => _s("addressSaveBody");
  String get addressSaveYes => _s("addressSaveYes");
  String get addressSaveNo => _s("addressSaveNo");
  String addressUseSaved(String address) => _s("addressUseSaved").replaceAll('{address}', address);
  String get languageSwitchLabel => _s("languageSwitchLabel");
  String get authWelcomeTitle => _s("authWelcomeTitle");
  String get authMobileLabel => _s("authMobileLabel");
  String get authMobileHint => _s("authMobileHint");
  String get authContinue => _s("authContinue");
  String get authOtpTitle => _s("authOtpTitle");
  String authOtpSentTo(String count) => _s("authOtpSentTo").replaceAll('{count}', count);
  String get authEditNumber => _s("authEditNumber");
  String authResendIn(String clock) => _s("authResendIn").replaceAll('{clock}', clock);
  String get authResendNow => _s("authResendNow");
  String get authResent => _s("authResent");
  String get authErrPhoneInvalid => _s("authErrPhoneInvalid");
  String get authErrPhoneShort => _s("authErrPhoneShort");
  String get authErrCodeWrong => _s("authErrCodeWrong");
  String get authErrCodeExpired => _s("authErrCodeExpired");
  String get authErrNetwork => _s("authErrNetwork");
  String get authErrTooMany => _s("authErrTooMany");
  String authOtpBoxesLabel(String count) => _s("authOtpBoxesLabel").replaceAll('{count}', count);
  String get authTermsPrefix => _s("authTermsPrefix");
  String get authTerms => _s("authTerms");
  String get authAnd => _s("authAnd");
  String get authPrivacy => _s("authPrivacy");
  String get demoWaking => _s("demoWaking");
  String get demoSlow => _s("demoSlow");
  String get demoFailed => _s("demoFailed");
  String get pickupUnavailable => _s("pickupUnavailable");
  String get dropoffUnavailable => _s("dropoffUnavailable");
  String get movesTitle => _s("movesTitle");
  String get activeMovesTitle => _s("activeMovesTitle");
  String get searchNoResultsTitle => _s("searchNoResultsTitle");
  String get searchNoResultsBody => _s("searchNoResultsBody");
  String get clearFilters => _s("clearFilters");
  String get movesEmptyTitle => _s("movesEmptyTitle");
  String get movesEmptyBody => _s("movesEmptyBody");
  String get dateFilterTitle => _s("dateFilterTitle");
  String get dateFilterApply => _s("dateFilterApply");
  String get dateFilterReset => _s("dateFilterReset");
  String get newMoveShort => _s("newMoveShort");
  String get reviewDelivery => _s("reviewDelivery");
  String get myAccountTitle => _s("myAccountTitle");
  String get accountGroup => _s("accountGroup");
  String get personalData => _s("personalData");
  String get editData => _s("editData");
  String get preferencesGroup => _s("preferencesGroup");
  String get notifications => _s("notifications");
  String get notificationsBody => _s("notificationsBody");
  String get paymentGroup => _s("paymentGroup");
  String get helpGroup => _s("helpGroup");
  String get aboutGroup => _s("aboutGroup");
  String get aboutApp => _s("aboutApp");
  String get logoutConfirmBody => _s("logoutConfirmBody");
  String get languageSheetTitle => _s("languageSheetTitle");
  String get paymentsHistoryRow => _s("paymentsHistoryRow");
  String get availabilityAvailableTitle => _s("availabilityAvailableTitle");
  String get availabilityAvailableBody => _s("availabilityAvailableBody");
  String get availabilityPausedTitle => _s("availabilityPausedTitle");
  String get availabilityPausedBody => _s("availabilityPausedBody");
  String get requestsAvailability => _s("requestsAvailability");
  String get requestsEnabled => _s("requestsEnabled");
  String get requestsDisabled => _s("requestsDisabled");
  String driverGreetingTitle(String name) => _s("driverGreetingTitle").replaceAll('{name}', name);
  String get driverGreetingPlain => _s("driverGreetingPlain");
  String get driverHomeTitle => _s("driverHomeTitle");
  String get dailySummaryTitle => _s("dailySummaryTitle");
  String get dailyEarnings => _s("dailyEarnings");
  String get dailyMoves => _s("dailyMoves");
  String get dailyCash => _s("dailyCash");
  String get homeReadyTitle => _s("homeReadyTitle");
  String get homeReadyBody => _s("homeReadyBody");
  String get homeReadyAction => _s("homeReadyAction");
  String get homeNoRequests => _s("homeNoRequests");
  String get homeNoRequestsBody => _s("homeNoRequestsBody");
  String get homeOfflineTitle => _s("homeOfflineTitle");
  String get homeOfflineBody => _s("homeOfflineBody");
  String get homeOfflineAction => _s("homeOfflineAction");
  String get continueMove => _s("continueMove");
  String get activeMoveLabel => _s("activeMoveLabel");
  String get nextDestination => _s("nextDestination");
  String get openInMaps => _s("openInMaps");
  String get copyAddress => _s("copyAddress");
  String get addressCopied => _s("addressCopied");
  String get contactSender => _s("contactSender");
  String get contactReceiver => _s("contactReceiver");
  String get contactUnavailable => _s("contactUnavailable");
  String get callContact => _s("callContact");
  String get whatsappContact => _s("whatsappContact");
  String get cashCollectPrompt => _s("cashCollectPrompt");
  String get cashCollectedAction => _s("cashCollectedAction");
  String get cashProblemAction => _s("cashProblemAction");
  String get cashConfirmTitle => _s("cashConfirmTitle");
  String cashConfirmBody(String amount) => _s("cashConfirmBody").replaceAll('{amount}', amount);
  String get cashRecordedCollected => _s("cashRecordedCollected");
  String get cashRecordedProblem => _s("cashRecordedProblem");
  String get cashCollectedLabel => _s("cashCollectedLabel");
  String get cashOutstandingLabel => _s("cashOutstandingLabel");
  String get cashProblemOpsNote => _s("cashProblemOpsNote");
  String get cashProblemTitle => _s("cashProblemTitle");
  String get cashProblemRefused => _s("cashProblemRefused");
  String get cashProblemPartial => _s("cashProblemPartial");
  String get cashProblemWrong => _s("cashProblemWrong");
  String get cashPartialLabel => _s("cashPartialLabel");
  String get cashNoteLabel => _s("cashNoteLabel");
  String get cashNoteRequired => _s("cashNoteRequired");
  String get cashPartialInvalid => _s("cashPartialInvalid");
  String get cashProblemSend => _s("cashProblemSend");
  String get cashRecordedSnack => _s("cashRecordedSnack");
  String get appealTitle => _s("appealTitle");
  String get appealIntro => _s("appealIntro");
  String get appealReasonTitle => _s("appealReasonTitle");
  String get appealReasonHint => _s("appealReasonHint");
  String get appealReasonTooShort => _s("appealReasonTooShort");
  String appealWindowNote(String hours) => _s("appealWindowNote").replaceAll('{hours}', hours);
  String get appealSend => _s("appealSend");
  String get appealSent => _s("appealSent");
  String get appealUnderReview => _s("appealUnderReview");
  String get appealUpheld => _s("appealUpheld");
  String get appealOverturned => _s("appealOverturned");
  String appealDecidedOn(String when) => _s("appealDecidedOn").replaceAll('{when}', when);
  String appealWindowClosed(String hours) => _s("appealWindowClosed").replaceAll('{hours}', hours);
  String get appealAlreadyUsed => _s("appealAlreadyUsed");
  String get appealNotResolved => _s("appealNotResolved");
  String get appealNoComplaint => _s("appealNoComplaint");
  String get appealContactSupport => _s("appealContactSupport");
  String get appealSupportBody => _s("appealSupportBody");
  String get cashToCollect => _s("cashToCollect");
  String collectCashShort(String amount) => _s("collectCashShort").replaceAll('{amount}', amount);
  String get cashCodHint => _s("cashCodHint");
  String get yourEarnings => _s("yourEarnings");
  String get platformCommission => _s("platformCommission");
  String get cargoPhotosTitle => _s("cargoPhotosTitle");
  String cargoPhotosCount(String count, String max) => _s("cargoPhotosCount").replaceAll('{count}', count).replaceAll('{max}', max);
  String get cargoPhotosHint => _s("cargoPhotosHint");
  String get cargoPhotosRecommended => _s("cargoPhotosRecommended");
  String get requestsTitle => _s("requestsTitle");
  String get requestNew => _s("requestNew");
  String get netEarnings => _s("netEarnings");
  String get fareDetails => _s("fareDetails");
  String get tripTotal => _s("tripTotal");
  String get acceptMove => _s("acceptMove");
  String get requestDetails => _s("requestDetails");
  String get requestTaken => _s("requestTaken");
  String get requestGone => _s("requestGone");
  String get acceptFailed => _s("acceptFailed");
  String get enableRequestsFirst => _s("enableRequestsFirst");
  String get sortNearest => _s("sortNearest");
  String get sortHighest => _s("sortHighest");
  String get sortNewest => _s("sortNewest");
  String get sortPickupTime => _s("sortPickupTime");
  String get sortLabel => _s("sortLabel");
  String pickupDistance(String distance) => _s("pickupDistance").replaceAll('{distance}', distance);
  String lastRefresh(String when) => _s("lastRefresh").replaceAll('{when}', when);
  String walletAvailableNow(String amount) => _s("walletAvailableNow").replaceAll('{amount}', amount);
  String get groupMyData => _s("groupMyData");
  String get groupVehicleDocs => _s("groupVehicleDocs");
  String get groupEarnings => _s("groupEarnings");
  String get groupWorkPrefs => _s("groupWorkPrefs");
  String get workAreasTitle => _s("workAreasTitle");
  String get workAreasHint => _s("workAreasHint");
  String get workAreasAll => _s("workAreasAll");
  String get workAreasAllHint => _s("workAreasAllHint");
  String get workAreasEmpty => _s("workAreasEmpty");
  String get workAreasSaved => _s("workAreasSaved");
  String workAreasCount(String count) => _s("workAreasCount").replaceAll('{count}', count);
  String get groupAppSettings => _s("groupAppSettings");
  String get groupHelpSupport => _s("groupHelpSupport");
  String get groupPolicies => _s("groupPolicies");
  String get groupSession => _s("groupSession");
  String get accountVerified => _s("accountVerified");
  String get accountUnderReview => _s("accountUnderReview");
  String get accountNeedsUpdate => _s("accountNeedsUpdate");
  String get accountDocsRejected => _s("accountDocsRejected");
  String get accountState => _s("accountState");
  String get vehicleData => _s("vehicleData");
  String get plateNumber => _s("plateNumber");
  String get vehicleMissing => _s("vehicleMissing");
  String get plateMissing => _s("plateMissing");
  String get earningsHistory => _s("earningsHistory");
  String get commissionDueRow => _s("commissionDueRow");
  String get payoutRequestsRow => _s("payoutRequestsRow");
  String get helpCenter => _s("helpCenter");
  String get complaintsRow => _s("complaintsRow");
  String get contactSupport => _s("contactSupport");
  String get termsRow => _s("termsRow");
  String get privacyRow => _s("privacyRow");
  String get cancelPolicyRow => _s("cancelPolicyRow");
  String get aboutRow => _s("aboutRow");
  String aboutBody(String version) => _s("aboutBody").replaceAll('{version}', version);
  String get problemCustomerSilent => _s("problemCustomerSilent");
  String get problemReceiverMissing => _s("problemReceiverMissing");
  String get problemWrongAddress => _s("problemWrongAddress");
  String get problemLoading => _s("problemLoading");
  String get problemDelivery => _s("problemDelivery");
  String get problemPayment => _s("problemPayment");
  String get problemDamaged => _s("problemDamaged");
  String get problemOther => _s("problemOther");
  String get moveDetailsTitle => _s("moveDetailsTitle");
  String get scheduledAtLabel => _s("scheduledAtLabel");
  String get compensationRow => _s("compensationRow");
  String get walletWithdrawable => _s("walletWithdrawable");
  String get walletTotalBalance => _s("walletTotalBalance");
  String get walletPendingWithdrawals => _s("walletPendingWithdrawals");
  String get walletCommissionDue => _s("walletCommissionDue");
  String get walletCashSection => _s("walletCashSection");
  String get walletCashCollected => _s("walletCashCollected");
  String get walletCashNote => _s("walletCashNote");
  String get walletSettleCommission => _s("walletSettleCommission");
  String get walletHideAmounts => _s("walletHideAmounts");
  String get walletShowAmounts => _s("walletShowAmounts");
  String get payoutChannelLabel => _s("payoutChannelLabel");
  String get payoutSummaryAmount => _s("payoutSummaryAmount");
  String get payoutFees => _s("payoutFees");
  String get payoutMinLabel => _s("payoutMinLabel");
  String get payoutInvalidWallet => _s("payoutInvalidWallet");
  String get payoutInvalidInstapay => _s("payoutInvalidInstapay");
  String get payoutInvalidBank => _s("payoutInvalidBank");
  String get payoutFailedTry => _s("payoutFailedTry");
  String get statementTab => _s("statementTab");
  String get earningsTab => _s("earningsTab");
  String get commissionSettleTitle => _s("commissionSettleTitle");
  String get commissionSettleBody => _s("commissionSettleBody");
  String get commissionAmount => _s("commissionAmount");
  String get commissionMethod => _s("commissionMethod");
  String get commissionSent => _s("commissionSent");
  String get commissionCash => _s("commissionCash");
  String get commissionTransfer => _s("commissionTransfer");
  String get payoutStateRejected => _s("payoutStateRejected");
  String payoutOpenRequest(String amount) => _s("payoutOpenRequest").replaceAll('{amount}', amount);
  String entryCount(String count) => _s("entryCount").replaceAll('{count}', count);
  String platformCommissionShort(String amount) => _s("platformCommissionShort").replaceAll('{amount}', amount);
  String get payoutNoFee => _s("payoutNoFee");
  String get opsTitle => _s("opsTitle");
  String get opsNavKyc => _s("opsNavKyc");
  String get opsNavDisputes => _s("opsNavDisputes");
  String get opsNavReturns => _s("opsNavReturns");
  String get opsSearchKyc => _s("opsSearchKyc");
  String get opsSearchDisputes => _s("opsSearchDisputes");
  String get opsSearchReturns => _s("opsSearchReturns");
  String get opsFilterAll => _s("opsFilterAll");
  String get opsFilterPending => _s("opsFilterPending");
  String get opsFilterApproved => _s("opsFilterApproved");
  String get opsFilterRejected => _s("opsFilterRejected");
  String get opsFilterOpen => _s("opsFilterOpen");
  String get opsFilterResolved => _s("opsFilterResolved");
  String get opsFilterMine => _s("opsFilterMine");
  String get opsFilterUnassigned => _s("opsFilterUnassigned");
  String get opsFilterWaiting => _s("opsFilterWaiting");
  String get opsFilterReturned => _s("opsFilterReturned");
  String get opsSortOldest => _s("opsSortOldest");
  String get opsSortNewest => _s("opsSortNewest");
  String get opsKycTitle => _s("opsKycTitle");
  String opsPendingCount(String count) => _s("opsPendingCount").replaceAll('{count}', count);
  String get opsEmptyKyc => _s("opsEmptyKyc");
  String get opsEmptySearch => _s("opsEmptySearch");
  String get opsEmptySearchBody => _s("opsEmptySearchBody");
  String get opsColDriver => _s("opsColDriver");
  String get opsColPhone => _s("opsColPhone");
  String get opsColAction => _s("opsColAction");
  String get opsColMove => _s("opsColMove");
  String get opsColCustomer => _s("opsColCustomer");
  String get opsColDate => _s("opsColDate");
  String get opsColReturnDest => _s("opsColReturnDest");
  String get opsColCancelled => _s("opsColCancelled");
  String get opsOutstanding => _s("opsOutstanding");
  String get opsColCompensation => _s("opsColCompensation");
  String get opsReviewRequest => _s("opsReviewRequest");
  String get opsSectionDriver => _s("opsSectionDriver");
  String get opsSectionVehicle => _s("opsSectionVehicle");
  String get opsPaperMissing => _s("opsPaperMissing");
  String get opsApproveDriver => _s("opsApproveDriver");
  String opsApproveConfirmBody(String name) => _s("opsApproveConfirmBody").replaceAll('{name}', name);
  String get opsReasonBlurry => _s("opsReasonBlurry");
  String get opsReasonExpired => _s("opsReasonExpired");
  String get opsReasonMismatch => _s("opsReasonMismatch");
  String get opsReasonIncomplete => _s("opsReasonIncomplete");
  String get opsReasonPlate => _s("opsReasonPlate");
  String get opsReloadDoc => _s("opsReloadDoc");
  String opsSubmittedAt(String when) => _s("opsSubmittedAt").replaceAll('{when}', when);
  String get opsSubmittedLabel => _s("opsSubmittedLabel");
  String get opsDisputesTitle => _s("opsDisputesTitle");
  String opsOpenCount(String count) => _s("opsOpenCount").replaceAll('{count}', count);
  String get opsEmptyDisputes => _s("opsEmptyDisputes");
  String get opsComplaintKind => _s("opsComplaintKind");
  String get opsMoveValue => _s("opsMoveValue");
  String opsEvidenceCount(String count) => _s("opsEvidenceCount").replaceAll('{count}', count);
  String get opsReviewComplaint => _s("opsReviewComplaint");
  String get opsPickCase => _s("opsPickCase");
  String opsComplaintReviewTitle(String ref) => _s("opsComplaintReviewTitle").replaceAll('{ref}', ref);
  String opsSettlementLine(String amount, String to) => _s("opsSettlementLine").replaceAll('{amount}', amount).replaceAll('{to}', to);
  String get opsDisputeNoteBothSides => _s("opsDisputeNoteBothSides");
  String get opsPickOutcome => _s("opsPickOutcome");
  String get opsReturnsTitle => _s("opsReturnsTitle");
  String opsReturnCounts(String open, String closed) => _s("opsReturnCounts").replaceAll('{open}', open).replaceAll('{closed}', closed);
  String get opsEmptyReturns => _s("opsEmptyReturns");
  String get opsPickReturn => _s("opsPickReturn");
  String get opsReturnWaiting => _s("opsReturnWaiting");
  String get opsReturnDone => _s("opsReturnDone");
  String get opsReturnDetails => _s("opsReturnDetails");
  String get opsRecordReturn => _s("opsRecordReturn");
  String get opsRecordReturnBody => _s("opsRecordReturnBody");
  String get opsReturnReceiver => _s("opsReturnReceiver");
  String get opsReturnNote => _s("opsReturnNote");
  String get opsReturnRecorded => _s("opsReturnRecorded");
  String opsReturnDetailTitle(String ref) => _s("opsReturnDetailTitle").replaceAll('{ref}', ref);
  String get opsReturnRoute => _s("opsReturnRoute");
  String get opsReturnMoney => _s("opsReturnMoney");
  String get opsCancelCharge => _s("opsCancelCharge");
  String get opsCompensationState => _s("opsCompensationState");
  String get opsPlatformFee => _s("opsPlatformFee");
  String get opsReturnTimeline => _s("opsReturnTimeline");
  String get opsPickedUp => _s("opsPickedUp");
  String get opsCancelledAt => _s("opsCancelledAt");
  String get opsReturnedAt => _s("opsReturnedAt");
  String get opsCompOwed => _s("opsCompOwed");
  String get opsCompCollected => _s("opsCompCollected");
  String get opsCompNotDue => _s("opsCompNotDue");
  String get opsColPlate => _s("opsColPlate");
  String get opsColOutstanding => _s("opsColOutstanding");
  String get galleryShort => _s("galleryShort");
  String get opsNavAppeals => _s("opsNavAppeals");
  String get opsAppealsSearch => _s("opsAppealsSearch");
  String get opsAppealsEmptyTitle => _s("opsAppealsEmptyTitle");
  String get opsAppealsEmptyBody => _s("opsAppealsEmptyBody");
  String get opsAppealsLoadMore => _s("opsAppealsLoadMore");
  String opsAppealsShownOf(String shown, String total) => _s("opsAppealsShownOf").replaceAll('{shown}', shown).replaceAll('{total}', total);
  String get opsAppealsOpenTab => _s("opsAppealsOpenTab");
  String get opsAppealsDecidedTab => _s("opsAppealsDecidedTab");
  String get opsAppealsAllTab => _s("opsAppealsAllTab");
  String get opsAppealReasonLabel => _s("opsAppealReasonLabel");
  String get opsAppealOriginalLabel => _s("opsAppealOriginalLabel");
  String get opsAppealAppellant => _s("opsAppealAppellant");
  String get opsAppealUphold => _s("opsAppealUphold");
  String get opsAppealOverturn => _s("opsAppealOverturn");
  String get opsAppealNoteLabel => _s("opsAppealNoteLabel");
  String get opsAppealNoteHint => _s("opsAppealNoteHint");
  String get opsAppealSettlementLabel => _s("opsAppealSettlementLabel");
  String get opsAppealSettlementHint => _s("opsAppealSettlementHint");
  String get opsAppealSubmit => _s("opsAppealSubmit");
  String get opsAppealDecided => _s("opsAppealDecided");
  String get opsAppealSelfReview => _s("opsAppealSelfReview");
  String get opsAppealNoteRequired => _s("opsAppealNoteRequired");
  String get opsAppealSettlementBad => _s("opsAppealSettlementBad");
  String get driverPrefsTitle => _s("driverPrefsTitle");
  String get driverPrefsIntro => _s("driverPrefsIntro");
  String get driverPrefsNav => _s("driverPrefsNav");
  String get driverPrefsNavSystem => _s("driverPrefsNavSystem");
  String get driverPrefsNavGoogle => _s("driverPrefsNavGoogle");
  String get driverPrefsNavWaze => _s("driverPrefsNavWaze");
  String get driverPrefsNavApple => _s("driverPrefsNavApple");
  String get driverPrefsSound => _s("driverPrefsSound");
  String get driverPrefsSoundDefault => _s("driverPrefsSoundDefault");
  String get driverPrefsSoundBell => _s("driverPrefsSoundBell");
  String get driverPrefsSoundShort => _s("driverPrefsSoundShort");
  String get driverPrefsSoundSilent => _s("driverPrefsSoundSilent");
  String get driverPrefsLocalNote => _s("driverPrefsLocalNote");
  String get driverPrefsRow => _s("driverPrefsRow");
  String get opsAppealOverturnNote => _s("opsAppealOverturnNote");
  String opsShownOf(String shown, String total) => _s("opsShownOf").replaceAll('{shown}', shown).replaceAll('{total}', total);
  String get opsLoadMore => _s("opsLoadMore");
  String opsRequestsCount(String n) => _s("opsRequestsCount").replaceAll('{n}', n);
  String get opsPageSize => _s("opsPageSize");
  String get moveProblem => _s("moveProblem");
  String get disputeFollowUp => _s("disputeFollowUp");
  String get helpIntro => _s("helpIntro");
  String get helpSearchHint => _s("helpSearchHint");
  String get helpNoResults => _s("helpNoResults");
  String get helpContactSupport => _s("helpContactSupport");
  String get helpStillNeed => _s("helpStillNeed");
  String get helpTeamCanHelp => _s("helpTeamCanHelp");
  String get helpQuickMoves => _s("helpQuickMoves");
  String get helpQuickComplaints => _s("helpQuickComplaints");
  String get helpReadCancellation => _s("helpReadCancellation");
  String get helpGoToAccount => _s("helpGoToAccount");
  String get helpCatBooking => _s("helpCatBooking");
  String get helpCatPricing => _s("helpCatPricing");
  String get helpCatCancellation => _s("helpCatCancellation");
  String get helpCatDelivery => _s("helpCatDelivery");
  String get helpCatAccount => _s("helpCatAccount");
  String get contactTitle => _s("contactTitle");
  String get contactIntro => _s("contactIntro");
  String contactAbout(String ref) => _s("contactAbout").replaceAll('{ref}', ref);
  String get contactComplaintTitle => _s("contactComplaintTitle");
  String get contactComplaintBody => _s("contactComplaintBody");
  String get contactOpenComplaints => _s("contactOpenComplaints");
  String get contactHelpTitle => _s("contactHelpTitle");
  String get contactHelpBody => _s("contactHelpBody");
  String get contactOpenHelp => _s("contactOpenHelp");
  String get contactNumberTitle => _s("contactNumberTitle");
  String get contactNumberBody => _s("contactNumberBody");
  String get contactOpenAccount => _s("contactOpenAccount");
  String get contactEmailTitle => _s("contactEmailTitle");
  String get contactHoursTitle => _s("contactHoursTitle");
  String get entryPayoutWithdrawal => _s("entryPayoutWithdrawal");
  String get walletStatementNote => _s("walletStatementNote");
  String get statementWalletSection => _s("statementWalletSection");
  String get statementWalletNote => _s("statementWalletNote");
  String get statementWalletTotal => _s("statementWalletTotal");
  String get statementCashSection => _s("statementCashSection");
  String get statementCashNote => _s("statementCashNote");
  String get statementCashNet => _s("statementCashNet");
  String get disputeSuccessRefHint => _s("disputeSuccessRefHint");
  String get kycWelcomeTitle => _s("kycWelcomeTitle");
  String get kycWelcomeBody => _s("kycWelcomeBody");
  String get kycReadyToSend => _s("kycReadyToSend");
  String get kycOpenCamera => _s("kycOpenCamera");
  String get kycFromGallery => _s("kycFromGallery");
  String get kycReviewPhoto => _s("kycReviewPhoto");
  String get kycViewPhoto => _s("kycViewPhoto");
  String get kycReplacePhoto => _s("kycReplacePhoto");
  String get kycDeletePhoto => _s("kycDeletePhoto");
  String get kycCaptureHint => _s("kycCaptureHint");
  String get kycPurpose => _s("kycPurpose");
  String get kycBarIncomplete => _s("kycBarIncomplete");
  String get kycFrameGuide => _s("kycFrameGuide");
  String get kycReflectionGuide => _s("kycReflectionGuide");
  String get preflightReady => _s("preflightReady");
  String get podPhotosRule => _s("podPhotosRule");
  String get podPhotoTipsTitle => _s("podPhotoTipsTitle");
  String get podPhotoTip1 => _s("podPhotoTip1");
  String get podPhotoTip2 => _s("podPhotoTip2");
  String get podPhotoTip3 => _s("podPhotoTip3");
  String get podContinueToSignature => _s("podContinueToSignature");
  String get podReviewTitle => _s("podReviewTitle");
  String get podCheckCode => _s("podCheckCode");
  String get podCheckPhotos => _s("podCheckPhotos");
  String get podCheckSignature => _s("podCheckSignature");
  String get podCheckCash => _s("podCheckCash");
  String get podReviewPhotos => _s("podReviewPhotos");
  String get podCashDueTitle => _s("podCashDueTitle");
  String get podCashDueBody => _s("podCashDueBody");
  String get podCashYes => _s("podCashYes");
  String get podCashNotYet => _s("podCashNotYet");
  String get podCashDone => _s("podCashDone");
  String get podCashRequired => _s("podCashRequired");
  String get podFinalConfirmTitle => _s("podFinalConfirmTitle");
  String get podFinalConfirmBody => _s("podFinalConfirmBody");
  String get podFinalConfirmReview => _s("podFinalConfirmReview");
  String get podSignHere => _s("podSignHere");
  String get podUndo => _s("podUndo");
  String get podHandOver => _s("podHandOver");
  String get recipientTitle => _s("recipientTitle");
  String recipientGreeting(String name) => _s("recipientGreeting").replaceAll('{name}', name);
  String get recipientBody => _s("recipientBody");
  String get recipientMeaning => _s("recipientMeaning");
  String get recipientPay => _s("recipientPay");
  String get recipientConfirm => _s("recipientConfirm");
  String get recipientBack => _s("recipientBack");
  String get podSignatureRetake => _s("podSignatureRetake");
  String get podSignatureRecorded => _s("podSignatureRecorded");
  String get podReturnPhone => _s("podReturnPhone");
  String get podSuccessTitle => _s("podSuccessTitle");
  String get podSuccessPending => _s("podSuccessPending");
  String get podSuccessCash => _s("podSuccessCash");
  String get podSuccessEarnings => _s("podSuccessEarnings");
  String get podSuccessCommission => _s("podSuccessCommission");
  String get podSuccessNearby => _s("podSuccessNearby");
  String get podSuccessDetails => _s("podSuccessDetails");
  String get podSuccessRef => _s("podSuccessRef");
  String get podSuccessNoEarnings => _s("podSuccessNoEarnings");
  String get complaintsTitle => _s("complaintsTitle");
  String get complaintsEmptyTitle => _s("complaintsEmptyTitle");
  String get complaintsEmptyBody => _s("complaintsEmptyBody");
  String get complaintOpen => _s("complaintOpen");
  String get complaintResolved => _s("complaintResolved");
  String complaintRaisedOn(String date) => _s("complaintRaisedOn").replaceAll('{date}', date);
  String complaintOutcome(String outcome) => _s("complaintOutcome").replaceAll('{outcome}', outcome);
  String get complaintOutcomeShipper => _s("complaintOutcomeShipper");
  String get complaintOutcomeDriver => _s("complaintOutcomeDriver");
  String get complaintOutcomeSplit => _s("complaintOutcomeSplit");
  String get complaintOutcomeNone => _s("complaintOutcomeNone");
  String get phoneChangeCurrent => _s("phoneChangeCurrent");
  String get phoneChangeKeep => _s("phoneChangeKeep");
  String get phoneChangeSendCode => _s("phoneChangeSendCode");
  String get phoneChangeVerifyTitle => _s("phoneChangeVerifyTitle");
  String get phoneChangeSentTo => _s("phoneChangeSentTo");
  String get phoneChangeChangeNumber => _s("phoneChangeChangeNumber");
  String get phoneChangeSame => _s("phoneChangeSame");
  String get phoneChangeSuccess => _s("phoneChangeSuccess");
  String get phoneChangeKept => _s("phoneChangeKept");
  String get opsCaseReference => _s("opsCaseReference");
  String get opsDriverReference => _s("opsDriverReference");
  String get opsDecisionTitle => _s("opsDecisionTitle");
  String get opsNoPapers => _s("opsNoPapers");
  String opsMissingPapers(String papers) => _s("opsMissingPapers").replaceAll('{papers}', papers);
  String get opsApproveBlocked => _s("opsApproveBlocked");
  String opsApproveBlockedCount(String count) => _s("opsApproveBlockedCount").replaceAll('{count}', count);
  String get opsCaseRoute => _s("opsCaseRoute");
  String get opsCaseMoveState => _s("opsCaseMoveState");
  String get opsEvidenceDriverSide => _s("opsEvidenceDriverSide");
  String get opsEvidenceCustomerSide => _s("opsEvidenceCustomerSide");
  String get opsEvidenceTitle => _s("opsEvidenceTitle");
  String get opsEvidenceBefore => _s("opsEvidenceBefore");
  String get opsEvidenceAfter => _s("opsEvidenceAfter");
  String get opsEvidenceSignature => _s("opsEvidenceSignature");
  String get opsEvidenceCodeOk => _s("opsEvidenceCodeOk");
  String get opsEvidenceCodeMissing => _s("opsEvidenceCodeMissing");
  String get opsEvidenceNotCaptured => _s("opsEvidenceNotCaptured");
  String get opsEvidenceNone => _s("opsEvidenceNone");
  String get opsEvidenceCash => _s("opsEvidenceCash");
  String opsCashCollected(String amount) => _s("opsCashCollected").replaceAll('{amount}', amount);
  String opsCashPartial(String amount) => _s("opsCashPartial").replaceAll('{amount}', amount);
  String get opsCashRefused => _s("opsCashRefused");
  String get opsCashWrong => _s("opsCashWrong");
  String get opsTimelineTitle => _s("opsTimelineTitle");
  String get opsTimelineEmpty => _s("opsTimelineEmpty");
  String get evCreated => _s("evCreated");
  String get evAccepted => _s("evAccepted");
  String get evDispatched => _s("evDispatched");
  String get evAtDropoff => _s("evAtDropoff");
  String get evOtp => _s("evOtp");
  String get evDelivered => _s("evDelivered");
  String get evCompleted => _s("evCompleted");
  String get evCancelled => _s("evCancelled");
  String get evDisputeRaised => _s("evDisputeRaised");
  String get evDisputeResolved => _s("evDisputeResolved");
  String get evShipperConfirmed => _s("evShipperConfirmed");
  String get evReturned => _s("evReturned");
  String get opsReturnStateTitle => _s("opsReturnStateTitle");
  String get opsReturnStateHeld => _s("opsReturnStateHeld");
  String get opsReturnStateReturned => _s("opsReturnStateReturned");
  String get opsReturnStateNotPicked => _s("opsReturnStateNotPicked");
  String get opsReturnProof => _s("opsReturnProof");
  String get opsReturnProofMissing => _s("opsReturnProofMissing");
  String get opsReturnBadgeNone => _s("opsReturnBadgeNone");
  String get complaintsSubtitle => _s("complaintsSubtitle");
  String get complaintFilterAll => _s("complaintFilterAll");
  String get complaintFilterOpen => _s("complaintFilterOpen");
  String get complaintFilterResolved => _s("complaintFilterResolved");
  String get complaintFilterAppealed => _s("complaintFilterAppealed");
  String get complaintsEmptyAction => _s("complaintsEmptyAction");
  String complaintAboutMove(String ref) => _s("complaintAboutMove").replaceAll('{ref}', ref);
  String complaintUpdated(String when) => _s("complaintUpdated").replaceAll('{when}', when);
  String get complaintNeedsAction => _s("complaintNeedsAction");
  String get complaintAwaitingDecision => _s("complaintAwaitingDecision");
  String get complaintDetailTitle => _s("complaintDetailTitle");
  String get complaintStatusOpenSummary => _s("complaintStatusOpenSummary");
  String get complaintStatusOpenBody => _s("complaintStatusOpenBody");
  String get complaintTimelineTitle => _s("complaintTimelineTitle");
  String get complaintOriginalTitle => _s("complaintOriginalTitle");
  String get complaintResolutionTitle => _s("complaintResolutionTitle");
  String complaintDecidedOn(String date) => _s("complaintDecidedOn").replaceAll('{date}', date);
  String get complaintCompensationApproved => _s("complaintCompensationApproved");
  String get complaintCompensationPaid => _s("complaintCompensationPaid");
  String get complaintCompensationPending => _s("complaintCompensationPending");
  String get complaintNoCompensation => _s("complaintNoCompensation");
  String get complaintAppealButton => _s("complaintAppealButton");
  String get complaintAppealHint => _s("complaintAppealHint");
  String complaintAppealDeadline(String date) => _s("complaintAppealDeadline").replaceAll('{date}', date);
  String get complaintAppealRaised => _s("complaintAppealRaised");
  String get complaintAppealUpheld => _s("complaintAppealUpheld");
  String get complaintAppealOverturned => _s("complaintAppealOverturned");
  String get complaintStepRaised => _s("complaintStepRaised");
  String get complaintStepOpened => _s("complaintStepOpened");
  String get complaintStepResolved => _s("complaintStepResolved");
  String get complaintStepSettlement => _s("complaintStepSettlement");
  String get complaintStepAppealRaised => _s("complaintStepAppealRaised");
  String get complaintStepAppealDecided => _s("complaintStepAppealDecided");
  String get complaintStepDecisionPending => _s("complaintStepDecisionPending");
  String get complaintStepPending => _s("complaintStepPending");
  String get complaintViewMove => _s("complaintViewMove");
  String get complaintPhotosTitle => _s("complaintPhotosTitle");
  String get bizChoiceTitle => _s("bizChoiceTitle");
  String get bizChoiceIntro => _s("bizChoiceIntro");
  String get bizChoicePersonalTitle => _s("bizChoicePersonalTitle");
  String get bizChoicePersonalBody => _s("bizChoicePersonalBody");
  String get bizChoiceBusinessTitle => _s("bizChoiceBusinessTitle");
  String get bizChoiceBusinessBody => _s("bizChoiceBusinessBody");
  String get bizChoiceContinue => _s("bizChoiceContinue");
  String get bizChoiceHaveAccount => _s("bizChoiceHaveAccount");
  String get bizChoiceDriverLink => _s("bizChoiceDriverLink");
  String get bizOnboardingStep1 => _s("bizOnboardingStep1");
  String get bizOnboardingStep2 => _s("bizOnboardingStep2");
  String get bizOnboardingStep3 => _s("bizOnboardingStep3");
  String get bizOnboardingName => _s("bizOnboardingName");
  String get bizOnboardingPhone => _s("bizOnboardingPhone");
  String get bizOnboardingEmail => _s("bizOnboardingEmail");
  String get bizOnboardingBusinessName => _s("bizOnboardingBusinessName");
  String get bizOnboardingCategory => _s("bizOnboardingCategory");
  String get bizOnboardingGovernorate => _s("bizOnboardingGovernorate");
  String get bizOnboardingArea => _s("bizOnboardingArea");
  String get bizOnboardingAddress => _s("bizOnboardingAddress");
  String get bizOnboardingVolume => _s("bizOnboardingVolume");
  String get bizOnboardingCargo => _s("bizOnboardingCargo");
  String get bizOnboardingBranches => _s("bizOnboardingBranches");
  String get bizOnboardingCreate => _s("bizOnboardingCreate");
  String get bizOnboardingNext => _s("bizOnboardingNext");
  String get bizOnboardingBack => _s("bizOnboardingBack");
  String get bizOnboardingSkip => _s("bizOnboardingSkip");
  String get bizOnboardingFailed => _s("bizOnboardingFailed");
  String get bizCatFurniture => _s("bizCatFurniture");
  String get bizCatAppliances => _s("bizCatAppliances");
  String get bizCatWholesale => _s("bizCatWholesale");
  String get bizCatEcommerce => _s("bizCatEcommerce");
  String get bizCatFactory => _s("bizCatFactory");
  String get bizCatWarehouse => _s("bizCatWarehouse");
  String get bizCatEquipment => _s("bizCatEquipment");
  String get bizCatOther => _s("bizCatOther");
  String get bizVol1to5 => _s("bizVol1to5");
  String get bizVol6to20 => _s("bizVol6to20");
  String get bizVol21to50 => _s("bizVol21to50");
  String get bizVol51to100 => _s("bizVol51to100");
  String get bizVol100plus => _s("bizVol100plus");
  String get bizVolUnknown => _s("bizVolUnknown");
  String get bizNavHome => _s("bizNavHome");
  String get bizNavShipments => _s("bizNavShipments");
  String get bizNavNew => _s("bizNavNew");
  String get bizNavReports => _s("bizNavReports");
  String get bizNavCompany => _s("bizNavCompany");
  String get bizNavBranches => _s("bizNavBranches");
  String get bizNavCustomers => _s("bizNavCustomers");
  String get bizNavTemplates => _s("bizNavTemplates");
  String get bizNavTeam => _s("bizNavTeam");
  String get bizNavSettings => _s("bizNavSettings");
  String get bizNavSupport => _s("bizNavSupport");
  String get bizDashboardTodayShipments => _s("bizDashboardTodayShipments");
  String get bizDashboardInProgress => _s("bizDashboardInProgress");
  String get bizDashboardDelivered => _s("bizDashboardDelivered");
  String get bizDashboardSpent => _s("bizDashboardSpent");
  String get bizDashboardEstimated => _s("bizDashboardEstimated");
  String get bizDashboardNewMove => _s("bizDashboardNewMove");
  String get bizDashboardAllBranches => _s("bizDashboardAllBranches");
  String get bizDashboardQuickNew => _s("bizDashboardQuickNew");
  String get bizDashboardQuickRepeat => _s("bizDashboardQuickRepeat");
  String get bizDashboardQuickAddresses => _s("bizDashboardQuickAddresses");
  String get bizDashboardQuickTemplates => _s("bizDashboardQuickTemplates");
  String get bizDashboardActive => _s("bizDashboardActive");
  String get bizDashboardAttention => _s("bizDashboardAttention");
  String get bizDashboardTotalShipments => _s("bizDashboardTotalShipments");
  String get bizDashboardSpentActual => _s("bizDashboardSpentActual");
  String bizDashboardEstimateLine(String amount) => _s("bizDashboardEstimateLine").replaceAll('{amount}', amount);
  String get bizDashboardSwitch => _s("bizDashboardSwitch");
  String get bizDashboardBranchFilter => _s("bizDashboardBranchFilter");
  String get bizDashboardQuickCustomers => _s("bizDashboardQuickCustomers");
  String get bizDashboardQuickBranches => _s("bizDashboardQuickBranches");
  String get bizShipmentTrack => _s("bizShipmentTrack");
  String get bizShipmentResponsible => _s("bizShipmentResponsible");
  String get bizShipmentReassign => _s("bizShipmentReassign");
  String get bizShipmentReassignPick => _s("bizShipmentReassignPick");
  String get bizShipmentCode => _s("bizShipmentCode");
  String get bizShipmentCodeShow => _s("bizShipmentCodeShow");
  String get bizShipmentCodeHint => _s("bizShipmentCodeHint");
  String get bizShipmentConfirm => _s("bizShipmentConfirm");
  String bizShipmentConfirmedBy(String name) => _s("bizShipmentConfirmedBy").replaceAll('{name}', name);
  String get bizShipmentNeedsReassign => _s("bizShipmentNeedsReassign");
  String get bizShipmentRoute => _s("bizShipmentRoute");
  String get bizShipmentFrom => _s("bizShipmentFrom");
  String get bizShipmentTo => _s("bizShipmentTo");
  String get bizShipmentDriver => _s("bizShipmentDriver");
  String get bizShipmentNoDriver => _s("bizShipmentNoDriver");
  String get bizShipmentPayment => _s("bizShipmentPayment");
  String get bizShipmentPaymentCompany => _s("bizShipmentPaymentCompany");
  String get bizShipmentPaymentRecipient => _s("bizShipmentPaymentRecipient");
  String get bizShipmentDetails => _s("bizShipmentDetails");
  String bizDashboardReassignAlert(String n) => _s("bizDashboardReassignAlert").replaceAll('{n}', n);
  String get bizDashboardReassignAlertOne => _s("bizDashboardReassignAlertOne");
  String get bizDashboardReassignAction => _s("bizDashboardReassignAction");
  String get bizShipmentNoResponsible => _s("bizShipmentNoResponsible");
  String get bizShipmentReference => _s("bizShipmentReference");
  String get bizShipmentOrderRef => _s("bizShipmentOrderRef");
  String get bizAttentionOpen => _s("bizAttentionOpen");
  String get bizDashboardEmptyTitle => _s("bizDashboardEmptyTitle");
  String get bizDashboardEmptyBody => _s("bizDashboardEmptyBody");
  String get bizDashboardEmptyAction => _s("bizDashboardEmptyAction");
  String get bizAttentionDelayed => _s("bizAttentionDelayed");
  String get bizAttentionScheduled => _s("bizAttentionScheduled");
  String get bizAttentionComplaint => _s("bizAttentionComplaint");
  String get bizAttentionInfo => _s("bizAttentionInfo");
  String get bizShipmentsTitle => _s("bizShipmentsTitle");
  String get bizShipmentsSearch => _s("bizShipmentsSearch");
  String get bizShipmentsFilterAll => _s("bizShipmentsFilterAll");
  String get bizShipmentsFilterActive => _s("bizShipmentsFilterActive");
  String get bizShipmentsFilterDone => _s("bizShipmentsFilterDone");
  String get bizShipmentsFilterCancelled => _s("bizShipmentsFilterCancelled");
  String get bizShipmentsEmpty => _s("bizShipmentsEmpty");
  String get bizShipmentsTrack => _s("bizShipmentsTrack");
  String get bizShipmentsRepeat => _s("bizShipmentsRepeat");
  String get bizShipmentsCancel => _s("bizShipmentsCancel");
  String get bizShipmentsCancelReason => _s("bizShipmentsCancelReason");
  String get bizShipmentsOrderRef => _s("bizShipmentsOrderRef");
  String get bizShipmentsBranch => _s("bizShipmentsBranch");
  String get bizShipmentsCost => _s("bizShipmentsCost");
  String get bizShipmentsBy => _s("bizShipmentsBy");
  String get bizShipmentsLoadMore => _s("bizShipmentsLoadMore");
  String get bizWorkspaceTitle => _s("bizWorkspaceTitle");
  String get bizWorkspacePersonal => _s("bizWorkspacePersonal");
  String get bizWorkspaceCreate => _s("bizWorkspaceCreate");
  String get bizWorkspaceSwitchFailed => _s("bizWorkspaceSwitchFailed");
  String get bizInvitationsTitle => _s("bizInvitationsTitle");
  String get bizInvitationAccept => _s("bizInvitationAccept");
  String get bizInvitationReject => _s("bizInvitationReject");
  String get bizRoleOwner => _s("bizRoleOwner");
  String get bizRoleManager => _s("bizRoleManager");
  String get bizRoleUnknown => _s("bizRoleUnknown");
  String get bizCountBranchesZero => _s("bizCountBranchesZero");
  String get bizCountBranchesOne => _s("bizCountBranchesOne");
  String get bizCountBranchesTwo => _s("bizCountBranchesTwo");
  String bizCountBranchesFew(String n) => _s("bizCountBranchesFew").replaceAll('{n}', n);
  String bizCountBranchesMany(String n) => _s("bizCountBranchesMany").replaceAll('{n}', n);
  String get bizCountCustomersZero => _s("bizCountCustomersZero");
  String get bizCountCustomersOne => _s("bizCountCustomersOne");
  String get bizCountCustomersTwo => _s("bizCountCustomersTwo");
  String bizCountCustomersFew(String n) => _s("bizCountCustomersFew").replaceAll('{n}', n);
  String bizCountCustomersMany(String n) => _s("bizCountCustomersMany").replaceAll('{n}', n);
  String get bizCountTemplatesZero => _s("bizCountTemplatesZero");
  String get bizCountTemplatesOne => _s("bizCountTemplatesOne");
  String get bizCountTemplatesTwo => _s("bizCountTemplatesTwo");
  String bizCountTemplatesFew(String n) => _s("bizCountTemplatesFew").replaceAll('{n}', n);
  String bizCountTemplatesMany(String n) => _s("bizCountTemplatesMany").replaceAll('{n}', n);
  String get bizCountMembersZero => _s("bizCountMembersZero");
  String get bizCountMembersOne => _s("bizCountMembersOne");
  String get bizCountMembersTwo => _s("bizCountMembersTwo");
  String bizCountMembersFew(String n) => _s("bizCountMembersFew").replaceAll('{n}', n);
  String bizCountMembersMany(String n) => _s("bizCountMembersMany").replaceAll('{n}', n);
  String get bizCountShipmentsZero => _s("bizCountShipmentsZero");
  String get bizCountShipmentsOne => _s("bizCountShipmentsOne");
  String get bizCountShipmentsTwo => _s("bizCountShipmentsTwo");
  String bizCountShipmentsFew(String n) => _s("bizCountShipmentsFew").replaceAll('{n}', n);
  String bizCountShipmentsMany(String n) => _s("bizCountShipmentsMany").replaceAll('{n}', n);
  String get bizMonth1 => _s("bizMonth1");
  String get bizMonth2 => _s("bizMonth2");
  String get bizMonth3 => _s("bizMonth3");
  String get bizMonth4 => _s("bizMonth4");
  String get bizMonth5 => _s("bizMonth5");
  String get bizMonth6 => _s("bizMonth6");
  String get bizMonth7 => _s("bizMonth7");
  String get bizMonth8 => _s("bizMonth8");
  String get bizMonth9 => _s("bizMonth9");
  String get bizMonth10 => _s("bizMonth10");
  String get bizMonth11 => _s("bizMonth11");
  String get bizMonth12 => _s("bizMonth12");
  String get bizTimeAm => _s("bizTimeAm");
  String get bizTimePm => _s("bizTimePm");
  String get bizRoleDispatcher => _s("bizRoleDispatcher");
  String get bizRoleAccountant => _s("bizRoleAccountant");
  String get bizRetry => _s("bizRetry");
  String get bizSave => _s("bizSave");
  String get bizCancel => _s("bizCancel");
  String get bizAdd => _s("bizAdd");
  String get bizClose => _s("bizClose");
  String get bizLoading => _s("bizLoading");
  String get bizNoPermission => _s("bizNoPermission");
  String get bizStatusQuoted => _s("bizStatusQuoted");
  String get bizStatusRequested => _s("bizStatusRequested");
  String get bizStatusAssigned => _s("bizStatusAssigned");
  String get bizStatusEnRoute => _s("bizStatusEnRoute");
  String get bizStatusAtPickup => _s("bizStatusAtPickup");
  String get bizStatusLoaded => _s("bizStatusLoaded");
  String get bizStatusInTransit => _s("bizStatusInTransit");
  String get bizStatusAtDropoff => _s("bizStatusAtDropoff");
  String get bizStatusDelivered => _s("bizStatusDelivered");
  String get bizStatusCompleted => _s("bizStatusCompleted");
  String get bizStatusCancelled => _s("bizStatusCancelled");
  String get bizStatusExpired => _s("bizStatusExpired");
  String get bizStatusDisputed => _s("bizStatusDisputed");
  String get bizCostHidden => _s("bizCostHidden");
  String get bizNewTitle => _s("bizNewTitle");
  String get bizNewStepOne => _s("bizNewStepOne");
  String get bizNewStepTwo => _s("bizNewStepTwo");
  String get bizNewStepThree => _s("bizNewStepThree");
  String bizNewStepLabel(String n) => _s("bizNewStepLabel").replaceAll('{n}', n);
  String get bizNewStepOneName => _s("bizNewStepOneName");
  String get bizNewStepTwoName => _s("bizNewStepTwoName");
  String get bizNewStepThreeName => _s("bizNewStepThreeName");
  String get bizNewChange => _s("bizNewChange");
  String get bizNewChooseBranch => _s("bizNewChooseBranch");
  String get bizNewChooseCustomer => _s("bizNewChooseCustomer");
  String get bizNewNewCustomer => _s("bizNewNewCustomer");
  String get bizNewSearchCustomer => _s("bizNewSearchCustomer");
  String get bizNewNoMatch => _s("bizNewNoMatch");
  String get bizNewSelectedCustomer => _s("bizNewSelectedCustomer");
  String get bizNewContact => _s("bizNewContact");
  String get bizNewPickup => _s("bizNewPickup");
  String get bizNewNoBranches => _s("bizNewNoBranches");
  String get bizNewPickBranch => _s("bizNewPickBranch");
  String get bizNewSavedCustomers => _s("bizNewSavedCustomers");
  String get bizNewDelivery => _s("bizNewDelivery");
  String get bizNewReceiverName => _s("bizNewReceiverName");
  String get bizNewReceiverPhone => _s("bizNewReceiverPhone");
  String get bizNewAddress => _s("bizNewAddress");
  String get bizNewArea => _s("bizNewArea");
  String get bizNewReceiverRequired => _s("bizNewReceiverRequired");
  String get bizNewAreaRequired => _s("bizNewAreaRequired");
  String get bizNewSaveCustomer => _s("bizNewSaveCustomer");
  String get bizNewOrderInfo => _s("bizNewOrderInfo");
  String get bizNewDriverNote => _s("bizNewDriverNote");
  String get bizNewInternalNote => _s("bizNewInternalNote");
  String get bizNewCargo => _s("bizNewCargo");
  String get bizNewCustomCargo => _s("bizNewCustomCargo");
  String bizNewPieces(String count) => _s("bizNewPieces").replaceAll('{count}', count);
  String get bizNewLoadingHelp => _s("bizNewLoadingHelp");
  String get bizNewPrice => _s("bizNewPrice");
  String get bizNewQuote => _s("bizNewQuote");
  String get bizNewKm => _s("bizNewKm");
  String get bizNewOverflow => _s("bizNewOverflow");
  String get bizNewPayment => _s("bizNewPayment");
  String get bizNewPayCompany => _s("bizNewPayCompany");
  String get bizNewPayRecipient => _s("bizNewPayRecipient");
  String get bizNewConfirm => _s("bizNewConfirm");
  String get bizCargoBoxes => _s("bizCargoBoxes");
  String get bizLoadFailed => _s("bizLoadFailed");
  String get bizLoadFailedBody => _s("bizLoadFailedBody");
  String get bizShipmentsFindingDriver => _s("bizShipmentsFindingDriver");
  String get bizCompanyTitle => _s("bizCompanyTitle");
  String get bizCompanyManage => _s("bizCompanyManage");
  String get bizCompanyFinance => _s("bizCompanyFinance");
  String get bizCompanySettings => _s("bizCompanySettings");
  String get bizCompanyData => _s("bizCompanyData");
  String get bizCompanyExpenses => _s("bizCompanyExpenses");
  String get bizCompanyReceipts => _s("bizCompanyReceipts");
  String get bizCompanyNotifications => _s("bizCompanyNotifications");
  String get bizCompanyLanguage => _s("bizCompanyLanguage");
  String get bizCompanyHelp => _s("bizCompanyHelp");
  String get bizCompanyComplaints => _s("bizCompanyComplaints");
  String get bizCompanyVerification => _s("bizCompanyVerification");
  String get bizCompanyVerified => _s("bizCompanyVerified");
  String get bizCompanyBasic => _s("bizCompanyBasic");
  String get bizBranchAdd => _s("bizBranchAdd");
  String get bizBranchPreferred => _s("bizBranchPreferred");
  String get bizBranchArchived => _s("bizBranchArchived");
  String get bizBranchSetPreferred => _s("bizBranchSetPreferred");
  String get bizBranchArchive => _s("bizBranchArchive");
  String get bizBranchKindStore => _s("bizBranchKindStore");
  String get bizBranchKindWarehouse => _s("bizBranchKindWarehouse");
  String get bizBranchMain => _s("bizBranchMain");
  String get bizBranchMainHint => _s("bizBranchMainHint");
  String get bizBranchesIntro => _s("bizBranchesIntro");
  String get bizCustomersIntro => _s("bizCustomersIntro");
  String get bizTemplatesIntro => _s("bizTemplatesIntro");
  String get bizTeamIntro => _s("bizTeamIntro");
  String bizTemplatePieces(String n) => _s("bizTemplatePieces").replaceAll('{n}', n);
  String get bizCustomerAdd => _s("bizCustomerAdd");
  String get bizTemplateAdd => _s("bizTemplateAdd");
  String get bizCustomerSearch => _s("bizCustomerSearch");
  String get bizBranchEdit => _s("bizBranchEdit");
  String get bizBranchActions => _s("bizBranchActions");
  String get bizTemplateArchiveConfirm => _s("bizTemplateArchiveConfirm");
  String get bizCommonEdit => _s("bizCommonEdit");
  String get bizCustomerEmpty => _s("bizCustomerEmpty");
  String get bizTemplateEmpty => _s("bizTemplateEmpty");
  String get bizTeamInvite => _s("bizTeamInvite");
  String get bizTeamChangeRole => _s("bizTeamChangeRole");
  String get bizYou => _s("bizYou");
  String get bizInvitationRevoke => _s("bizInvitationRevoke");
  String get bizMemberSuspended => _s("bizMemberSuspended");
  String get bizMemberRemoved => _s("bizMemberRemoved");
  String get bizTeamEmptyInvites => _s("bizTeamEmptyInvites");
  String get bizReportsTitle => _s("bizReportsTitle");
  String get bizReportsPeriodToday => _s("bizReportsPeriodToday");
  String get bizReportsPeriod7 => _s("bizReportsPeriod7");
  String get bizReportsPeriodMonth => _s("bizReportsPeriodMonth");
  String get bizReportsPeriodLastMonth => _s("bizReportsPeriodLastMonth");
  String get bizReportsCompletedCost => _s("bizReportsCompletedCost");
  String get bizReportsCount => _s("bizReportsCount");
  String get bizReportsCompleted => _s("bizReportsCompleted");
  String get bizReportsActive => _s("bizReportsActive");
  String get bizReportsCancelled => _s("bizReportsCancelled");
  String bizReportsBreakdown(String total, String completed, String active, String cancelled) => _s("bizReportsBreakdown").replaceAll('{total}', total).replaceAll('{completed}', completed).replaceAll('{active}', active).replaceAll('{cancelled}', cancelled);
  String bizReportsBreakdownWithOther(String total, String completed, String active, String cancelled, String other) => _s("bizReportsBreakdownWithOther").replaceAll('{total}', total).replaceAll('{completed}', completed).replaceAll('{active}', active).replaceAll('{cancelled}', cancelled).replaceAll('{other}', other);
  String get bizReportsAverage => _s("bizReportsAverage");
  String get bizReportsCompletion => _s("bizReportsCompletion");
  String get bizReportsCompletionNote => _s("bizReportsCompletionNote");
  String get bizReportsByBranch => _s("bizReportsByBranch");
  String get bizReportsTrend => _s("bizReportsTrend");
  String get bizReportsNoData => _s("bizReportsNoData");
  String get bizReportsExport => _s("bizReportsExport");
  String get bizReportsHidden => _s("bizReportsHidden");
  String get bizOnboardingMainBranch => _s("bizOnboardingMainBranch");
  String wrongAppTitle(String app) => _s("wrongAppTitle").replaceAll('{app}', app);
  String wrongAppBody(String app) => _s("wrongAppBody").replaceAll('{app}', app);
  String get opsNavBusiness => _s("opsNavBusiness");
  String get opsBusinessSearch => _s("opsBusinessSearch");
  String opsBusinessCount(String n) => _s("opsBusinessCount").replaceAll('{n}', n);
  String get opsBusinessEmpty => _s("opsBusinessEmpty");
  String get opsBusinessIntro => _s("opsBusinessIntro");
  String get opsBusinessSuspend => _s("opsBusinessSuspend");
  String get opsBusinessRestore => _s("opsBusinessRestore");
  String get opsBusinessReason => _s("opsBusinessReason");
  String get opsBusinessRestoreBody => _s("opsBusinessRestoreBody");
  String get opsBusinessActive => _s("opsBusinessActive");
  String get opsBusinessSuspended => _s("opsBusinessSuspended");
  String get bizShipmentCodeVerified => _s("bizShipmentCodeVerified");
  String get bizDashboardOpenReports => _s("bizDashboardOpenReports");
  String get bizHomeTodaySummary => _s("bizHomeTodaySummary");
  String get bizHomeSpentToday => _s("bizHomeSpentToday");
  String get bizHomeEstimatedActive => _s("bizHomeEstimatedActive");
  String get bizAttentionReviewComplaint => _s("bizAttentionReviewComplaint");
  String get bizAttentionFollowDelay => _s("bizAttentionFollowDelay");
  String get bizAttentionAssign => _s("bizAttentionAssign");
  String get bizAttentionAnswer => _s("bizAttentionAnswer");
  String get bizAttentionViewShipment => _s("bizAttentionViewShipment");
  String get bizAttentionReassign => _s("bizAttentionReassign");
  String get bizEmptyAddCustomer => _s("bizEmptyAddCustomer");
  String get bizEmptyCreateTemplate => _s("bizEmptyCreateTemplate");
  String get bizShipmentsPeriodAll => _s("bizShipmentsPeriodAll");
  String get bizShipmentsPeriodToday => _s("bizShipmentsPeriodToday");
  String get bizShipmentsPeriodWeek => _s("bizShipmentsPeriodWeek");
  String get bizShipmentViewDetails => _s("bizShipmentViewDetails");
  String get bizShipmentViewCancelReason => _s("bizShipmentViewCancelReason");
  String get bizShipmentRepeat => _s("bizShipmentRepeat");
  String get bizShipmentCancelReasonLabel => _s("bizShipmentCancelReasonLabel");
  String get bizNewSchedule => _s("bizNewSchedule");
  String get bizNewScheduleAsap => _s("bizNewScheduleAsap");
  String get bizNewPickDate => _s("bizNewPickDate");
  String get bizNewPickTime => _s("bizNewPickTime");
  String get bizNewSummary => _s("bizNewSummary");
  String get bizNewBreakdown => _s("bizNewBreakdown");
  String get bizNewSubtotal => _s("bizNewSubtotal");
  String get bizNewTotal => _s("bizNewTotal");
  String get bizNewCargoSummary => _s("bizNewCargoSummary");
  String get bizNewQuoteExpired => _s("bizNewQuoteExpired");
  String get bizNewReprice => _s("bizNewReprice");
  String get bizReportsEmptyTitle => _s("bizReportsEmptyTitle");
  String get bizReportsEmptyBody => _s("bizReportsEmptyBody");
  String get bizReportsWiderPeriod => _s("bizReportsWiderPeriod");
  String bizReportsCompletionCount(String completed, String total) => _s("bizReportsCompletionCount").replaceAll('{completed}', completed).replaceAll('{total}', total);
  String get bizReportsByStatus => _s("bizReportsByStatus");
  String get bizReportsBranchNote => _s("bizReportsBranchNote");
  String get bizCountPiecesZero => _s("bizCountPiecesZero");
  String get bizCountPiecesOne => _s("bizCountPiecesOne");
  String get bizCountPiecesTwo => _s("bizCountPiecesTwo");
  String bizCountPiecesFew(String n) => _s("bizCountPiecesFew").replaceAll('{n}', n);
  String bizCountPiecesMany(String n) => _s("bizCountPiecesMany").replaceAll('{n}', n);
  String get bizTeamRemoveBlocked => _s("bizTeamRemoveBlocked");
  String get bizNewPiecesLabel => _s("bizNewPiecesLabel");
  String get bizTeamRemove => _s("bizTeamRemove");
  String bizTeamRemoveConfirm(String name) => _s("bizTeamRemoveConfirm").replaceAll('{name}', name);
  String get bizBranchBookFrom => _s("bizBranchBookFrom");
  String get bizTemplateUse => _s("bizTemplateUse");
  String get bizTemplateCopy => _s("bizTemplateCopy");
  String get bizCustomerBook => _s("bizCustomerBook");
  String get bizTemplateActions => _s("bizTemplateActions");
  String get opsBusinessDetails => _s("opsBusinessDetails");
  String get opsBusinessRegistered => _s("opsBusinessRegistered");
  String get opsBusinessTotal => _s("opsBusinessTotal");
  String get opsBusinessActiveCount => _s("opsBusinessActiveCount");
  String get opsBusinessSuspendedCount => _s("opsBusinessSuspendedCount");
  String get opsBusinessNew => _s("opsBusinessNew");
  String get opsBusinessAll => _s("opsBusinessAll");
  String get opsBusinessStatus => _s("opsBusinessStatus");
  String get opsBusinessCategory => _s("opsBusinessCategory");
  String get opsBusinessActions => _s("opsBusinessActions");
  String get opsBusinessCompany => _s("opsBusinessCompany");
  String get opsBusinessOwner => _s("opsBusinessOwner");
  String get opsBusinessTeam => _s("opsBusinessTeam");
  String get opsBusinessShipments => _s("opsBusinessShipments");
  String get bizBranchSetMain => _s("bizBranchSetMain");
  String get bizBranchMainSet => _s("bizBranchMainSet");
  String get bizNewLoadTitle => _s("bizNewLoadTitle");
  String get bizNewWeight => _s("bizNewWeight");
  String get bizNewVolume => _s("bizNewVolume");
  String get bizNewLoadHint => _s("bizNewLoadHint");
  String get authDriverBody => _s("authDriverBody");
  String get authDriverBadge => _s("authDriverBadge");
  String bizShipmentReassignConfirm(String name) => _s("bizShipmentReassignConfirm").replaceAll('{name}', name);
  String bizShipmentReassigned(String name) => _s("bizShipmentReassigned").replaceAll('{name}', name);
  String get bizShipmentDeliveryPanel => _s("bizShipmentDeliveryPanel");
  String get bizShipmentDeliveredAt => _s("bizShipmentDeliveredAt");
  String get bizShipmentVerification => _s("bizShipmentVerification");
  String get bizShipmentVerifyPending => _s("bizShipmentVerifyPending");
  String get bizShipmentVerifyDone => _s("bizShipmentVerifyDone");
  String get bizShipmentIssueOpen => _s("bizShipmentIssueOpen");
  String get bizShipmentReportIssue => _s("bizShipmentReportIssue");
  String get bizShipmentIssueReason => _s("bizShipmentIssueReason");
  String get bizShipmentIssueSent => _s("bizShipmentIssueSent");
  String get bizShipmentIssueLate => _s("bizShipmentIssueLate");
  String get driverOffersTitle => _s("driverOffersTitle");
  String get driverOffersEmptyTitle => _s("driverOffersEmptyTitle");
  String get bizShipmentsFilters => _s("bizShipmentsFilters");
  String bizShipmentsFiltersCount(String n) => _s("bizShipmentsFiltersCount").replaceAll('{n}', n);
  String get bizShipmentsPeriod => _s("bizShipmentsPeriod");
  String get bizApplyFilters => _s("bizApplyFilters");
  String get driverNew => _s("driverNew");
  String get reviewCargo => _s("reviewCargo");
  String get reviewAddresses => _s("reviewAddresses");
  String get reviewTime => _s("reviewTime");
  String get reviewVehicle => _s("reviewVehicle");
  String get reviewPrice => _s("reviewPrice");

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
      "proofUnavailable": "الصور مش متاحة دلوقتي، جرّب تفتح إثبات التسليم",
      "proofSignatureOnFile": "فيه توقيع المستلم محفوظ",
      "trackCompletedAt": "تم التسليم في {when}",
      "deliveryCodeTitle": "كود التسليم",
      "deliveryCodeHint": "متديش الكود للسواق غير لما تستلم حاجتك.",
      "includesLoading": "شامل مساعد تحميل",
      "dayAfterTomorrow": "بعد بكرة",
      "slotExpired": "المعاد ده فات، اختار معاد تاني",
      "swapEnds": "اعكس الاتجاه",
      "pickupDetailsTitle": "تفاصيل التحميل",
      "dropoffDetailsTitle": "تفاصيل التسليم",
      "floorLabel": "الدور",
      "floorGround": "أرضي",
      "floorNumber": "الدور {n}",
      "elevatorQuestion": "فيه أسانسير مناسب للحمولة؟",
      "mapApproximate": "الخريطة تقريبية: بتحط مركز المنطقة، مش العنوان بالظبط",
      "furnitureTable": "ترابيزة",
      "furnitureChair": "كرسي",
      "furnitureDesk": "مكتب",
      "applianceFridge": "تلاجة",
      "applianceWasher": "غسالة",
      "applianceOven": "بوتاجاز",
      "applianceAc": "تكييف",
      "applianceTv": "شاشة",
      "itemsSelectedTitle": "الحاجات اللي هتنقلها",
      "addAnotherItem": "ضيف حاجة تانية",
      "addToLoad": "إضافة للحمولة",
      "saveEdits": "حفظ التعديلات",
      "dimensionsToggle": "إضافة المقاسات",
      "dimensionsHint": "لو القطعة كبيرة أو مقاسها غير معتاد، ضيف المقاسات علشان نختار العربية الصح",
      "loadingHelpFee": "100 ج.م",
      "hintAddItem": "ضيف حاجة واحدة على الأقل",
      "hintPickupAddress": "اكتب عنوان التحميل والتسليم",
      "hintChooseTime": "اختار الميعاد اللي يناسبك",
      "stepCounterCompact": "{step} من {total}",
      "bookingStepItems": "الحمولة",
      "bookingStepAddresses": "العناوين",
      "bookingStepSchedule": "الموعد",
      "bookingStepPrice": "السعر",
      "actionToAddresses": "متابعة للعناوين",
      "actionPickTime": "اختار الميعاد",
      "actionSeePrice": "اعرف السعر",
      "appName": "موڤزي",
      "appTagline": "نقل بضائعك داخل مصر",
      "roleShipper": "عميل",
      "roleDriver": "سواق",
      "continueLabel": "التالي",
      "back": "رجوع",
      "capturePreviewTitle": "الصورة اللي صورتها",
      "captureUse": "استخدم الصورة",
      "captureRetake": "صوّر تاني",
      "captureDeniedTitle": "الكاميرا مقفولة للتطبيق",
      "captureDeniedBody": "من إعدادات الموبايل: التطبيقات / MOVZI / الأذونات / الكاميرا / السماح. بعدها ارجع للتطبيق وصوّر تاني.",
      "captureNoCameraTitle": "مفيش كاميرا متاحة",
      "captureNoCameraBody": "الموبايل مش لاقي كاميرا. اختار الصورة من المعرض بدل الكاميرا.",
      "captureFailedTitle": "الصورة ما اتسجلتش",
      "captureFailedBody": "جرّب تاني. لو المشكلة فضلت، اقفل التطبيق وافتحه وجرّب صورة تانية.",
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
      "devCodeNotice": "كود الدخول التجريبي: {code}",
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
      "stepOf": "خطوة {step} من {total}",
      "stepWhat": "هتنقل إيه؟",
      "stepWhere": "العناوين",
      "stepWhen": "تحب ننقل إمتى؟",
      "stepPrice": "العربية والسعر",
      "stepConfirm": "تأكيد الحجز",
      "whatTitle": "هتنقل إيه؟",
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
      "photosTitle": "صور الحاجة (اختياري)",
      "photosSubtitle": "صورة واضحة لأكبر قطعة تكفي",
      "addPhoto": "صوّر",
      "photosCount": "{count} من 4",
      "needsLoadingHelp": "محتاج مساعد في التحميل؟",
      "needsLoadingHelpHint": "يحضر عامل مع السواق مقابل 100 جنيه إضافية",
      "stairsLabel": "عدد الأدوار",
      "stairsHint": "اكتب 0 للدور الأرضي، وتُضاف 40 جنيهًا لكل دور بعد الأول. العدد من غير أسانسير.",
      "whereTitle": "العناوين",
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
      "whenSubtitle": "يقدر السواق يتحرك فور قبول النقلة أو في الموعد المحدد",
      "whenNow": "دلوقتي",
      "whenNowHint": "هنبدأ ندوّر على سواق فورًا.",
      "whenScheduled": "اختار ميعاد",
      "whenRow": "الميعاد",
      "whenScheduledHint": "حدّد يوم ووقت التحميل.",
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
      "whyThisVehicleBody": "حجم البضاعة نحو {volume} متر مكعب ووزنها {weight} كجم، وسعة {vehicle} تصل إلى {capacity} متر مكعب بحمولة {payload} كجم",
      "changeVehicle": "غيّر السيارة",
      "vehicleCapacity": "حتى {payload} كجم و{volume} متر مكعب",
      "stageRequested": "تم الطلب",
      "stageComingToPickup": "السواق في طريقه للتحميل",
      "stageOnTheWay": "في الطريق",
      "stageDelivered": "تم التسليم",
      "stageReceived": "تم الاستلام",
      "stageRequestedShort": "الطلب",
      "stageComingToPickupShort": "التحميل",
      "stageOnTheWayShort": "في الطريق",
      "stageDeliveredShort": "التسليم",
      "stageReceivedShort": "الاستلام",
      "stageAwaitingReceipt": "في انتظار تأكيد الاستلام",
      "stageClosedUnconfirmed": "النقلة اتقفلت من غير تأكيد العميل",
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
      "commissionLabel": "عمولة موڤزي",
      "driverPayoutLabel": "صافي أرباحك",
      "alternativesTitle": "سيارات أخرى",
      "quoteExpiresIn": "السعر ثابت لمدة {time}",
      "quoteExpired": "السعر خلص، اطلب سعر جديد",
      "refreshQuote": "احسب السعر تاني",
      "getPrice": "احسب التكلفة",
      "returnLegAvailable": "فيه نقلة رجوع متاحة",
      "returnLegNote": "توجد سيارة عائدة في نفس الاتجاه، تقدر تطلب نقلة رجوع بسعر أقل",
      "confirmTitle": "تأكيد الحجز",
      "paymentMethod": "طريقة الدفع",
      "payCash": "كاش عند التسليم",
      "payCashHint": "ادفع للسواق عند التسليم",
      "payOnline": "الدفع الإلكتروني",
      "payOnlineHint": "الدفع بالبطاقة غير متاح دلوقتي",
      "payOnlineUnavailable": "اختار الدفع كاش عند التسليم",
      "receiverName": "اسم المستلم",
      "senderTitle": "صاحب الشحنة — بترجع له",
      "receiverTitle": "مين هيستلم النقلة؟",
      "receiverPhone": "موبايل المستلم",
      "notesLabel": "ملاحظات للسواق",
      "notesHint": "رمز البوابة، أي مدخل، قابل للكسر، اتصل قبل ما توصل",
      "summaryTitle": "الملخص",
      "detailsUnavailable": "تعذر تحميل التفاصيل",
      "staleSummary": "ده آخر سعر مؤكد · آخر تحديث {when}",
      "summaryEmpty": "لسه محددتش",
      "confirmBooking": "أكد الحجز",
      "quoteExpiredNotice": "صلاحية السعر انتهت. حدّث السعر قبل الحجز.",
      "quotePriceChanged": "السعر اتحدّث من {was} لـ {now} ج.م. راجع السعر الجديد قبل التأكيد",
      "bookingSuccess": "اتحجزت",
      "bookingSuccessBody": "نعرض نقلتك على السواقين القريبين، وتقدر تتابع موقع السواق بعد القبول",
      "viewTracking": "تابع النقلة",
      "trackingTitle": "تتبّع النقلة",
      "statusTimeline": "المراحل",
      "statusDraft": "مسودة",
      "statusQuoted": "تم تحديد السعر",
      "statusRequested": "بندوّر على سواق قريب",
      "statusAssigned": "السواق قبل النقلة",
      "statusEnRoutePickup": "السواق في طريقه للتحميل",
      "statusAtPickup": "السواق عند التحميل",
      "statusLoaded": "تم التحميل",
      "statusInTransit": "في الطريق للتسليم",
      "statusAtDropoff": "السواق وصل لمكان التسليم",
      "statusDelivered": "السواق سجّل التسليم",
      "statusCompleted": "النقلة اكتملت",
      "statusCancelled": "ملغية",
      "statusExpired": "ملقيناش سواق قريب",
      "statusDisputed": "تحت المراجعة",
      "driverLabel": "السواق",
      "callDriver": "اتصل بالسواق",
      "jobOtpTitle": "كود الاستلام",
      "jobOtpBody": "يستخدم السواق كود الاستلام لتأكيد التسليم",
      "cancelCardTitle": "النقلة اتلغت {when}",
      "cancelFeeLabel": "رسوم الإلغاء",
      "cancelPaidLabel": "المدفوع",
      "cancelRefundLabel": "المسترجع",
      "cancelNothingPaid": "مفيش مبلغ مدفوع، الدفع كان كاش عند التسليم",
      "statusDriverRecorded": "السواق سجّل التسليم",
      "statusDriverRecordedBody": "راجع صور التسليم.",
      "cancelReturnLabel": "حالة البضاعة",
      "cancelReturnOpen": "رجعت مع السواق لعنوان التحميل",
      "cancelReturnDone": "وصلت لعنوان التحميل",
      "rebookedFrom": "جاي من نقلة {ref}",
      "rebookAction": "احجز نقلة تانية",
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
      "cancelJobBody": "الإلغاء مجاني قبل وصول السواق للتحميل، وبتدفع 10% بعد وصوله، والسعر كامل بعد التحميل.",
      "cancelReasonLabel": "سبب الإلغاء",
      "keepJob": "سيب النقلة زي ما هي",
      "cancelConfirm": "أكّد الإلغاء",
      "requestedAt": "طلبت النقلة {when}",
      "trackPositionOld": "الموقع ده قديم، حدّثه",
      "lastSyncAt": "آخر اتصال بالسيرفر {when}",
      "trackLastUpdate": "آخر تحديث للنقلة {when}",
      "awaitingDriver": "بندوّر على سواق قريب",
      "awaitingDriverBody": "نعرض طلبك على السواقين القريبين",
      "noTrackYet": "موقع السواق مش متاح حاليًا",
      "trackAwaitingDriver": "هنعرض موقع السواق هنا أول ما يقبل النقلة",
      "pickupLabelShort": "التحميل",
      "dropoffLabelShort": "التسليم",
      "otpShareHint": "شارك كود الاستلام مع السواق بعد استلام البضاعة فقط",
      "otpFallback": "لو المستلم مش قادر يديك الكود، كلّم الدعم وهما يقدرروا يأكدوا الاستلام بدلًا منه.",
      "deliveryConfirmHeader": "تأكيد الاستلام",
      "deliveryPhotosCount": "{count} صور",
      "deliveryVerifiedBadge": "تم التحقق بكود التسليم",
      "deliveryDestinationLabel": "مكان التسليم",
      "deliveryTimeLabel": "وقت التسليم",
      "deliveryTotalLabel": "إجمالي النقلة",
      "paymentStatusLabel": "حالة الدفع",
      "paymentStatusPaid": "مدفوع",
      "paymentStatusNotRecorded": "لسه ما اتسجّلش",
      "paymentStatusCollected": "اتحصّل",
      "paymentStatusPartial": "اتحصّل {paid} من {due}",
      "moveRefLabel": "نقلة",
      "copyReference": "نسخ رقم النقلة",
      "referenceCopied": "رقم النقلة اتنسخ",
      "confirmReceiptPrimary": "تأكيد الاستلام",
      "confirmReceiptDialogTitle": "تأكيد استلام النقلة",
      "confirmReceiptDialogBody": "اتأكد إن كل حاجتك وصلت كاملة وسليمة قبل ما تأكد الاستلام.",
      "confirmReceiptFailed": "مش قادرين نسجّل التأكيد دلوقتي، جرّب تاني.",
      "reviewAgain": "راجع تاني",
      "rateAction": "قيّم السواق",
      "receiptConfirmedTitle": "تم تأكيد الاستلام",
      "receiptConfirmedBody": "شكرًا إنك أكّدت إن حاجتك وصلت.",
      "deliveryConfirmBody": "راجع الصور وأكّد الاستلام",
      "deliveryConfirmState": "السواق سجّل التسليم",
      "confirmReceipt": "أكّد الاستلام",
      "reportProblem": "بلّغ عن مشكلة",
      "proofPhotos": "صور التسليم",
      "deliveredAt": "تم التسليم {when}",
      "rateDriver": "قيّم السواق",
      "ratingHeader": "قيّم تجربتك",
      "ratingSkip": "تخطي",
      "ratingFeedback1": "تجربة سيئة جدًا",
      "ratingFeedback2": "محتاجين نتحسن",
      "ratingFeedback3": "تجربة متوسطة",
      "ratingFeedback4": "تجربة كويسة",
      "ratingFeedback5": "تجربة ممتازة",
      "ratingTagsPositiveQ": "إيه أكتر حاجة عجبتك؟",
      "ratingTagsNeutralQ": "إيه اللي ممكن نحسّنه؟",
      "ratingTagsNegativeQ": "إيه اللي ضايقك؟",
      "tagEasyContact": "التواصل كان سهل",
      "tagPunctuality": "الالتزام بالميعاد",
      "tagManner": "التعامل",
      "tagCare": "الحفاظ على الحاجة",
      "tagPrice": "السعر",
      "tagCommunication": "التواصل",
      "tagBookingEase": "سهولة الحجز",
      "tagLateDriver": "السواق اتأخر",
      "tagDamaged": "الحاجة اتضررت",
      "tagBadManner": "التعامل كان سيئ",
      "tagPriceIssue": "مشكلة في السعر",
      "tagContactIssue": "صعوبة التواصل",
      "tagOtherIssue": "مشكلة تانية",
      "ratingSupportTitle": "فيه مشكلة محتاجة حل؟",
      "ratingTitle": "النقلة كانت عاملة إيه؟",
      "ratingSubtitle": "يساعدنا تقييمك في تحسين الخدمة",
      "ratingCommentHint": "تحب تضيف تعليق؟",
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
      "historyTitle": "نقلاتي",
      "historyEmpty": "مفيش نقلات حتى الآن",
      "historyEmptyBody": "احجز أول نقلة لمتابعة تفاصيلها هنا",
      "filterAll": "الكل",
      "filterActive": "جارية",
      "filterCompleted": "مكتملة",
      "filterCancelled": "ملغية",
      "jobNumber": "نقلة {id}",
      "repeatJob": "تكرار الحجز",
      "onboardingTitle": "اشتغل مع موڤزي",
      "onboardingSubtitle": "أرسل 5 صور وبيانات السيارة للمراجعة",
      "kycTitle": "تفعيل حساب السواق",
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
      "podOtpBody": "اطلب من المستلم كود الاستلام اللي ظاهر في تطبيقه.",
      "podOtpHint": "4 أرقام",
      "podOtpVerify": "اتأكد من كود الاستلام",
      "podOtpWrong": "الكود مش صحيح، راجعه وجرّب تاني",
      "podOtpOk": "تم التحقق من كود التسليم",
      "podPhotosTitle": "صوّر الحاجة بعد التسليم",
      "podPhotosBody": "خد صور واضحة للحاجة ومكان التسليم.",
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
      "trackFailed": "مقدرناش نحدّث موقع السواق",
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
      "navJobs": "نقلاتي",
      "navActive": "نقلتي",
      "navOffers": "الطلبات",
      "moveNow": "هتنقل إيه النهارده؟",
      "paymentHistory": "سجل المدفوعات",
      "paymentHistoryHint": "قيمة كل نقلة مكتملة وطريقة الدفع",
      "routeHint": "مكان التحميل والتسليم",
      "mapMissing": "موقع النقلة غير متاح دلوقتي",
      "mapUnavailable": "الخريطة مش متاحة دلوقتي",
      "mapUnavailableBody": "عنوان التحميل والتسليم تحت. جرّب تاني لما الشبكة ترجع.",
      "mapRetry": "جرّب تاني",
      "complaintAwaitingInfoTitle": "مستنيين ردك",
      "complaintAwaitingInfoBody": "محتاجين منك معلومات زيادة.",
      "complaintAddInfoAction": "ابعت المعلومات المطلوبة",
      "complaintInfoFieldLabel": "اكتب اللي اتطلب منك",
      "complaintInfoAddPhoto": "ضيف صورة",
      "complaintInfoSend": "ابعت المعلومات",
      "complaintInfoSent": "استلمنا ردك وهنكمل مراجعة الشكوى.",
      "complaintInfoSendFailed": "الرد ماتبعتش. جرّب تاني.",
      "opsCaseMoveRef": "النقلة {ref}",
      "opsCaseAssignedTo": "مسندة لـ",
      "opsCaseUnassigned": "غير مسندة",
      "opsCaseInfoRequested": "معلومات إضافية مطلوبة",
      "opsCaseWaitingOnCustomer": "الحالة مستنية رد العميل.",
      "opsCaseRequestInfo": "طلب معلومات إضافية",
      "opsCaseRequestInfoHint": "اكتب اللي محتاجه من العميل، هيوصله في التطبيق.",
      "opsCaseRequestInfoSend": "ابعت الطلب",
      "opsCaseRequestInfoSent": "الطلب اتبعت للعميل.",
      "opsCaseTakeCase": "خد الحالة",
      "opsCaseReleaseCase": "سيبها للفريق",
      "cashEarnings": "صافي الأجر نقدًا",
      "pendingEarnings": "أجر قيد التسوية",
      "noPayments": "بعد أول نقلة هتلاقي تفاصيل الدفع هنا",
      "otherCharge": "رسوم أخرى",
      "loginCodeError": "راجع كود الدخول المكوّن من 6 أرقام أو اطلب كود جديد",
      "unreachable": "مقدرناش نوصل لموڤزي",
      "notVerified": "لسه ما اتأكدش",
      "photoAddHint": "صوّر البضاعة بوضوح قبل حفظ الحالة",
      "tripCount": "عدد النقلات",
      "reloadMap": "حمّل الخريطة تاني",
      "lowRatingHint": "اكتب تفاصيل المشكلة لمساعدة فريقنا في مراجعة النقلة",
      "shipperSpentLabel": "إجمالي المدفوعات",
      "shipperSpentHint": "النقلات المكتملة بس",
      "shipperExpected": "قيمة النقلات الجارية",
      "shipperCompletedMoves": "نقلات مكتملة",
      "payCashShort": "كاش",
      "payOnlineShort": "أونلاين",
      "deliveryDisputedState": "انت بلّغت عن مشكلة",
      "deliveryDisputedBody": "النقلة مش هتقفل غير لما الشكوى تتحل",
      "cancelFeeBody": "رسوم الإلغاء {amount}. بعد التأكيد مش هتقدر ترجع في الإلغاء.",
      "driverCancelledTitle": "النقلة اتلغت",
      "driverCancelledBody": "العميل لغى النقلة بعد التحميل. تعويضك {amount}.",
      "cancelReasonRequired": "اكتب سبب الإلغاء الأول، السايق هيقراه",
      "driverCancelledReturn": "البضاعة بترجع لعنوان التحميل: {address}، والتعويض بيغطي النقلة دي.",
      "driverCancelledReturnNoAddress": "البضاعة بترجع لعنوان التحميل اللي استلمتها منه، والتعويض بيغطي النقلة دي.",
      "shipperCancelledPaidTitle": "اتلغت ودفعت {amount}",
      "shipperCancelledPaidBody": "التعويض ده راح للسواق عن النقلة اللي اتحمّلت. البضاعة بترجع لعنوان التحميل، والتعويض بيغطي نقلة الرجوع.",
      "shipperCancelledReasonLabel": "السبب اللي كتبته",
      "trackCancelledNoMap": "النقلة اتلغت، ومفيش موقع بيتحدّث بعد كده",
      "trackExpiredNoMap": "مفيش سواق على النقلة، فمفيش موقع",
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
      "liveMovesZero": "مفيش نقلات شغالة دلوقتي",
      "liveMovesOne": "عندك نقلة شغالة دلوقتي",
      "liveMovesTwo": "عندك نقلتين شغالين دلوقتي",
      "liveMovesFew": "عندك {count} نقلات شغالين دلوقتي",
      "liveMovesMany": "عندك {count} نقلة شغالة دلوقتي",
      "liveMovesOther": "عندك {count} نقلة شغالة دلوقتي",
      "waitingMovesZero": "مفيش طلبات بتدوّر على سواق",
      "waitingMovesOne": "فيه طلب واحد لسه بيدوّر على سواق",
      "waitingMovesTwo": "فيه طلبين لسه بيدوّرين على سواق",
      "waitingMovesFew": "فيه {count} طلبات لسه بيدوّرين على سواق",
      "waitingMovesMany": "فيه {count} طلب لسه بيدوّرين على سواق",
      "waitingMovesOther": "فيه {count} طلب لسه بيدوّرين على سواق",
      "conditionNeedTwo": "صورتين على الأقل عشان الحالة تتحفظ",
      "conditionPhotoRule": "{count} من 4 صور",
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
      "kycReviewNote": "مستنداتك بيشوفها فريق موڤزي بس، للتحقق منك قبل ما تستلم نقلات.",
      "itemLine": "{category} • {count}",
      "piecesOne": "قطعة واحدة",
      "piecesTwo": "قطعتين",
      "piecesCount": "{count} قطع",
      "iamReceiver": "أنا المستلم",
      "iamReceiverHint": "هيستلم البضاعة على نفس الرقم اللي بتحجز منه.",
      "receiverElseHint": "اكتب اسم ورقم اللي هيستلم البضاعة.",
      "cancelPolicyTitle": "سياسة الإلغاء",
      "cancelPolicyBody": "الإلغاء مجاني قبل وصول السواق للتحميل، وبتدفع 10% بعد وصوله، والسعر كامل بعد التحميل.",
      "confirmBookingAmount": "تأكيد الحجز — {amount}",
      "aboutPct": "{pct} تقريبًا",
      "refresh": "حدّث",
      "mapRouteDescription": "خريطة المسار من {from} إلى {to}",
      "itemRemoved": "شيلنا القطعة",
      "photoRemoved": "شيلنا الصورة",
      "undo": "تراجع",
      "statusAssignedToMe": "النقلة معاك",
      "disputeSheetTitle": "بلّغ عن مشكلة",
      "disputeSubtitle": "قولنا إيه اللي حصل عشان نقدر نساعدك.",
      "disputeCategoryLabel": "نوع المشكلة",
      "disputeCategoryRequired": "اختار نوع المشكلة الأول",
      "disputeCatDamaged": "حاجة اتكسرت أو اتخدشت",
      "disputeCatMissing": "حاجة ناقصة",
      "disputeCatNotDelivered": "الحاجة موصلتش",
      "disputeCatAmount": "مشكلة في المبلغ",
      "disputeCatDriver": "مشكلة مع السواق",
      "disputeCatOther": "مشكلة تانية",
      "disputeDetailsLabel": "تفاصيل المشكلة",
      "disputeDetailsHint": "احكيلنا إيه اللي حصل بالتفصيل...",
      "disputePhotosTitle": "ضيف صور توضح المشكلة",
      "disputePhotosHelp": "الصور بتساعدنا نفهم المشكلة بشكل أسرع.",
      "disputeSuccessTitle": "استلمنا بلاغك",
      "disputeSuccessBody": "تقدر تتابع حالة البلاغ من الشكاوى.",
      "disputeFollowUpAction": "متابعة البلاغ",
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
      "opsOutcomeShipper": "قبول الشكوى",
      "opsOutcomeShipperHint": "التعويض بيتحول للعميل، والفلوس بتخرج من محفظة موقزي.",
      "opsOutcomeDriver": "رفض الشكوى",
      "opsOutcomeDriverHint": "مفيش تعويض، والسواق مستحقاته زي ما هي.",
      "opsOutcomeSplit": "تقسيم المسؤولية",
      "opsOutcomeSplitHint": "التعويض بيتقسم: المبلغ اللي هتحدده للعميل، والباقي على موقزي.",
      "opsOutcomeNone": "إغلاق دون تعويض",
      "opsOutcomeNoneHint": "الشكوى بتتقفل من غير أي حركة فلوس، والعميل بيقرا السبب.",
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
      "preflightTitle": "اتأكد من دول الأول",
      "preflightCondition": "صور حالة البضاعة",
      "preflightLocation": "الموقع",
      "preflightCode": "كود الاستلام",
      "preflightOk": "الموقع متاح",
      "preflightMissing": "محتاج تضيف صور",
      "preflightChecking": "بنتأكد…",
      "preflightCodeHint": "هتجيبه من المستلم",
      "openLocationSettings": "افتح إعدادات الموقع",
      "podReceiverFallback": "المستلم",
      "podAgreement": "{name}، توقيعك معناه إن النقلة وصلت ومطابقة للوصف اللي اتحجز.",
      "podCashToDriver": "وبتسلّم السواق {amount} كاش قبل ما تمشي.",
      "podProblem": "بلّغ عن مشكلة",
      "podProblemTitle": "المستلم مش راضي يستلم أو يمضي",
      "podProblemBody": "التسليم مش بيتقفل من غير توقيع. كلّم صاحب الشحنة، وهو اللي بيقرر يعمل إيه.",
      "podProblemNoNumber": "مفيش رقم لصاحب الشحنة على النقلة دي.",
      "podSignFirst": "وقّع في المربع الأول، وبعدها أكّد التسليم.",
      "myPayments": "مدفوعاتي",
      "walletBalanceAround": "الرصيد قبلها {before} · بعدها {after}",
      "payoutStateRequested": "تم استلام طلب السحب",
      "payoutStateProcessing": "جاري التحويل",
      "payoutStatePaid": "تم التحويل",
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
      "payoutStateFailed": "تعذر التحويل",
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
      "receiptConfirmBody": "التأكيد بيقفل النقلة. لو فيه حاجة ناقصة أو تالفة، قولنا الأول من «بلّغ عن مشكلة».",
      "receiptConfirmYes": "أيوه، استلمتها كاملة",
      "feedOfflineTitle": "مش بنعرض عليك طلبات دلوقتي",
      "photosUploadFailed": "اترفع {done} من {total} صور. جرّب رفع الباقي قبل ما تأكّد.",
      "photoUploaded": "الصور مرفوعة",
      "otpSendFailed": "مقدرناش نبعت الكود. جرّب تاني.",
      "savedAddresses": "عناوين محفوظة",
      "addressSaveTitle": "تحفظ العناوين دي؟",
      "addressSaveBody": "هيظهروا كاختصارات في الحجز الجاي. إحنا مش بنحفظ عنوان من غير ما نسألك.",
      "addressSaveYes": "احفظهم",
      "addressSaveNo": "مش دلوقتي",
      "addressUseSaved": "استخدم العنوان المحفوظ {address}",
      "languageSwitchLabel": "تغيير اللغة",
      "authWelcomeTitle": "أهلاً بيك في موڤزي",
      "authMobileLabel": "رقم الموبايل",
      "authMobileHint": "010 1234 5678",
      "authContinue": "ابعت كود التحقق",
      "authOtpTitle": "أكّد رقمك",
      "authOtpSentTo": "بعتنالك كود من {count} أرقام على",
      "authEditNumber": "تغيير الرقم",
      "authResendIn": "تقدر تطلب كود جديد بعد {clock}",
      "authResendNow": "إعادة الإرسال",
      "authResent": "بعتنالك كود جديد",
      "authErrPhoneInvalid": "اكتب رقم موبايل صحيح",
      "authErrPhoneShort": "رقم الموبايل ناقص",
      "authErrCodeWrong": "الكود مش صحيح، جرّب تاني",
      "authErrCodeExpired": "صلاحية الكود انتهت، اطلب كود جديد",
      "authErrNetwork": "مش قادرين نتصل دلوقتي، اتأكد من الإنترنت وجرّب تاني",
      "authErrTooMany": "حاولت كذا مرة، استنى شوية وجرّب تاني",
      "authOtpBoxesLabel": "خانة الكود، {count} أرقام",
      "authTermsPrefix": "بمتابعتك، إنت موافق على ",
      "authTerms": "شروط الاستخدام",
      "authAnd": " و",
      "authPrivacy": "سياسة الخصوصية",
      "demoWaking": "جاري الاتصال…",
      "demoSlow": "السيرفر مش رد في الوقت. جرّب تاني بعد شوية",
      "demoFailed": "مقدرناش ندخل بالحساب التجريبي. جرّب تاني",
      "pickupUnavailable": "عنوان التحميل غير متاح",
      "dropoffUnavailable": "عنوان التسليم غير متاح",
      "movesTitle": "نقلاتي",
      "activeMovesTitle": "نقلاتك الجارية",
      "searchNoResultsTitle": "ملقيناش نقلات",
      "searchNoResultsBody": "جرّب رقم نقلة أو عنوان مختلف",
      "clearFilters": "مسح البحث والفلاتر",
      "movesEmptyTitle": "لسه معندكش نقلات",
      "movesEmptyBody": "احجز أول نقلة واعرف تكلفتها قبل ما تأكّد",
      "dateFilterTitle": "اختار الفترة",
      "dateFilterApply": "تطبيق",
      "dateFilterReset": "مسح",
      "newMoveShort": "نقلة جديدة",
      "reviewDelivery": "راجع التسليم",
      "myAccountTitle": "حسابي",
      "accountGroup": "الحساب",
      "personalData": "البيانات الشخصية",
      "editData": "تعديل البيانات",
      "preferencesGroup": "التفضيلات",
      "notifications": "الإشعارات",
      "notificationsBody": "إشعارات النقلة بتوصلك هنا في التطبيق",
      "paymentGroup": "الدفع",
      "helpGroup": "المساعدة والدعم",
      "aboutGroup": "عن موڤزي",
      "aboutApp": "عن التطبيق",
      "logoutConfirmBody": "متأكد إنك عايز تخرج من حسابك؟",
      "languageSheetTitle": "اختار اللغة",
      "paymentsHistoryRow": "سجل المدفوعات",
      "availabilityAvailableTitle": "متاح لاستقبال الطلبات",
      "availabilityAvailableBody": "هنعرضلك الطلبات المتاحة في منطقتك",
      "availabilityPausedTitle": "استقبال الطلبات متوقف",
      "availabilityPausedBody": "فعّل الاستقبال علشان تبدأ تستقبل طلبات",
      "requestsAvailability": "استقبال الطلبات",
      "requestsEnabled": "مفعّل",
      "requestsDisabled": "متوقف",
      "driverGreetingTitle": "أهلاً يا {name}",
      "driverGreetingPlain": "أهلاً بيك",
      "driverHomeTitle": "الرئيسية",
      "dailySummaryTitle": "ملخص النهارده",
      "dailyEarnings": "أرباح النهارده",
      "dailyMoves": "نقلات مكتملة",
      "dailyCash": "كاش حصّلته",
      "homeReadyTitle": "جاهز لنقلة جديدة؟",
      "homeReadyBody": "شوف الطلبات المتاحة واختار اللي يناسبك",
      "homeReadyAction": "شوف الطلبات",
      "homeNoRequests": "مفيش طلبات متاحة دلوقتي",
      "homeNoRequestsBody": "هنحدّث الطلبات تلقائيًا",
      "homeOfflineTitle": "ابدأ شغلك وقت ما تحب",
      "homeOfflineBody": "فعّل استقبال الطلبات علشان تشوف النقلات المتاحة",
      "homeOfflineAction": "ابدأ استقبال الطلبات",
      "continueMove": "كمّل النقلة",
      "activeMoveLabel": "نقلتك الجارية",
      "nextDestination": "وجهتك الجاية",
      "openInMaps": "افتح في الخرائط",
      "copyAddress": "نسخ العنوان",
      "addressCopied": "اتنسخ العنوان",
      "contactSender": "صاحب الطلب",
      "contactReceiver": "المستلم",
      "contactUnavailable": "بيانات الاتصال بتظهر بعد قبول النقلة",
      "callContact": "اتصل",
      "whatsappContact": "واتساب",
      "cashCollectPrompt": "سجّل اللي حصّلته قبل ما تقفل التسليم.",
      "cashCollectedAction": "حصّلت المبلغ",
      "cashProblemAction": "مشكلة في التحصيل",
      "cashConfirmTitle": "تأكيد التحصيل",
      "cashConfirmBody": "هنعلّم إنك حصّلت {amount} من المستلم؟",
      "cashRecordedCollected": "تم تسجيل التحصيل",
      "cashRecordedProblem": "في مشكلة في التحصيل",
      "cashCollectedLabel": "المبلغ اللي اتحصّل",
      "cashOutstandingLabel": "المتبقي",
      "cashProblemOpsNote": "الدعم هيراجع المشكلة مع المستلم.",
      "cashProblemTitle": "إيه اللي حصل؟",
      "cashProblemRefused": "المستلم رفض يدفع",
      "cashProblemPartial": "دفع جزء من المبلغ",
      "cashProblemWrong": "دفع مبلغ مختلف",
      "cashPartialLabel": "المبلغ اللي اتحصّل بالجنيه",
      "cashNoteLabel": "اكتب اللي حصل",
      "cashNoteRequired": "اكتب اللي حصل قبل ما تسجّل المشكلة.",
      "cashPartialInvalid": "اكتب مبلغ أقل من المطلوب وأكبر من صفر.",
      "cashProblemSend": "سجّل المشكلة",
      "cashRecordedSnack": "تم تسجيل التحصيل.",
      "appealTitle": "اعتراض على القرار",
      "appealIntro": "لو شايف إن قرار الشكوى غلط، تقدر تعترض عليه مرة واحدة. القرار الأصلي بيفضل زي ما هو، والاعتراض بيتسجّل جنبه.",
      "appealReasonTitle": "سبب الاعتراض",
      "appealReasonHint": "اكتب بالتفصيل ليه القرار مش صح.",
      "appealReasonTooShort": "اكتب سبب الاعتراض في سطرين على الأقل.",
      "appealWindowNote": "عندك {hours} ساعة من وقت القرار إنك تعترض.",
      "appealSend": "إرسال الاعتراض",
      "appealSent": "تم إرسال الاعتراض.",
      "appealUnderReview": "قيد إعادة المراجعة",
      "appealUpheld": "تمت مراجعة الاعتراض والقرار ثابت",
      "appealOverturned": "تمت مراجعة الاعتراض وتغيّر القرار",
      "appealDecidedOn": "اتقرر {when}",
      "appealWindowClosed": "مدة الاعتراض ({hours} ساعة) خلصت. كلّم الدعم لو لسه عندك اعتراض.",
      "appealAlreadyUsed": "استخدمت الاعتراض المسموح على الشكوى دي.",
      "appealNotResolved": "الشكوى لسه مفتوحة، والقرار ما اتاخدش.",
      "appealNoComplaint": "مفيش شكوى على النقلة دي تعترض عليها.",
      "appealContactSupport": "كلّم الدعم",
      "appealSupportBody": "الدعم بيرد على الشكاوى اللي عدّت مدة الاعتراض. ابعتلهم رقم النقلة وهيراجعوها معاك.",
      "cashToCollect": "المطلوب تحصيله",
      "collectCashShort": "تحصّل {amount}",
      "cashCodHint": "كاش من المستلم",
      "yourEarnings": "صافي أرباحك",
      "platformCommission": "عمولة موڤزي",
      "cargoPhotosTitle": "صور حالة الحمولة",
      "cargoPhotosCount": "{count} من {max} صور",
      "cargoPhotosHint": "صوّر الحاجة قبل التحميل علشان توثّق حالتها",
      "cargoPhotosRecommended": "يفضّل صورتين واضحتين",
      "requestsTitle": "الطلبات المتاحة",
      "requestNew": "طلب جديد",
      "netEarnings": "صافي أرباحك",
      "fareDetails": "تفاصيل الأجرة",
      "tripTotal": "إجمالي النقلة",
      "acceptMove": "اقبل النقلة",
      "requestDetails": "التفاصيل",
      "requestTaken": "الطلب اتقبل من سواق تاني",
      "requestGone": "الطلب مبقاش متاح",
      "acceptFailed": "مقدرناش نقبل الطلب، جرّب تاني",
      "enableRequestsFirst": "فعّل استقبال الطلبات الأول",
      "sortNearest": "الأقرب للتحميل",
      "sortHighest": "الأعلى ربحًا",
      "sortNewest": "الأحدث",
      "sortPickupTime": "حسب ميعاد التحميل",
      "sortLabel": "ترتيب",
      "pickupDistance": "{distance} للتحميل",
      "lastRefresh": "آخر تحديث {when}",
      "walletAvailableNow": "المتاح للسحب {amount}",
      "groupMyData": "بياناتي",
      "groupVehicleDocs": "العربية والمستندات",
      "groupEarnings": "الأرباح والمحفظة",
      "groupWorkPrefs": "تفضيلات الشغل",
      "workAreasTitle": "مناطق العمل",
      "workAreasHint": "اختار المناطق اللي تقبل فيها الطلبات. النقلة اللي قبلتها قبل كده مش بتتأثر.",
      "workAreasAll": "كل المناطق المدعومة",
      "workAreasAllHint": "الطلبات من أي منطقة مدعومة توصلك.",
      "workAreasEmpty": "اختار منطقة واحدة على الأقل.",
      "workAreasSaved": "تم حفظ مناطق العمل.",
      "workAreasCount": "{count} مناطق",
      "groupAppSettings": "إعدادات التطبيق",
      "groupHelpSupport": "المساعدة والدعم",
      "groupPolicies": "السياسات والتطبيق",
      "groupSession": "الجلسة والحساب",
      "accountVerified": "حساب موثّق",
      "accountUnderReview": "تحت المراجعة",
      "accountNeedsUpdate": "محتاج تحديث",
      "accountDocsRejected": "مستندات مرفوضة",
      "accountState": "حالة الحساب",
      "vehicleData": "بيانات العربية",
      "plateNumber": "رقم اللوحة",
      "vehicleMissing": "مسجّلة عند المراجعة",
      "plateMissing": "مسجّل عند المراجعة",
      "earningsHistory": "سجل الأرباح",
      "commissionDueRow": "العمولة المستحقة",
      "payoutRequestsRow": "طلبات السحب",
      "helpCenter": "مركز المساعدة",
      "complaintsRow": "الشكاوى",
      "contactSupport": "تواصل معانا",
      "termsRow": "شروط الاستخدام",
      "privacyRow": "سياسة الخصوصية",
      "cancelPolicyRow": "سياسة الإلغاء",
      "aboutRow": "عن موڤزي",
      "aboutBody": "الإصدار {version}",
      "problemCustomerSilent": "العميل مش بيرد",
      "problemReceiverMissing": "المستلم مش موجود",
      "problemWrongAddress": "العنوان مش صحيح",
      "problemLoading": "مشكلة في التحميل",
      "problemDelivery": "مشكلة في التسليم",
      "problemPayment": "مشكلة في الدفع",
      "problemDamaged": "الحاجة اتضررت",
      "problemOther": "مشكلة تانية",
      "moveDetailsTitle": "تفاصيل النقلة",
      "scheduledAtLabel": "الميعاد",
      "compensationRow": "التعويض",
      "walletWithdrawable": "المتاح للسحب",
      "walletTotalBalance": "إجمالي رصيد المحفظة",
      "walletPendingWithdrawals": "طلبات سحب قيد التنفيذ",
      "walletCommissionDue": "عمولة مستحقة",
      "walletCashSection": "الكاش والعمولة",
      "walletCashCollected": "الكاش اللي حصّلته",
      "walletCashNote": "الكاش اللي استلمته من العملاء مش بيتضاف لرصيد المحفظة",
      "walletSettleCommission": "تسوية العمولة",
      "walletHideAmounts": "إخفاء المبالغ",
      "walletShowAmounts": "إظهار المبالغ",
      "payoutChannelLabel": "القناة",
      "payoutSummaryAmount": "المبلغ",
      "payoutFees": "الرسوم",
      "payoutMinLabel": "الحد الأدنى",
      "payoutInvalidWallet": "رقم المحفظة مش صحيح",
      "payoutInvalidInstapay": "عنوان إنستاباي مش صحيح",
      "payoutInvalidBank": "رقم الحساب مش صحيح",
      "payoutFailedTry": "مقدرناش نرسل الطلب، جرّب تاني",
      "statementTab": "كشف الحساب",
      "earningsTab": "أرباح النقلات",
      "commissionSettleTitle": "تسوية العمولة",
      "commissionSettleBody": "لو دفعت عمولة كاش، سجّلها هنا. موڤزي بتأكد إن المبلغ وصل قبل ما الدين يتشال.",
      "commissionAmount": "المبلغ",
      "commissionMethod": "طريقة الدفع",
      "commissionSent": "اتسجّلت. بنأكد إن المبلغ وصل قبل ما تتشال من الحساب.",
      "commissionCash": "كاش",
      "commissionTransfer": "تحويل",
      "payoutStateRejected": "تم رفض الطلب",
      "payoutOpenRequest": "فيه طلب سحب مفتوح بمبلغ {amount}",
      "entryCount": "{count} حركة",
      "platformCommissionShort": "عمولة {amount}",
      "payoutNoFee": "من غير رسوم",
      "opsTitle": "مركز العمليات",
      "opsNavKyc": "التوثيق",
      "opsNavDisputes": "الشكاوى",
      "opsNavReturns": "المرتجعات",
      "opsSearchKyc": "ابحث بالاسم أو الموبايل أو رقم اللوحة",
      "opsSearchDisputes": "ابحث برقم النقلة أو اسم العميل",
      "opsSearchReturns": "ابحث برقم النقلة أو اسم السائق",
      "opsFilterAll": "الكل",
      "opsFilterPending": "قيد المراجعة",
      "opsFilterApproved": "تمت الموافقة",
      "opsFilterRejected": "مرفوضة",
      "opsFilterOpen": "مفتوحة",
      "opsFilterResolved": "تم حلها",
      "opsFilterMine": "حالاتي",
      "opsFilterUnassigned": "غير مسندة",
      "opsFilterWaiting": "في انتظار الإرجاع",
      "opsFilterReturned": "تم الإرجاع",
      "opsSortOldest": "الأقدم أولًا",
      "opsSortNewest": "الأحدث أولًا",
      "opsKycTitle": "طلبات توثيق السائقين",
      "opsPendingCount": "{count} طلب معلّق",
      "opsEmptyKyc": "لا توجد طلبات توثيق معلّقة",
      "opsEmptySearch": "مفيش نتائج",
      "opsEmptySearchBody": "جرّب كلمة تانية أو غيّر الفلتر",
      "opsColDriver": "السائق",
      "opsColPhone": "الموبايل",
      "opsColAction": "إجراء",
      "opsColMove": "النقلة",
      "opsColCustomer": "العميل",
      "opsColDate": "التاريخ",
      "opsColReturnDest": "مكان الإرجاع",
      "opsColCancelled": "من إمتى",
      "opsOutstanding": "مدة الانتظار",
      "opsColCompensation": "التعويض",
      "opsReviewRequest": "مراجعة الطلب",
      "opsSectionDriver": "بيانات السائق",
      "opsSectionVehicle": "بيانات العربية",
      "opsPaperMissing": "المستند ناقص",
      "opsApproveDriver": "اعتماد السائق",
      "opsApproveConfirmBody": "راجعت كل مستندات {name}؟ الاعتماد بيفتحله استقبال الطلبات.",
      "opsReasonBlurry": "الصورة غير واضحة",
      "opsReasonExpired": "المستند منتهي الصلاحية",
      "opsReasonMismatch": "البيانات غير متطابقة",
      "opsReasonIncomplete": "المستند غير مكتمل",
      "opsReasonPlate": "رقم اللوحة غير واضح",
      "opsReloadDoc": "إعادة تحميل المستند",
      "opsSubmittedAt": "تم التقديم {when}",
      "opsSubmittedLabel": "تاريخ التقديم",
      "opsDisputesTitle": "الشكاوى",
      "opsOpenCount": "{count} شكوى مفتوحة",
      "opsEmptyDisputes": "لا توجد شكاوى مفتوحة",
      "opsComplaintKind": "شكوى على نقلة",
      "opsMoveValue": "قيمة النقلة",
      "opsEvidenceCount": "{count} مرفق",
      "opsReviewComplaint": "مراجعة الشكوى",
      "opsPickCase": "اختار شكوى من القائمة",
      "opsComplaintReviewTitle": "شكوى النقلة {ref}",
      "opsSettlementLine": "{amount} لصالح {to}",
      "opsDisputeNoteBothSides": "الملاحظة دي بتوصل للطرفين مع القرار.",
      "opsPickOutcome": "اختار القرار الأول",
      "opsReturnsTitle": "المرتجعات",
      "opsReturnCounts": "{open} في انتظار الإرجاع · {closed} تم إرجاعها",
      "opsEmptyReturns": "لا توجد مرتجعات معلّقة",
      "opsPickReturn": "اختار مرتجع من القائمة",
      "opsReturnWaiting": "في انتظار الإرجاع",
      "opsReturnDone": "تم الإرجاع",
      "opsReturnDetails": "عرض التفاصيل",
      "opsRecordReturn": "تسجيل الإرجاع",
      "opsRecordReturnBody": "سجّل إن الحمولة رجعت لصاحبها. الخطوة دي بتقفل المرتجع عند الطرفين.",
      "opsReturnReceiver": "اللي استلم الحمولة",
      "opsReturnNote": "ملاحظة",
      "opsReturnRecorded": "تم تسجيل الإرجاع",
      "opsReturnDetailTitle": "مرتجع النقلة {ref}",
      "opsReturnRoute": "العناوين",
      "opsReturnMoney": "الفلوس",
      "opsCancelCharge": "قيمة الإلغاء",
      "opsCompensationState": "حالة التعويض",
      "opsPlatformFee": "حصة موڤزي",
      "opsReturnTimeline": "التوقيتات",
      "opsPickedUp": "وقت التحميل",
      "opsCancelledAt": "وقت الإلغاء",
      "opsReturnedAt": "وقت الإرجاع",
      "opsCompOwed": "مستحق",
      "opsCompCollected": "اتحصّل",
      "opsCompNotDue": "مش مستحق",
      "opsColPlate": "اللوحة",
      "opsColOutstanding": "مدة الانتظار",
      "galleryShort": "المعرض",
      "opsNavAppeals": "الاعتراضات",
      "opsAppealsSearch": "ابحث برقم النقلة أو اسم العميل",
      "opsAppealsEmptyTitle": "مفيش اعتراضات مستنية",
      "opsAppealsEmptyBody": "كل الاعتراضات اتراجعت. الجديد بيوصل هنا أول ما العميل يعترض.",
      "opsAppealsLoadMore": "عرض المزيد",
      "opsAppealsShownOf": "{shown} من {total}",
      "opsAppealsOpenTab": "مستنية",
      "opsAppealsDecidedTab": "اتراجعت",
      "opsAppealsAllTab": "الكل",
      "opsAppealReasonLabel": "سبب الاعتراض",
      "opsAppealOriginalLabel": "القرار الأصلي",
      "opsAppealAppellant": "مقدّم الاعتراض",
      "opsAppealUphold": "تثبيت القرار",
      "opsAppealOverturn": "تغيير القرار",
      "opsAppealNoteLabel": "ملاحظة القرار",
      "opsAppealNoteHint": "العميل هيتقاله إيه؟",
      "opsAppealSettlementLabel": "تعويض (اختياري)",
      "opsAppealSettlementHint": "المبلغ بالجنيه",
      "opsAppealSubmit": "إرسال القرار",
      "opsAppealDecided": "تم تسجيل القرار.",
      "opsAppealSelfReview": "انت اللي اخدت القرار الأصلي، والأفضل حد تاني يراجعه.",
      "opsAppealNoteRequired": "اكتب سبب تغيير القرار.",
      "opsAppealSettlementBad": "اكتب مبلغ صحيح.",
      "driverPrefsTitle": "الملاحة والتنبيهات",
      "driverPrefsIntro": "الاختيارات دي على الموبايل ده بس، مش على الحساب. بتشتغل من غير نت.",
      "driverPrefsNav": "تطبيق الملاحة",
      "driverPrefsNavSystem": "افتح اللي متسجّل على الموبايل",
      "driverPrefsNavGoogle": "خرايط جوجل",
      "driverPrefsNavWaze": "وِيز",
      "driverPrefsNavApple": "خرايط آبل",
      "driverPrefsSound": "صوت الإشعارات",
      "driverPrefsSoundDefault": "صوت الإشعار الافتراضي",
      "driverPrefsSoundBell": "جرس",
      "driverPrefsSoundShort": "تنبيه قصير",
      "driverPrefsSoundSilent": "من غير صوت",
      "driverPrefsLocalNote": "غيّرها في أي وقت من هنا. لو مسحت التطبيق، الاختيارات دي بترجع للافتراضي.",
      "driverPrefsRow": "الملاحة وصوت التنبيه",
      "opsAppealOverturnNote": "تغيير القرار بيسجّل تعويض على النقلة، وبيوصل للعميل والسواق.",
      "opsShownOf": "{shown} من {total}",
      "opsLoadMore": "عرض المزيد",
      "opsRequestsCount": "{n} طلب",
      "opsPageSize": "عدد الصفوف في الصفحة",
      "moveProblem": "فيه مشكلة في النقلة؟",
      "disputeFollowUp": "متابعة الشكوى",
      "helpIntro": "نقدر نساعدك إزاي؟",
      "helpSearchHint": "دوّر على سؤالك...",
      "helpNoResults": "ملقيناش نتائج",
      "helpContactSupport": "تواصل مع الدعم",
      "helpStillNeed": "محتاج مساعدة؟",
      "helpTeamCanHelp": "فريق موڤزي يرد من هنا.",
      "helpQuickMoves": "نقلاتي",
      "helpQuickComplaints": "الشكاوى",
      "helpReadCancellation": "اقرأ شروط الإلغاء",
      "helpGoToAccount": "افتح حسابي",
      "helpCatBooking": "الحجز",
      "helpCatPricing": "السعر",
      "helpCatCancellation": "الإلغاء",
      "helpCatDelivery": "التوصيل",
      "helpCatAccount": "الحساب",
      "contactTitle": "تواصل معانا",
      "contactIntro": "اختار اللي يناسبك من اللي تحت.",
      "contactAbout": "بخصوص النقلة {ref}",
      "contactComplaintTitle": "شكوى على نقلة",
      "contactComplaintBody": "افتح النقلة واضغط «بلّغ عن مشكلة». الشكوى بتوصل بتفاصيل النقلة معاها، وبتتابعها من «الشكاوى».",
      "contactOpenComplaints": "افتح الشكاوى",
      "contactHelpTitle": "أسئلة متكررة",
      "contactHelpBody": "الحجز والسعر والإلغاء والتوصيل: الإجابات كلها في مركز المساعدة.",
      "contactOpenHelp": "افتح مركز المساعدة",
      "contactNumberTitle": "مش قادر تدخل حسابك؟",
      "contactNumberBody": "رقمك هو حسابك. عشان تغيّره، افتح «حسابي» وبعدها «تغيير رقم الموبايل»: بنبعت كود على الرقم الجديد، والقديم بيفضل شغال لحد ما تأكد.",
      "contactOpenAccount": "افتح حسابي",
      "contactEmailTitle": "البريد الإلكتروني",
      "contactHoursTitle": "مواعيد الدعم",
      "entryPayoutWithdrawal": "سحب على المحفظة",
      "walletStatementNote": "الرصيد هو أجر نقلاتك اللي دخل المحفظة، ناقص اللي سحبته. عمولة النقلات الكاش بتتخصم من التحويل الجاي.",
      "statementWalletSection": "المحفظة",
      "statementWalletNote": "أجر النقلات اللي دخل المحفظة، ناقص اللي سحبته والخصومات.",
      "statementWalletTotal": "رصيد المحفظة",
      "statementCashSection": "كاش في إيدك",
      "statementCashNote": "أجر النقلات الكاش اللي استلمته، ناقص العمولة المستحقة عليه.",
      "statementCashNet": "صافي الكاش في إيدك",
      "disputeSuccessRefHint": "ده رقم النقلة اللي البلاغ عليها. اذكره لو كلّمت الدعم، وهو اللي بنلاقي بيه شكوتك.",
      "kycWelcomeTitle": "اشتغل مع موڤزي",
      "kycWelcomeBody": "كمّل بياناتك وارفع المستندات المطلوبة عشان نراجع حسابك.",
      "kycReadyToSend": "كل المستندات جاهزة، راجعها وابعت.",
      "kycOpenCamera": "افتح الكاميرا",
      "kycFromGallery": "اختار من المعرض",
      "kycReviewPhoto": "راجع الصورة",
      "kycViewPhoto": "اعرضها",
      "kycReplacePhoto": "استبدلها",
      "kycDeletePhoto": "احذفها",
      "kycCaptureHint": "صوّر المستند",
      "kycPurpose": "هنراجع بياناتك ومستنداتك قبل ما تستلم نقلات.",
      "kycBarIncomplete": "كمّل المستندات الناقصة عشان تقدر تبعت.",
      "kycFrameGuide": "خلّي المستند كله جوه الإطار.",
      "kycReflectionGuide": "اتأكد إن البيانات واضحة ومفيش انعكاس.",
      "preflightReady": "الصور اتضافت",
      "podPhotosRule": "لازم صورتين على الأقل، وتقدر تضيف لحد 4 صور.",
      "podPhotoTipsTitle": "عشان الصور تبقى واضحة",
      "podPhotoTip1": "صوّر الحاجة بالكامل",
      "podPhotoTip2": "اتأكد إن الإضاءة كويسة",
      "podPhotoTip3": "خلّي مكان التسليم واضح",
      "podContinueToSignature": "كمّل للتوقيع",
      "podReviewTitle": "راجع بيانات التسليم",
      "podCheckCode": "كود التسليم اتأكد",
      "podCheckPhotos": "صور التسليم اترفعت",
      "podCheckSignature": "توقيع المستلم",
      "podCheckCash": "تحصيل الكاش",
      "podReviewPhotos": "راجع الصور",
      "podCashDueTitle": "المطلوب تحصيله",
      "podCashDueBody": "حصّل المبلغ من المستلم قبل ما تنهي النقلة.",
      "podCashYes": "أيوه، حصّلت المبلغ",
      "podCashNotYet": "لسه",
      "podCashDone": "تم تحصيل المبلغ",
      "podCashRequired": "سجّل تحصيل الكاش قبل ما تنهي النقلة.",
      "podFinalConfirmTitle": "تأكيد إنهاء النقلة",
      "podFinalConfirmBody": "اتأكد إنك سلّمت الحاجة وسجّلت بيانات التسليم المطلوبة.",
      "podFinalConfirmReview": "راجع تاني",
      "podSignHere": "وقّع هنا بإصبعك",
      "podUndo": "تراجع",
      "podHandOver": "خلّي المستلم يوقّع",
      "recipientTitle": "استلام النقلة",
      "recipientGreeting": "أهلًا يا {name}",
      "recipientBody": "راجع حاجتك واتأكد إنها وصلت قبل ما توقّع.",
      "recipientMeaning": "توقيعك معناه إن الشحنة وصلت. لو فيه أي مشكلة، بلّغ قبل ما تمضي.",
      "recipientPay": "المطلوب دفعه",
      "recipientConfirm": "تم الاستلام",
      "recipientBack": "رجوع",
      "podSignatureRetake": "خلّيه يوقّع تاني",
      "podSignatureRecorded": "تم تسجيل التوقيع",
      "podReturnPhone": "رجّع الموبايل للسواق.",
      "podSuccessTitle": "سجّلنا التسليم بنجاح",
      "podSuccessPending": "مستنيين العميل يأكد الاستلام.",
      "podSuccessCash": "الكاش اللي حصّلته",
      "podSuccessEarnings": "أجرك",
      "podSuccessCommission": "عمولة المنصة",
      "podSuccessNearby": "شوف طلبات قريبة",
      "podSuccessDetails": "تفاصيل النقلة",
      "podSuccessRef": "رقم النقلة",
      "podSuccessNoEarnings": "الأجر بيتحسب لما التسليم يتقفل.",
      "complaintsTitle": "الشكاوي",
      "complaintsEmptyTitle": "مفيش شكاوي",
      "complaintsEmptyBody": "لو حصلت مشكلة في نقلة، ابلّغ عنها من صفحة التسليم وهتظهر هنا.",
      "complaintOpen": "تحت المراجعة",
      "complaintResolved": "اتقررت",
      "complaintRaisedOn": "اتقدّمت في {date}",
      "complaintOutcome": "القرار: {outcome}",
      "complaintOutcomeShipper": "الشكوى اتقبلت",
      "complaintOutcomeDriver": "الشكوى ماتقبلتش",
      "complaintOutcomeSplit": "القرار: حل وسط",
      "complaintOutcomeNone": "مفيش إجراء مطلوب",
      "phoneChangeCurrent": "رقمك الحالي",
      "phoneChangeKeep": "رقمك الحالي هيفضل شغال لحد ما تأكد الرقم الجديد.",
      "phoneChangeSendCode": "ابعت كود التحقق",
      "phoneChangeVerifyTitle": "تأكيد الرقم الجديد",
      "phoneChangeSentTo": "بعتنالك كود التحقق على الرقم ده",
      "phoneChangeChangeNumber": "تغيير الرقم",
      "phoneChangeSame": "الرقم ده هو رقمك الحالي.",
      "phoneChangeSuccess": "رقم موبايلك اتغيّر بنجاح",
      "phoneChangeKept": "نقلاتك ومحفظتك وعناوينك وشكاويك كلها زي ما هي.",
      "opsCaseReference": "رقم الطلب",
      "opsDriverReference": "رقم السواق",
      "opsDecisionTitle": "القرار",
      "opsNoPapers": "مفيش أوراق مرفوعة في الطلب ده، فمش هينفع تعتمده. ارفضه بسبب واضح أو خلّي السواق يرفعها الأول.",
      "opsMissingPapers": "ناقص في الطلب: {papers}",
      "opsApproveBlocked": "مينفعش تقبل الحساب قبل مراجعة كل المستندات المطلوبة.",
      "opsApproveBlockedCount": "{count} مستند لسه محتاج مراجعة أو استكمال.",
      "opsCaseRoute": "النقلة",
      "opsCaseMoveState": "حالة النقلة",
      "opsEvidenceDriverSide": "اللي السواق صوّره",
      "opsEvidenceCustomerSide": "اللي العميل بعته",
      "opsEvidenceTitle": "الأدلة",
      "opsEvidenceBefore": "قبل التحميل",
      "opsEvidenceAfter": "بعد التسليم",
      "opsEvidenceSignature": "توقيع المستلم",
      "opsEvidenceCodeOk": "كود التسليم اتأكد",
      "opsEvidenceCodeMissing": "مفيش تسليم متسجل، فمفيش كود اتأكد",
      "opsEvidenceNotCaptured": "مفيش صور متسجلة في النظام للحظة دي، وده مش معناه إن السواق قصّر.",
      "opsEvidenceNone": "مفيش صور.",
      "opsEvidenceCash": "تحصيل الكاش",
      "opsCashCollected": "اتحصّل {amount}",
      "opsCashPartial": "تحصيل جزئي: {amount}",
      "opsCashRefused": "المستلم رفض يدفع",
      "opsCashWrong": "المبلغ اللي اتحصّل غلط",
      "opsTimelineTitle": "سجل النقلة",
      "opsTimelineEmpty": "مفيش أحداث مسجلة على النقلة دي.",
      "evCreated": "اتعملت النقلة",
      "evAccepted": "السواق قبل النقلة",
      "evDispatched": "السواق اتحرك",
      "evAtDropoff": "وصل مكان التسليم",
      "evOtp": "اتأكد كود التسليم",
      "evDelivered": "اتسجل التسليم",
      "evCompleted": "اتقفلت النقلة",
      "evCancelled": "اتلغت النقلة",
      "evDisputeRaised": "اتقدّمت الشكوى",
      "evDisputeResolved": "اتقرر في الشكوى",
      "evShipperConfirmed": "العميل أكد الاستلام",
      "evReturned": "رجعت الحاجة",
      "opsReturnStateTitle": "حالة الرجوع",
      "opsReturnStateHeld": "الحاجة لسه مع السواق",
      "opsReturnStateReturned": "تم تسجيل رجوع الحاجة",
      "opsReturnStateNotPicked": "اتلغت قبل التحميل، فمفيش رجوع",
      "opsReturnProof": "صورة الرجوع",
      "opsReturnProofMissing": "مفيش صورة متسجلة مع الرجوع.",
      "opsReturnBadgeNone": "اتلغت قبل التحميل",
      "complaintsSubtitle": "تابع بلاغاتك واعرف آخر تحديث عليها.",
      "complaintFilterAll": "الكل",
      "complaintFilterOpen": "قيد المراجعة",
      "complaintFilterResolved": "تم حلها",
      "complaintFilterAppealed": "اعتراضات",
      "complaintsEmptyAction": "عرض نقلاتي",
      "complaintAboutMove": "شكوى على نقلة {ref}",
      "complaintUpdated": "آخر تحديث {when}",
      "complaintNeedsAction": "محتاج قرار منك: تقدر تعترض على القرار.",
      "complaintAwaitingDecision": "مستنية قرار فريق موڤزي.",
      "complaintDetailTitle": "تفاصيل الشكوى",
      "complaintStatusOpenSummary": "شكوتك قيد المراجعة",
      "complaintStatusOpenBody": "فريق موڤزي بيراجع تفاصيل المشكلة.",
      "complaintTimelineTitle": "مراحل الشكوى",
      "complaintOriginalTitle": "الشكوى الأصلية",
      "complaintResolutionTitle": "نتيجة الشكوى",
      "complaintDecidedOn": "اتقررت في {date}",
      "complaintCompensationApproved": "تعويض معتمد",
      "complaintCompensationPaid": "اتحوّل",
      "complaintCompensationPending": "لسه ماتحوّلش",
      "complaintNoCompensation": "مفيش تعويض في القرار ده.",
      "complaintAppealButton": "اعترض على القرار",
      "complaintAppealHint": "لو شايف إن فيه تفاصيل محتاجة مراجعة، تقدر تقدم اعتراض.",
      "complaintAppealDeadline": "معاك لحد {date}. اعتراض واحد بس.",
      "complaintAppealRaised": "قدمت اعتراض، ولسه بيت راجعته.",
      "complaintAppealUpheld": "الاعتراض اتراجع، والقرار زي ما هو.",
      "complaintAppealOverturned": "الاعتراض اتراجع، والقرار اتغيّر.",
      "complaintStepRaised": "استلمنا الشكوى",
      "complaintStepOpened": "بدأت المراجعة",
      "complaintStepResolved": "القرار النهائي",
      "complaintStepSettlement": "التعويض اتعتمد",
      "complaintStepAppealRaised": "استلمنا اعتراضك",
      "complaintStepAppealDecided": "قرار الاعتراض",
      "complaintStepDecisionPending": "القرار النهائي",
      "complaintStepPending": "لسه",
      "complaintViewMove": "افتح النقلة",
      "complaintPhotosTitle": "صور الشكوى",
      "bizChoiceTitle": "هتستخدم موڤزي في إيه؟",
      "bizChoiceIntro": "اختار الحساب المناسب ليك، وتقدر تضيف حساب تاني في أي وقت.",
      "bizChoicePersonalTitle": "حساب شخصي",
      "bizChoicePersonalBody": "انقل أثاث بيتك أو أجهزتك أو أي حاجة محتاج تنقلها.",
      "bizChoiceBusinessTitle": "حساب بيزنس",
      "bizChoiceBusinessBody": "نظّم نقل بضاعتك وتابع طلباتك وشغل فريقك من مكان واحد.",
      "bizChoiceContinue": "متابعة",
      "bizChoiceHaveAccount": "عندك حساب؟ سجّل الدخول",
      "bizChoiceDriverLink": "عايز تشتغل كسواق؟",
      "bizOnboardingStep1": "بياناتك",
      "bizOnboardingStep2": "عرّفنا على شغلك",
      "bizOnboardingStep3": "بتحتاج نقل قد إيه؟",
      "bizOnboardingName": "الاسم بالكامل",
      "bizOnboardingPhone": "رقم الموبايل الموثّق",
      "bizOnboardingEmail": "إيميل (اختياري)",
      "bizOnboardingBusinessName": "اسم النشاط",
      "bizOnboardingCategory": "نوع النشاط",
      "bizOnboardingGovernorate": "المحافظة",
      "bizOnboardingArea": "المنطقة",
      "bizOnboardingAddress": "عنوان الفرع الرئيسي",
      "bizOnboardingVolume": "حجم النقل الشهري المتوقع",
      "bizOnboardingCargo": "أنواع البضائع اللي بتنقلها",
      "bizOnboardingBranches": "عدد الفروع أو المخازن",
      "bizOnboardingCreate": "إنشاء حساب البيزنس",
      "bizOnboardingNext": "التالي",
      "bizOnboardingBack": "رجوع",
      "bizOnboardingSkip": "تخطي",
      "bizOnboardingFailed": "مقدرناش ننشئ الحساب. جرّب تاني.",
      "bizCatFurniture": "أثاث ومفروشات",
      "bizCatAppliances": "أجهزة كهربائية",
      "bizCatWholesale": "تجارة جملة",
      "bizCatEcommerce": "تجارة إلكترونية",
      "bizCatFactory": "مصانع وإنتاج",
      "bizCatWarehouse": "مخازن وتوزيع",
      "bizCatEquipment": "معدات",
      "bizCatOther": "نشاط آخر",
      "bizVol1to5": "من 1 لـ5 نقلات",
      "bizVol6to20": "من 6 لـ20 نقلة",
      "bizVol21to50": "من 21 لـ50 نقلة",
      "bizVol51to100": "من 51 لـ100 نقلة",
      "bizVol100plus": "أكتر من 100 نقلة",
      "bizVolUnknown": "لسه مش عارف",
      "bizNavHome": "الرئيسية",
      "bizNavShipments": "النقلات",
      "bizNavNew": "طلب جديد",
      "bizNavReports": "التقارير",
      "bizNavCompany": "الشركة",
      "bizNavBranches": "الفروع والمخازن",
      "bizNavCustomers": "العملاء",
      "bizNavTemplates": "قوالب النقل",
      "bizNavTeam": "فريق العمل",
      "bizNavSettings": "الإعدادات",
      "bizNavSupport": "المساعدة والدعم",
      "bizDashboardTodayShipments": "نقلات النهارده",
      "bizDashboardInProgress": "قيد التنفيذ",
      "bizDashboardDelivered": "تم التسليم",
      "bizDashboardSpent": "مصاريف النقل",
      "bizDashboardEstimated": "تقديري للنقلات الشغالة",
      "bizDashboardNewMove": "اطلب نقلة جديدة",
      "bizDashboardAllBranches": "كل الفروع",
      "bizDashboardQuickNew": "نقلة جديدة",
      "bizDashboardQuickRepeat": "إعادة طلب",
      "bizDashboardQuickAddresses": "العناوين",
      "bizDashboardQuickTemplates": "قوالب النقل",
      "bizDashboardActive": "نقلات شغالة",
      "bizDashboardAttention": "محتاج انتباهك",
      "bizDashboardTotalShipments": "إجمالي النقلات",
      "bizDashboardSpentActual": "المصاريف المحققة",
      "bizDashboardEstimateLine": "تقديري للنقلات الشغالة: {amount}",
      "bizDashboardSwitch": "تبديل",
      "bizDashboardBranchFilter": "الفرع",
      "bizDashboardQuickCustomers": "العملاء",
      "bizDashboardQuickBranches": "الفروع",
      "bizShipmentTrack": "تابع النقلة",
      "bizShipmentResponsible": "المسؤول عن النقلة",
      "bizShipmentReassign": "تغيير المسؤول عن النقلة",
      "bizShipmentReassignPick": "اختار الموظف المسؤول",
      "bizShipmentCode": "كود التسليم",
      "bizShipmentCodeShow": "اعرض الكود",
      "bizShipmentCodeHint": "الكود مع المستلم. استخدمه بس لو محتاج تساعده في إتمام التسليم.",
      "bizShipmentConfirm": "تأكيد الاستلام باسم الشركة",
      "bizShipmentConfirmedBy": "اتأكد الاستلام بواسطة {name}",
      "bizShipmentNeedsReassign": "النقلة دي محتاجة مسؤول جديد",
      "bizShipmentRoute": "خط السير",
      "bizShipmentFrom": "من",
      "bizShipmentTo": "إلى",
      "bizShipmentDriver": "السواق",
      "bizShipmentNoDriver": "لسه مفيش سواق متعيّن",
      "bizShipmentPayment": "مين بيدفع",
      "bizShipmentPaymentCompany": "الشركة",
      "bizShipmentPaymentRecipient": "المستلم",
      "bizShipmentDetails": "تفاصيل النقلة",
      "bizDashboardReassignAlert": "{n} نقلات محتاجة تحديد مسؤول جديد",
      "bizDashboardReassignAlertOne": "نقلة واحدة محتاجة تحديد مسؤول جديد",
      "bizDashboardReassignAction": "تعيين مسؤول",
      "bizShipmentNoResponsible": "مفيش مسؤول محدد",
      "bizShipmentReference": "رقم موڤزي",
      "bizShipmentOrderRef": "رقم الشركة",
      "bizAttentionOpen": "افتح",
      "bizDashboardEmptyTitle": "جاهز لأول نقلة؟",
      "bizDashboardEmptyBody": "ضيف بيانات أول طلب وهنساعدك تلاقي العربية المناسبة.",
      "bizDashboardEmptyAction": "اطلب أول نقلة",
      "bizAttentionDelayed": "نقلة متأخرة",
      "bizAttentionScheduled": "نقلة محجوزة قريب",
      "bizAttentionComplaint": "شكوى مفتوحة",
      "bizAttentionInfo": "محتاجين معلومات منك",
      "bizShipmentsTitle": "نقلات الشركة",
      "bizShipmentsSearch": "دوّر برقم الطلب أو اسم المستلم",
      "bizShipmentsFilterAll": "الكل",
      "bizShipmentsFilterActive": "شغالة",
      "bizShipmentsFilterDone": "خلصت",
      "bizShipmentsFilterCancelled": "ملغية",
      "bizShipmentsEmpty": "مفيش نقلات في الفلتر ده",
      "bizShipmentsTrack": "تابع النقلة",
      "bizShipmentsRepeat": "إعادة الطلب",
      "bizShipmentsCancel": "إلغاء النقلة",
      "bizShipmentsCancelReason": "سبب الإلغاء",
      "bizShipmentsOrderRef": "رقم الطلب",
      "bizShipmentsBranch": "الفرع",
      "bizShipmentsCost": "تكلفة النقل",
      "bizShipmentsBy": "طلبها",
      "bizShipmentsLoadMore": "حمّل أكتر",
      "bizWorkspaceTitle": "تبديل الحساب",
      "bizWorkspacePersonal": "حساب شخصي",
      "bizWorkspaceCreate": "إنشاء حساب بيزنس",
      "bizWorkspaceSwitchFailed": "مقدرناش نبدّل الحساب. جرّب تاني.",
      "bizInvitationsTitle": "دعوات للانضمام",
      "bizInvitationAccept": "قبول",
      "bizInvitationReject": "رفض",
      "bizRoleOwner": "مالك الحساب",
      "bizRoleManager": "مدير",
      "bizRoleUnknown": "دور غير معروف",
      "bizCountBranchesZero": "مفيش فروع",
      "bizCountBranchesOne": "فرع واحد",
      "bizCountBranchesTwo": "فرعان",
      "bizCountBranchesFew": "{n} فروع",
      "bizCountBranchesMany": "{n} فرعًا",
      "bizCountCustomersZero": "مفيش عملاء",
      "bizCountCustomersOne": "عميل واحد",
      "bizCountCustomersTwo": "عميلان",
      "bizCountCustomersFew": "{n} عملاء",
      "bizCountCustomersMany": "{n} عميلًا",
      "bizCountTemplatesZero": "مفيش قوالب",
      "bizCountTemplatesOne": "قالب واحد",
      "bizCountTemplatesTwo": "قالبان",
      "bizCountTemplatesFew": "{n} قوالب",
      "bizCountTemplatesMany": "{n} قالبًا",
      "bizCountMembersZero": "مفيش أعضاء",
      "bizCountMembersOne": "عضو واحد",
      "bizCountMembersTwo": "عضوان",
      "bizCountMembersFew": "{n} أعضاء",
      "bizCountMembersMany": "{n} عضوًا",
      "bizCountShipmentsZero": "مفيش نقلات",
      "bizCountShipmentsOne": "نقلة واحدة",
      "bizCountShipmentsTwo": "نقلتان",
      "bizCountShipmentsFew": "{n} نقلات",
      "bizCountShipmentsMany": "{n} نقلة",
      "bizMonth1": "يناير",
      "bizMonth2": "فبراير",
      "bizMonth3": "مارس",
      "bizMonth4": "أبريل",
      "bizMonth5": "مايو",
      "bizMonth6": "يونيو",
      "bizMonth7": "يوليو",
      "bizMonth8": "أغسطس",
      "bizMonth9": "سبتمبر",
      "bizMonth10": "أكتوبر",
      "bizMonth11": "نوفمبر",
      "bizMonth12": "ديسمبر",
      "bizTimeAm": "ص",
      "bizTimePm": "م",
      "bizRoleDispatcher": "منظّم نقلات",
      "bizRoleAccountant": "محاسب",
      "bizRetry": "جرّب تاني",
      "bizSave": "حفظ",
      "bizCancel": "إلغاء",
      "bizAdd": "إضافة",
      "bizClose": "قفل",
      "bizLoading": "بيتحمّل…",
      "bizNoPermission": "الدور بتاعك مش مسموح له بالإجراء ده",
      "bizStatusQuoted": "تم التسعير",
      "bizStatusRequested": "في انتظار سواق",
      "bizStatusAssigned": "السواق قبل النقلة",
      "bizStatusEnRoute": "السواق في الطريق للتحميل",
      "bizStatusAtPickup": "السواق عند التحميل",
      "bizStatusLoaded": "تم التحميل",
      "bizStatusInTransit": "في الطريق للتسليم",
      "bizStatusAtDropoff": "في انتظار تأكيد الاستلام",
      "bizStatusDelivered": "تم التسليم",
      "bizStatusCompleted": "مكتملة",
      "bizStatusCancelled": "ملغية",
      "bizStatusExpired": "انتهت صلاحيتها",
      "bizStatusDisputed": "تحت المراجعة",
      "bizCostHidden": "التكلفة مش ظاهرة لدورك",
      "bizNewTitle": "نقلة جديدة",
      "bizNewStepOne": "الخطوة 1 من 3 · من فين ولمين",
      "bizNewStepTwo": "الخطوة 2 من 3 · الحمولة",
      "bizNewStepThree": "الخطوة 3 من 3 · السعر",
      "bizNewStepLabel": "خطوة {n} من 3",
      "bizNewStepOneName": "من فين ولمين",
      "bizNewStepTwoName": "هتنقل إيه",
      "bizNewStepThreeName": "السعر والتأكيد",
      "bizNewChange": "تغيير",
      "bizNewChooseBranch": "اختر فرع التحميل",
      "bizNewChooseCustomer": "اختر عميل",
      "bizNewNewCustomer": "عميل جديد",
      "bizNewSearchCustomer": "دوّر بالاسم أو رقم الموبايل",
      "bizNewNoMatch": "مفيش نتيجة مطابقة",
      "bizNewSelectedCustomer": "العميل",
      "bizNewContact": "مسؤول التواصل",
      "bizNewPickup": "التحميل من",
      "bizNewNoBranches": "مفيش فروع لسه. ضيف فرع من صفحة الفروع.",
      "bizNewPickBranch": "اختار الفرع اللي هتتحمّل منه",
      "bizNewSavedCustomers": "عملاء محفوظين",
      "bizNewDelivery": "التسليم",
      "bizNewReceiverName": "اسم المستلم",
      "bizNewReceiverPhone": "رقم المستلم",
      "bizNewAddress": "العنوان بالتفصيل",
      "bizNewArea": "المنطقة",
      "bizNewReceiverRequired": "اكتب اسم المستلم ورقمه",
      "bizNewAreaRequired": "اختار منطقة التسليم",
      "bizNewSaveCustomer": "احفظ بيانات العميل",
      "bizNewOrderInfo": "بيانات الطلب",
      "bizNewDriverNote": "تعليمات للسواق",
      "bizNewInternalNote": "ملاحظات داخلية للشركة",
      "bizNewCargo": "الحمولة",
      "bizNewCustomCargo": "حمولة مخصصة",
      "bizNewPieces": "{count} قطعة",
      "bizNewLoadingHelp": "محتاجين مساعدة في التحميل",
      "bizNewPrice": "احسب السعر",
      "bizNewQuote": "العربية والسعر",
      "bizNewKm": "كم",
      "bizNewOverflow": "الحمولة أكبر من العربيات المتاحة حاليًا.",
      "bizNewPayment": "مين بيدفع النقل؟",
      "bizNewPayCompany": "الشركة",
      "bizNewPayRecipient": "المستلم",
      "bizNewConfirm": "تأكيد طلب النقلة",
      "bizCargoBoxes": "كراتين",
      "bizLoadFailed": "مقدرناش نجيب البيانات",
      "bizLoadFailedBody": "اتأكد من اتصالك بالإنترنت وجرّب تاني.",
      "bizShipmentsFindingDriver": "بندور على سواق",
      "bizCompanyTitle": "الشركة",
      "bizCompanyManage": "إدارة الشركة",
      "bizCompanyFinance": "المالية",
      "bizCompanySettings": "الإعدادات",
      "bizCompanyData": "بيانات الشركة",
      "bizCompanyExpenses": "مصاريف النقل",
      "bizCompanyReceipts": "الإيصالات",
      "bizCompanyNotifications": "الإشعارات",
      "bizCompanyLanguage": "اللغة",
      "bizCompanyHelp": "المساعدة والدعم",
      "bizCompanyComplaints": "الشكاوى",
      "bizCompanyVerification": "حالة التوثيق",
      "bizCompanyVerified": "موثّق",
      "bizCompanyBasic": "حساب أساسي",
      "bizBranchAdd": "إضافة فرع",
      "bizBranchPreferred": "الفرع المفضل",
      "bizBranchArchived": "مؤرشف",
      "bizBranchSetPreferred": "خليه المفضل",
      "bizBranchArchive": "أرشفة",
      "bizBranchKindStore": "معرض",
      "bizBranchKindWarehouse": "مخزن",
      "bizBranchMain": "الفرع الأساسي",
      "bizBranchMainHint": "النقلات الجديدة بتبدأ من الفرع الأساسي.",
      "bizBranchesIntro": "الفروع والمخازن اللي بتشتغل منها الشركة.",
      "bizCustomersIntro": "دفتر عناوين الشركة: العملاء اللي بتوصلهم النقلات.",
      "bizTemplatesIntro": "قوالب تحميل جاهزة بدل ما تدخل نفس البضاعة كل مرة.",
      "bizTeamIntro": "كل واحد في الشركة ودوره. حدّد دور كل عضو والصلاحيات المناسبة لشغله.",
      "bizTemplatePieces": "قالب · {n} قطعة",
      "bizCustomerAdd": "إضافة عميل",
      "bizTemplateAdd": "إضافة قالب",
      "bizCustomerSearch": "دوّر بالاسم أو رقم الموبايل",
      "bizBranchEdit": "تعديل",
      "bizBranchActions": "خيارات الفرع",
      "bizTemplateArchiveConfirm": "أرشفة القالب؟",
      "bizCommonEdit": "تعديل",
      "bizCustomerEmpty": "مفيش عملاء محفوظين لسه",
      "bizTemplateEmpty": "مفيش قوالب لسه",
      "bizTeamInvite": "دعوة عضو",
      "bizTeamChangeRole": "تغيير الدور",
      "bizYou": "أنت",
      "bizInvitationRevoke": "إلغاء الدعوة",
      "bizMemberSuspended": "موقوف",
      "bizMemberRemoved": "خرج من الشركة",
      "bizTeamEmptyInvites": "مفيش دعوات معلقة",
      "bizReportsTitle": "التقارير",
      "bizReportsPeriodToday": "النهارده",
      "bizReportsPeriod7": "آخر 7 أيام",
      "bizReportsPeriodMonth": "الشهر ده",
      "bizReportsPeriodLastMonth": "الشهر اللي فات",
      "bizReportsCompletedCost": "تكلفة النقلات المكتملة",
      "bizReportsCount": "عدد النقلات",
      "bizReportsCompleted": "مكتملة",
      "bizReportsActive": "شغالة",
      "bizReportsCancelled": "ملغية",
      "bizReportsBreakdown": "المجموع {total} = مكتملة {completed} + جارية {active} + ملغية {cancelled}",
      "bizReportsBreakdownWithOther": "المجموع {total} = مكتملة {completed} + جارية {active} + ملغية {cancelled} + حالات تانية {other}",
      "bizReportsAverage": "متوسط تكلفة النقلة",
      "bizReportsCompletion": "نسبة الإتمام",
      "bizReportsCompletionNote": "من إجمالي النقلات اللي وصلت لحالة نهائية",
      "bizReportsByBranch": "المصاريف حسب الفرع",
      "bizReportsTrend": "النقلات يوم بيوم",
      "bizReportsNoData": "مفيش بيانات في الفترة دي",
      "bizReportsExport": "تصدير CSV",
      "bizReportsHidden": "أرقام الفلوس مش ظاهرة لدورك",
      "bizOnboardingMainBranch": "الفرع الرئيسي",
      "wrongAppTitle": "ده تطبيق {app}",
      "wrongAppBody": "الحساب اللي سجلت بيه دخول مش بتاع التطبيق ده. افتح {app} وسجّل دخول من هناك.",
      "opsNavBusiness": "الشركات",
      "opsBusinessSearch": "دوّر باسم الشركة أو رقم المالك",
      "opsBusinessCount": "{n} شركة",
      "opsBusinessEmpty": "مفيش شركات لسه",
      "opsBusinessIntro": "كل شركة مسجلة على موڤزي بيزنس، وحالة حسابها.",
      "opsBusinessSuspend": "إيقاف الحساب",
      "opsBusinessRestore": "إعادة تفعيل الحساب",
      "opsBusinessReason": "سبب الإيقاف",
      "opsBusinessRestoreBody": "الحساب هيرجع يشتغل زي الأول، والشركة تقدر تدخل تاني.",
      "opsBusinessActive": "شغال",
      "opsBusinessSuspended": "موقوف",
      "bizShipmentCodeVerified": "تم التحقق من كود التسليم",
      "bizDashboardOpenReports": "افتح التقارير",
      "bizHomeTodaySummary": "ملخص النهارده",
      "bizHomeSpentToday": "مصاريف النقل النهارده",
      "bizHomeEstimatedActive": "تكلفة النقلات الجارية المتوقعة",
      "bizAttentionReviewComplaint": "راجع الشكوى",
      "bizAttentionFollowDelay": "تابع التأخير",
      "bizAttentionAssign": "تعيين مسؤول",
      "bizAttentionAnswer": "رد على الطلب",
      "bizAttentionViewShipment": "عرض النقلة",
      "bizAttentionReassign": "نقلة محتاجة مسؤول",
      "bizEmptyAddCustomer": "إضافة عميل",
      "bizEmptyCreateTemplate": "إنشاء قالب",
      "bizShipmentsPeriodAll": "كل الفترات",
      "bizShipmentsPeriodToday": "النهارده",
      "bizShipmentsPeriodWeek": "آخر 7 أيام",
      "bizShipmentViewDetails": "عرض التفاصيل",
      "bizShipmentViewCancelReason": "عرض سبب الإلغاء",
      "bizShipmentRepeat": "اطلبها تاني",
      "bizShipmentCancelReasonLabel": "سبب الإلغاء",
      "bizNewSchedule": "موعد التحميل",
      "bizNewScheduleAsap": "في أقرب وقت",
      "bizNewPickDate": "التاريخ",
      "bizNewPickTime": "الوقت",
      "bizNewSummary": "ملخص الطلب",
      "bizNewBreakdown": "تفاصيل السعر",
      "bizNewSubtotal": "المجموع",
      "bizNewTotal": "الإجمالي",
      "bizNewCargoSummary": "الحمولة",
      "bizNewQuoteExpired": "السعر ده انتهت صلاحيته. احسبه من جديد قبل ما تأكد الطلب.",
      "bizNewReprice": "احسب السعر من جديد",
      "bizReportsEmptyTitle": "مفيش بيانات في الفترة دي",
      "bizReportsEmptyBody": "جرّب تختار فترة تانية، أو ارجع هنا بعد ما تكمّل أول نقلة.",
      "bizReportsWiderPeriod": "جرّب آخر 30 يوم",
      "bizReportsCompletionCount": "{completed} من {total} نقلات وصلت لحالة نهائية",
      "bizReportsByStatus": "تفاصيل الحالات",
      "bizReportsBranchNote": "العدد لكل النقلات في الفترة، والمصروف للنقلات المكتملة بس.",
      "bizCountPiecesZero": "مفيش قطع",
      "bizCountPiecesOne": "قطعة واحدة",
      "bizCountPiecesTwo": "قطعتين",
      "bizCountPiecesFew": "{n} قطع",
      "bizCountPiecesMany": "{n} قطعة",
      "bizTeamRemoveBlocked": "الموظف ده مسؤول عن نقلات لسه شغالة. انقل المسؤولية قبل ما تشيله.",
      "bizNewPiecesLabel": "عدد القطع",
      "bizTeamRemove": "إزالة من الفريق",
      "bizTeamRemoveConfirm": "تشيل {name} من الفريق؟ مش هيقدر يدخل الشركة بعد كده، وسجل النقلات بيفضل زي ما هو.",
      "bizBranchBookFrom": "الحجز من الفرع",
      "bizTemplateUse": "استخدم القالب",
      "bizTemplateCopy": "نسخ",
      "bizCustomerBook": "اطلب نقلة",
      "bizTemplateActions": "خيارات القالب",
      "opsBusinessDetails": "عرض التفاصيل",
      "opsBusinessRegistered": "تاريخ التسجيل",
      "opsBusinessTotal": "إجمالي الشركات",
      "opsBusinessActiveCount": "شركات شغالة",
      "opsBusinessSuspendedCount": "شركات موقوفة",
      "opsBusinessNew": "جديدة آخر 30 يوم",
      "opsBusinessAll": "الكل",
      "opsBusinessStatus": "الحالة",
      "opsBusinessCategory": "النشاط",
      "opsBusinessActions": "إجراءات",
      "opsBusinessCompany": "الشركة",
      "opsBusinessOwner": "المالك",
      "opsBusinessTeam": "الفريق",
      "opsBusinessShipments": "النقلات",
      "bizBranchSetMain": "تعيين كفرع أساسي",
      "bizBranchMainSet": "بقى الفرع الأساسي للشركة",
      "bizNewLoadTitle": "الوزن والحجم",
      "bizNewWeight": "الوزن التقديري (كجم)",
      "bizNewVolume": "الحجم التقديري (م3)",
      "bizNewLoadHint": "لو فاضي، بنحسبها من الحمولة. لو كتبتها، السعر والعربية بيتحددوا على اللي كتبته.",
      "authDriverBody": "استقبل طلبات نقل وتابع شغلك وأرباحك من مكان واحد.",
      "authDriverBadge": "تطبيق السواق",
      "bizShipmentReassignConfirm": "تعيين {name} مسؤول عن النقلة؟ المسؤولية بتنتقل منه للقديم ليه، وسجل النقلة بيفضل زي ما هو.",
      "bizShipmentReassigned": "{name} بقى المسؤول عن النقلة",
      "bizShipmentDeliveryPanel": "بيانات التسليم",
      "bizShipmentDeliveredAt": "وقت التسليم",
      "bizShipmentVerification": "التحقق من التسليم",
      "bizShipmentVerifyPending": "المستلم لسه ما أكدش",
      "bizShipmentVerifyDone": "اتأكد من المستلم",
      "bizShipmentIssueOpen": "فيه شكوى مفتوحة على النقلة",
      "bizShipmentReportIssue": "بلّغ عن مشكلة",
      "bizShipmentIssueReason": "اكتب المشكلة",
      "bizShipmentIssueSent": "وصلتنا المشكلة، وفريق موڤزي هيراجعها.",
      "bizShipmentIssueLate": "الشكوى بتتفتح بعد التسليم بس.",
      "driverOffersTitle": "الطلبات المتاحة",
      "driverOffersEmptyTitle": "مفيش طلبات دلوقتي",
      "bizShipmentsFilters": "فلاتر",
      "bizShipmentsFiltersCount": "فلاتر ({n})",
      "bizShipmentsPeriod": "المدة",
      "bizApplyFilters": "تطبيق",
      "driverNew": "سواق جديد",
      "reviewCargo": "الحاجة",
      "reviewAddresses": "العناوين",
      "reviewTime": "الميعاد",
      "reviewVehicle": "العربية",
      "reviewPrice": "تفاصيل السعر",
    },
    'en': <String, String>{
      "proofUnavailable": "The photos aren't available right now - open the proof of delivery",
      "proofSignatureOnFile": "The receiver's signature is on file",
      "trackCompletedAt": "Delivered {when}",
      "deliveryCodeTitle": "Delivery code",
      "deliveryCodeHint": "Don't give the driver the code until you have your goods.",
      "includesLoading": "loading help included",
      "dayAfterTomorrow": "In two days",
      "slotExpired": "That time has passed, choose another",
      "swapEnds": "Swap ends",
      "pickupDetailsTitle": "Pickup details",
      "dropoffDetailsTitle": "Drop-off details",
      "floorLabel": "Floor",
      "floorGround": "Ground",
      "floorNumber": "Floor {n}",
      "elevatorQuestion": "Is there a lift that fits the load?",
      "mapApproximate": "The map is approximate: it marks the area centre, not the exact building",
      "furnitureTable": "Table",
      "furnitureChair": "Chair",
      "furnitureDesk": "Desk",
      "applianceFridge": "Fridge",
      "applianceWasher": "Washing machine",
      "applianceOven": "Oven",
      "applianceAc": "Air conditioner",
      "applianceTv": "TV",
      "itemsSelectedTitle": "What you're moving",
      "addAnotherItem": "Add another item",
      "addToLoad": "Add to the load",
      "saveEdits": "Save changes",
      "dimensionsToggle": "Add sizes",
      "dimensionsHint": "If the piece is big or unusually sized, add its measurements so we pick the right vehicle",
      "loadingHelpFee": "EGP 100",
      "hintAddItem": "Add at least one item",
      "hintPickupAddress": "Enter the pickup and delivery addresses",
      "hintChooseTime": "Choose a time that suits you",
      "stepCounterCompact": "{step} of {total}",
      "bookingStepItems": "Items",
      "bookingStepAddresses": "Addresses",
      "bookingStepSchedule": "Schedule",
      "bookingStepPrice": "Price",
      "actionToAddresses": "Continue to addresses",
      "actionPickTime": "Choose the time",
      "actionSeePrice": "See the price",
      "appName": "MOVZI",
      "appTagline": "You Book. We Move.",
      "roleShipper": "I'm sending something",
      "roleDriver": "I'm a driver",
      "continueLabel": "Continue",
      "back": "Back",
      "capturePreviewTitle": "The photo you took",
      "captureUse": "Use this photo",
      "captureRetake": "Take it again",
      "captureDeniedTitle": "The camera is blocked for this app",
      "captureDeniedBody": "On your phone: Settings / Apps / MOVZI / Permissions / Camera / Allow. Then come back and take the photo again.",
      "captureNoCameraTitle": "No camera available",
      "captureNoCameraBody": "This phone is not offering a camera. Pick the photo from the gallery instead.",
      "captureFailedTitle": "The photo was not captured",
      "captureFailedBody": "Try again. If it keeps failing, close the app, open it and take another photo.",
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
      "otpLabel": "6-digit code",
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
      "devCodeNotice": "Demo sign-in code: {code}",
      "nameLabel": "Your name",
      "nameHint": "Mohamed Adel",
      "signInAsDriver": "Work as a driver",
      "signInAsShipper": "Book a move",
      "driverSignInHint": "Follow your move, record the delivery and review your dues.",
      "shipperHomeTitle": "Book a new move",
      "shipperGreeting": "Hello, {name}",
      "newMove": "New move",
      "newMoveBody": "Photos, two addresses, a price in a minute.",
      "activeMove": "Active move",
      "requestedMove": "Your request",
      "noActiveMove": "No move in progress",
      "noActiveMoveBody": "When you book, you can follow the van here.",
      "recentMoves": "Recent moves",
      "seeAll": "See all",
      "priceFrom": "From {amount}",
      "stepOf": "Step {step} of {total}",
      "stepWhat": "What are you moving?",
      "stepWhere": "From where, to where?",
      "stepWhen": "When?",
      "stepPrice": "Your vehicle and price",
      "stepConfirm": "Confirm the booking",
      "whatTitle": "What are you moving?",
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
      "photosTitle": "Photos (optional)",
      "photosSubtitle": "One clear photo of the largest item is enough",
      "addPhoto": "Take a photo",
      "photosCount": "{count} of 4 added",
      "needsLoadingHelp": "I need help loading",
      "needsLoadingHelpHint": "Adds 100 EGP. The driver brings a second pair of hands.",
      "stairsLabel": "Floors with stairs",
      "stairsHint": "Ground floor is 0. Each floor after the first adds 40 EGP.",
      "whereTitle": "From where, to where?",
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
      "whenNowHint": "We start looking for a driver right away.",
      "whenScheduled": "Pick a time",
      "whenRow": "Time",
      "whenScheduledHint": "Pick the pickup day and time.",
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
      "whyThisVehicleBody": "Your load is about {volume} cubic metres and {weight} kg. A {vehicle} carries up to {capacity} cubic metres and {payload} kg, so it fits.",
      "changeVehicle": "Change the vehicle",
      "vehicleCapacity": "{payload} kg · {volume} cubic metres",
      "stageRequested": "Requested",
      "stageComingToPickup": "Coming to pick up",
      "stageOnTheWay": "On the way",
      "stageDelivered": "Delivered",
      "stageReceived": "Received",
      "stageRequestedShort": "Request",
      "stageComingToPickupShort": "Pickup",
      "stageOnTheWayShort": "On the way",
      "stageDeliveredShort": "Delivery",
      "stageReceivedShort": "Receipt",
      "stageAwaitingReceipt": "Waiting for receipt confirmation",
      "stageClosedUnconfirmed": "Closed without customer confirmation",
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
      "viewTracking": "Track move",
      "trackingTitle": "Track your move",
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
      "statusDelivered": "Driver recorded delivery",
      "statusCompleted": "Move complete",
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
      "statusDriverRecorded": "The driver recorded the delivery",
      "statusDriverRecordedBody": "Check the delivery photos.",
      "cancelReturnLabel": "The goods",
      "cancelReturnOpen": "Going back to the pickup with the driver",
      "cancelReturnDone": "Back at the pickup",
      "rebookedFrom": "Started from move {ref}",
      "rebookAction": "Book another move",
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
      "cancelJobBody": "Cancellation is free before arrival, 10% at pickup and the full fare after loading.",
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
      "deliveryConfirmHeader": "Confirm receipt",
      "deliveryPhotosCount": "{count} photos",
      "deliveryVerifiedBadge": "Verified with the delivery code",
      "deliveryDestinationLabel": "Destination",
      "deliveryTimeLabel": "Delivered at",
      "deliveryTotalLabel": "Move total",
      "paymentStatusLabel": "Payment",
      "paymentStatusPaid": "Paid",
      "paymentStatusNotRecorded": "Not recorded yet",
      "paymentStatusCollected": "Collected",
      "paymentStatusPartial": "Collected {paid} of {due}",
      "moveRefLabel": "Move",
      "copyReference": "Copy the reference",
      "referenceCopied": "Reference copied",
      "confirmReceiptPrimary": "Confirm receipt",
      "confirmReceiptDialogTitle": "Confirm you received the move",
      "confirmReceiptDialogBody": "Make sure everything arrived complete and in good condition before you confirm.",
      "confirmReceiptFailed": "We could not record the confirmation just now. Try again.",
      "reviewAgain": "Look again",
      "rateAction": "Rate the driver",
      "receiptConfirmedTitle": "Receipt confirmed",
      "receiptConfirmedBody": "Thanks for confirming your goods arrived.",
      "deliveryConfirmBody": "Check the photos, then confirm you have the goods",
      "deliveryConfirmState": "The driver marked it delivered",
      "confirmReceipt": "Yes, it arrived",
      "reportProblem": "Something went wrong",
      "proofPhotos": "Delivery photos",
      "deliveredAt": "Delivered {when}",
      "rateDriver": "Rate the driver",
      "ratingHeader": "Rate your move",
      "ratingSkip": "Skip",
      "ratingFeedback1": "Very bad experience",
      "ratingFeedback2": "We need to do better",
      "ratingFeedback3": "An average experience",
      "ratingFeedback4": "A good experience",
      "ratingFeedback5": "An excellent experience",
      "ratingTagsPositiveQ": "What did you like most?",
      "ratingTagsNeutralQ": "What could we improve?",
      "ratingTagsNegativeQ": "What went wrong?",
      "tagEasyContact": "Easy to reach",
      "tagPunctuality": "Keeping to the time",
      "tagManner": "How he treated me",
      "tagCare": "Looking after my things",
      "tagPrice": "The price",
      "tagCommunication": "Communication",
      "tagBookingEase": "Easy booking",
      "tagLateDriver": "The driver was late",
      "tagDamaged": "My things were damaged",
      "tagBadManner": "He was rude",
      "tagPriceIssue": "A problem with the price",
      "tagContactIssue": "Hard to reach anyone",
      "tagOtherIssue": "Something else",
      "ratingSupportTitle": "Is something still unresolved?",
      "ratingTitle": "How was the move?",
      "ratingSubtitle": "Your rating helps us improve the service.",
      "ratingCommentHint": "Add a comment?",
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
      "historyTitle": "My Moves",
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
      "kycTitle": "Activate driver account",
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
      "activeJobTitle": "Current move",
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
      "podOtpBody": "Ask the receiver for the delivery code shown in their app.",
      "podOtpHint": "4 digits",
      "podOtpVerify": "Check the code",
      "podOtpWrong": "That code is not right. Ask the receiver again.",
      "podOtpOk": "Delivery code verified",
      "podPhotosTitle": "Photograph it after handover",
      "podPhotosBody": "Clear shots of the load and where you left it.",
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
      "navJobs": "My Moves",
      "navActive": "My job",
      "navOffers": "Offers",
      "moveNow": "What are you moving today?",
      "paymentHistory": "Payment history",
      "paymentHistoryHint": "Completed moves and their payment methods",
      "routeHint": "Pickup and drop-off",
      "mapMissing": "Move location unavailable",
      "mapUnavailable": "The map is not available right now",
      "mapUnavailableBody": "The pickup and dropoff addresses are below. Try again when you have a connection.",
      "mapRetry": "Try again",
      "complaintAwaitingInfoTitle": "We are waiting for your reply",
      "complaintAwaitingInfoBody": "We need a little more from you.",
      "complaintAddInfoAction": "Send the information",
      "complaintInfoFieldLabel": "Write what was asked for",
      "complaintInfoAddPhoto": "Add a photo",
      "complaintInfoSend": "Send the information",
      "complaintInfoSent": "We have your reply and will carry on reviewing the complaint.",
      "complaintInfoSendFailed": "Your reply was not sent. Try again.",
      "opsCaseMoveRef": "Move {ref}",
      "opsCaseAssignedTo": "Assigned to",
      "opsCaseUnassigned": "Nobody yet",
      "opsCaseInfoRequested": "More information requested",
      "opsCaseWaitingOnCustomer": "The case is waiting for the customer.",
      "opsCaseRequestInfo": "Ask for more information",
      "opsCaseRequestInfoHint": "Say what you need from the customer. It reaches them in the app.",
      "opsCaseRequestInfoSend": "Send the request",
      "opsCaseRequestInfoSent": "The request was sent to the customer.",
      "opsCaseTakeCase": "Take the case",
      "opsCaseReleaseCase": "Put it back on the desk",
      "cashEarnings": "Net cash earnings",
      "pendingEarnings": "Pending earnings",
      "noPayments": "No completed trips yet",
      "otherCharge": "Other charges",
      "loginCodeError": "Check the 6-digit sign-in code or request another",
      "unreachable": "Can’t reach MOVZI",
      "notVerified": "Not verified",
      "photoAddHint": "Take a clear photo before saving",
      "tripCount": "Trips",
      "reloadMap": "Reload map",
      "lowRatingHint": "Describe the problem to help our team review the trip",
      "shipperSpentLabel": "Spent on moves",
      "shipperSpentHint": "Completed moves only",
      "shipperExpected": "Expected to pay",
      "shipperCompletedMoves": "Completed moves",
      "payCashShort": "Cash",
      "payOnlineShort": "Online",
      "deliveryDisputedState": "You reported a problem",
      "deliveryDisputedBody": "This move will not close until the dispute is resolved.",
      "cancelFeeBody": "Cancellation costs {amount}. This cannot be undone.",
      "driverCancelledTitle": "The move was cancelled",
      "driverCancelledBody": "The customer cancelled after loading. Your compensation is {amount}.",
      "cancelReasonRequired": "Say why you are cancelling first - the driver reads it",
      "driverCancelledReturn": "The goods go back to the pickup address: {address}, and that fee covers the trip.",
      "driverCancelledReturnNoAddress": "The goods go back to the pickup address you collected them from, and that fee covers the trip.",
      "shipperCancelledPaidTitle": "Cancelled - you paid {amount}",
      "shipperCancelledPaidBody": "That is the driver's compensation for the trip you had already loaded. The goods go back to the pickup address, and the fee covers that return trip.",
      "shipperCancelledReasonLabel": "What you wrote",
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
      "liveMovesCount": "You have {count} active moves",
      "liveMovesZero": "No active moves",
      "liveMovesOne": "You have 1 active move",
      "liveMovesTwo": "You have 2 active moves",
      "liveMovesFew": "You have {count} active moves",
      "liveMovesMany": "You have {count} active moves",
      "liveMovesOther": "You have {count} active moves",
      "waitingMovesZero": "No moves waiting for a driver",
      "waitingMovesOne": "1 move is still looking for a driver",
      "waitingMovesTwo": "2 moves are still looking for a driver",
      "waitingMovesFew": "{count} moves are still looking for a driver",
      "waitingMovesMany": "{count} moves are still looking for a driver",
      "waitingMovesOther": "{count} moves are still looking for a driver",
      "conditionNeedTwo": "Two photos at least, or the condition is not saved",
      "conditionPhotoRule": "{count} of 4 photos",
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
      "cancelPolicyBody": "Cancellation is free before arrival, 10% at pickup and the full fare after loading.",
      "confirmBookingAmount": "Book the move — {amount}",
      "aboutPct": "about {pct}",
      "refresh": "Refresh",
      "mapRouteDescription": "Route map from {from} to {to}",
      "itemRemoved": "Item removed",
      "photoRemoved": "Photo removed",
      "undo": "Undo",
      "statusAssignedToMe": "This move is yours",
      "disputeSheetTitle": "Report a problem",
      "disputeSubtitle": "Tell us what happened so we can help.",
      "disputeCategoryLabel": "What went wrong",
      "disputeCategoryRequired": "Pick a problem type first",
      "disputeCatDamaged": "Something was broken or scratched",
      "disputeCatMissing": "Something is missing",
      "disputeCatNotDelivered": "The goods never arrived",
      "disputeCatAmount": "A problem with the amount",
      "disputeCatDriver": "A problem with the driver",
      "disputeCatOther": "Something else",
      "disputeDetailsLabel": "The details",
      "disputeDetailsHint": "Tell us what happened in detail...",
      "disputePhotosTitle": "Add photos of the problem",
      "disputePhotosHelp": "Photos help us understand the problem faster.",
      "disputeSuccessTitle": "We received your report",
      "disputeSuccessBody": "You can follow its status in Complaints.",
      "disputeFollowUpAction": "Follow the report",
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
      "opsOutcomeShipper": "Accept the complaint",
      "opsOutcomeShipperHint": "The shipper is compensated and the money leaves MOVZI's wallet.",
      "opsOutcomeDriver": "Reject the complaint",
      "opsOutcomeDriverHint": "No compensation. The driver's pay is unchanged.",
      "opsOutcomeSplit": "Split responsibility",
      "opsOutcomeSplitHint": "The compensation is shared: the amount you set goes to the shipper, the rest is MOVZI's.",
      "opsOutcomeNone": "Close with no compensation",
      "opsOutcomeNoneHint": "The complaint closes with no money moving, and the customer reads why.",
      "opsDisputePickOutcome": "Pick the outcome",
      "pickStars": "Pick a star rating first",
      "searchMovesHint": "Move number or address",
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
      "preflightTitle": "Check these first",
      "preflightCondition": "Pickup condition photos",
      "preflightLocation": "Location",
      "preflightCode": "Receiver code",
      "preflightOk": "Location available",
      "preflightMissing": "Add photos",
      "preflightChecking": "Checking…",
      "preflightCodeHint": "The receiver gives it to you",
      "openLocationSettings": "Open location settings",
      "podReceiverFallback": "The receiver",
      "podAgreement": "{name}, your signature means the load arrived and matches the booking.",
      "podCashToDriver": "You hand the driver {amount} in cash before you leave.",
      "podProblem": "Report a problem",
      "podProblemTitle": "The receiver will not accept the load or sign",
      "podProblemBody": "A delivery cannot be closed without a signature. Call the shipper; they decide what happens next.",
      "podProblemNoNumber": "This move has no shipper number.",
      "podSignFirst": "Sign in the box first, then confirm the delivery.",
      "myPayments": "My payments",
      "walletBalanceAround": "Before {before} · after {after}",
      "payoutStateRequested": "Withdrawal requested",
      "payoutStateProcessing": "Transferring",
      "payoutStatePaid": "Transferred",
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
      "payoutStateFailed": "Transfer failed",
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
      "receiptConfirmBody": "Confirming closes the move. If something is missing or damaged, tell us first from “Report a problem”.",
      "receiptConfirmYes": "Yes, I received it complete",
      "feedOfflineTitle": "We are not offering you moves right now",
      "photosUploadFailed": "{done} of {total} photos uploaded. Retry the rest before you confirm.",
      "photoUploaded": "Uploaded",
      "otpSendFailed": "Could not send the code. Try again.",
      "savedAddresses": "Saved addresses",
      "addressSaveTitle": "Keep these addresses?",
      "addressSaveBody": "They show up as shortcuts next time. Nothing is saved without asking you.",
      "addressSaveYes": "Keep them",
      "addressSaveNo": "Not now",
      "addressUseSaved": "Use the saved address {address}",
      "languageSwitchLabel": "Switch language",
      "authWelcomeTitle": "Welcome to MOVZI",
      "authMobileLabel": "Mobile number",
      "authMobileHint": "010 1234 5678",
      "authContinue": "Send the code",
      "authOtpTitle": "Verify your number",
      "authOtpSentTo": "We sent a {count}-digit code to",
      "authEditNumber": "Change number",
      "authResendIn": "You can request a new code in {clock}",
      "authResendNow": "Resend",
      "authResent": "A new code was sent",
      "authErrPhoneInvalid": "Enter a valid mobile number",
      "authErrPhoneShort": "The mobile number is incomplete",
      "authErrCodeWrong": "That code is not right, try again",
      "authErrCodeExpired": "That code has expired, request a new one",
      "authErrNetwork": "We can't reach the server right now. Check your connection and try again",
      "authErrTooMany": "Too many attempts. Wait a moment and try again",
      "authOtpBoxesLabel": "Code entry, {count} digits",
      "authTermsPrefix": "By continuing, you agree to the ",
      "authTerms": "Terms of Use",
      "authAnd": " and ",
      "authPrivacy": "Privacy Policy",
      "demoWaking": "Connecting…",
      "demoSlow": "The server did not answer in time. Try again in a moment",
      "demoFailed": "The demo account could not sign in. Try again",
      "pickupUnavailable": "Pickup address unavailable",
      "dropoffUnavailable": "Drop-off address unavailable",
      "movesTitle": "My Moves",
      "activeMovesTitle": "Your active moves",
      "searchNoResultsTitle": "No moves found",
      "searchNoResultsBody": "Try a different move number or address",
      "clearFilters": "Clear search and filters",
      "movesEmptyTitle": "No moves yet",
      "movesEmptyBody": "Book your first move and see the price before you confirm",
      "dateFilterTitle": "Choose a period",
      "dateFilterApply": "Apply",
      "dateFilterReset": "Reset",
      "newMoveShort": "New move",
      "reviewDelivery": "Review delivery",
      "myAccountTitle": "My Account",
      "accountGroup": "Account",
      "personalData": "Personal details",
      "editData": "Edit profile",
      "preferencesGroup": "Preferences",
      "notifications": "Notifications",
      "notificationsBody": "Move updates arrive here in the app",
      "paymentGroup": "Payment",
      "helpGroup": "Help and support",
      "aboutGroup": "About MOVZI",
      "aboutApp": "About the app",
      "logoutConfirmBody": "Are you sure you want to sign out?",
      "languageSheetTitle": "Choose language",
      "paymentsHistoryRow": "Payment history",
      "availabilityAvailableTitle": "Available for requests",
      "availabilityAvailableBody": "You'll see the moves available in your area",
      "availabilityPausedTitle": "Requests are paused",
      "availabilityPausedBody": "Turn requests on to start receiving work",
      "requestsAvailability": "Receiving requests",
      "requestsEnabled": "On",
      "requestsDisabled": "Off",
      "driverGreetingTitle": "Welcome, {name}",
      "driverGreetingPlain": "Welcome",
      "driverHomeTitle": "Home",
      "dailySummaryTitle": "Today",
      "dailyEarnings": "Today's earnings",
      "dailyMoves": "Moves completed",
      "dailyCash": "Cash collected",
      "homeReadyTitle": "Ready for a new move?",
      "homeReadyBody": "See what is available and pick one that suits you",
      "homeReadyAction": "See requests",
      "homeNoRequests": "No requests right now",
      "homeNoRequestsBody": "We refresh requests automatically",
      "homeOfflineTitle": "Start whenever you like",
      "homeOfflineBody": "Turn requests on to see the available moves",
      "homeOfflineAction": "Start receiving requests",
      "continueMove": "Continue the move",
      "activeMoveLabel": "Your active move",
      "nextDestination": "Your next stop",
      "openInMaps": "Open in maps",
      "copyAddress": "Copy address",
      "addressCopied": "Address copied",
      "contactSender": "Customer",
      "contactReceiver": "Receiver",
      "contactUnavailable": "Contact details appear after you accept the move",
      "callContact": "Call",
      "whatsappContact": "WhatsApp",
      "cashCollectPrompt": "Record what you collected before you close the delivery.",
      "cashCollectedAction": "I collected it",
      "cashProblemAction": "Problem with the cash",
      "cashConfirmTitle": "Confirm the collection",
      "cashConfirmBody": "Record that you collected {amount} from the receiver?",
      "cashRecordedCollected": "Collection recorded",
      "cashRecordedProblem": "Collection problem recorded",
      "cashCollectedLabel": "Collected",
      "cashOutstandingLabel": "Still outstanding",
      "cashProblemOpsNote": "Support will follow this up with the receiver.",
      "cashProblemTitle": "What happened?",
      "cashProblemRefused": "The receiver refused to pay",
      "cashProblemPartial": "They paid part of it",
      "cashProblemWrong": "They paid a different amount",
      "cashPartialLabel": "Amount collected, in EGP",
      "cashNoteLabel": "Say what happened",
      "cashNoteRequired": "Say what happened before recording the problem.",
      "cashPartialInvalid": "Enter an amount above zero and below the full price.",
      "cashProblemSend": "Record the problem",
      "cashRecordedSnack": "Collection recorded.",
      "appealTitle": "Appeal the decision",
      "appealIntro": "If you think the complaint decision is wrong you can appeal it once. The original decision stays exactly as it is, and the appeal is recorded beside it.",
      "appealReasonTitle": "Why you are appealing",
      "appealReasonHint": "Say in detail why the decision is wrong.",
      "appealReasonTooShort": "Write at least a sentence or two explaining the appeal.",
      "appealWindowNote": "You have {hours} hours from the decision to appeal.",
      "appealSend": "Send the appeal",
      "appealSent": "Appeal sent.",
      "appealUnderReview": "Under review again",
      "appealUpheld": "Reviewed: the decision stands",
      "appealOverturned": "Reviewed: the decision changed",
      "appealDecidedOn": "Decided {when}",
      "appealWindowClosed": "The {hours}-hour appeal window has closed. Contact support if you still disagree.",
      "appealAlreadyUsed": "You have used the one appeal on this complaint.",
      "appealNotResolved": "The complaint is still open and has not been decided.",
      "appealNoComplaint": "There is no complaint on this move to appeal.",
      "appealContactSupport": "Contact support",
      "appealSupportBody": "Support handles complaints past the appeal window. Send them the move number and they will go through it with you.",
      "cashToCollect": "Collect from the receiver",
      "collectCashShort": "Collect {amount}",
      "cashCodHint": "Cash on delivery",
      "yourEarnings": "Your earnings",
      "platformCommission": "MOVZI commission",
      "cargoPhotosTitle": "Cargo condition photos",
      "cargoPhotosCount": "{count} of {max} photos",
      "cargoPhotosHint": "Photograph the load before you load it",
      "cargoPhotosRecommended": "Two clear photos are best",
      "requestsTitle": "Available requests",
      "requestNew": "New request",
      "netEarnings": "You earn",
      "fareDetails": "Fare details",
      "tripTotal": "Move total",
      "acceptMove": "Accept the move",
      "requestDetails": "Details",
      "requestTaken": "Another driver took this request",
      "requestGone": "This request is no longer available",
      "acceptFailed": "We couldn't accept it. Try again",
      "enableRequestsFirst": "Turn requests on first",
      "sortNearest": "Nearest pickup",
      "sortHighest": "Highest earnings",
      "sortNewest": "Newest",
      "sortPickupTime": "By pickup time",
      "sortLabel": "Sort",
      "pickupDistance": "{distance} to pickup",
      "lastRefresh": "Updated {when}",
      "walletAvailableNow": "Available to withdraw {amount}",
      "groupMyData": "My details",
      "groupVehicleDocs": "Vehicle and documents",
      "groupEarnings": "Earnings and wallet",
      "groupWorkPrefs": "Work preferences",
      "workAreasTitle": "Working areas",
      "workAreasHint": "Choose where you accept requests. A move you have already accepted is not affected.",
      "workAreasAll": "All supported areas",
      "workAreasAllHint": "Requests from every supported area reach you.",
      "workAreasEmpty": "Choose at least one area.",
      "workAreasSaved": "Working areas saved.",
      "workAreasCount": "{count} areas",
      "groupAppSettings": "App settings",
      "groupHelpSupport": "Help and support",
      "groupPolicies": "Policies and app",
      "groupSession": "Session",
      "accountVerified": "Verified account",
      "accountUnderReview": "Under review",
      "accountNeedsUpdate": "Needs updating",
      "accountDocsRejected": "Documents rejected",
      "accountState": "Account status",
      "vehicleData": "Vehicle details",
      "plateNumber": "Plate number",
      "vehicleMissing": "Added at review",
      "plateMissing": "Added at review",
      "earningsHistory": "Earnings history",
      "commissionDueRow": "Commission due",
      "payoutRequestsRow": "Withdrawal requests",
      "helpCenter": "Help centre",
      "complaintsRow": "Complaints",
      "contactSupport": "Talk to us",
      "termsRow": "Terms of use",
      "privacyRow": "Privacy policy",
      "cancelPolicyRow": "Cancellation policy",
      "aboutRow": "About MOVZI",
      "aboutBody": "Version {version}",
      "problemCustomerSilent": "The customer is not answering",
      "problemReceiverMissing": "The receiver is not there",
      "problemWrongAddress": "The address is wrong",
      "problemLoading": "A problem loading",
      "problemDelivery": "A problem delivering",
      "problemPayment": "A problem with payment",
      "problemDamaged": "The goods were damaged",
      "problemOther": "Something else",
      "moveDetailsTitle": "Move details",
      "scheduledAtLabel": "Scheduled",
      "compensationRow": "Compensation",
      "walletWithdrawable": "Available to withdraw",
      "walletTotalBalance": "Wallet balance",
      "walletPendingWithdrawals": "Withdrawals in progress",
      "walletCommissionDue": "Commission due",
      "walletCashSection": "Cash and commission",
      "walletCashCollected": "Cash you collected",
      "walletCashNote": "Cash you take at the door is not added to the wallet balance",
      "walletSettleCommission": "Settle the commission",
      "walletHideAmounts": "Hide amounts",
      "walletShowAmounts": "Show amounts",
      "payoutChannelLabel": "Channel",
      "payoutSummaryAmount": "Amount",
      "payoutFees": "Fees",
      "payoutMinLabel": "Minimum",
      "payoutInvalidWallet": "That mobile wallet number is not valid",
      "payoutInvalidInstapay": "That InstaPay address is not valid",
      "payoutInvalidBank": "That account number is not valid",
      "payoutFailedTry": "We couldn't send the request. Try again",
      "statementTab": "Statement",
      "earningsTab": "Move earnings",
      "commissionSettleTitle": "Settle commission",
      "commissionSettleBody": "If you paid commission in cash, record it here. MOVZI confirms it arrived before the debt clears.",
      "commissionAmount": "Amount",
      "commissionMethod": "Paid by",
      "commissionSent": "Recorded. We confirm it arrived before it comes off the account.",
      "commissionCash": "Cash",
      "commissionTransfer": "Transfer",
      "payoutStateRejected": "Request rejected",
      "payoutOpenRequest": "A withdrawal of {amount} is already open",
      "entryCount": "{count} entries",
      "platformCommissionShort": "Commission {amount}",
      "payoutNoFee": "No fee",
      "opsTitle": "Operations",
      "opsNavKyc": "Drivers",
      "opsNavDisputes": "Cases",
      "opsNavReturns": "Returns",
      "opsSearchKyc": "Search by name, phone or plate",
      "opsSearchDisputes": "Search by move or customer",
      "opsSearchReturns": "Search by move or driver",
      "opsFilterAll": "All",
      "opsFilterPending": "Pending review",
      "opsFilterApproved": "Approved",
      "opsFilterRejected": "Rejected",
      "opsFilterOpen": "Open",
      "opsFilterResolved": "Resolved",
      "opsFilterMine": "My cases",
      "opsFilterUnassigned": "Unassigned",
      "opsFilterWaiting": "Awaiting return",
      "opsFilterReturned": "Returned",
      "opsSortOldest": "Oldest first",
      "opsSortNewest": "Newest first",
      "opsKycTitle": "Driver verification requests",
      "opsPendingCount": "{count} waiting",
      "opsEmptyKyc": "No verification requests waiting",
      "opsEmptySearch": "No matches",
      "opsEmptySearchBody": "Try another word, or change the filter",
      "opsColDriver": "Driver",
      "opsColPhone": "Phone",
      "opsColAction": "Action",
      "opsColMove": "Move",
      "opsColCustomer": "Customer",
      "opsColDate": "Date",
      "opsColReturnDest": "Return to",
      "opsColCancelled": "Waiting since",
      "opsOutstanding": "Waiting",
      "opsColCompensation": "Compensation",
      "opsReviewRequest": "Review request",
      "opsSectionDriver": "Driver",
      "opsSectionVehicle": "Vehicle",
      "opsPaperMissing": "Document missing",
      "opsApproveDriver": "Approve the driver",
      "opsApproveConfirmBody": "You have reviewed all of {name}'s papers? Approving lets them take work.",
      "opsReasonBlurry": "The image is not clear",
      "opsReasonExpired": "The document has expired",
      "opsReasonMismatch": "The details do not match",
      "opsReasonIncomplete": "The document is incomplete",
      "opsReasonPlate": "The plate is not readable",
      "opsReloadDoc": "Reload the document",
      "opsSubmittedAt": "Submitted {when}",
      "opsSubmittedLabel": "Submitted",
      "opsDisputesTitle": "Complaints",
      "opsOpenCount": "{count} open",
      "opsEmptyDisputes": "No open complaints",
      "opsComplaintKind": "Complaint about a move",
      "opsMoveValue": "Move value",
      "opsEvidenceCount": "{count} attachments",
      "opsReviewComplaint": "Review complaint",
      "opsPickCase": "Pick a complaint from the list",
      "opsComplaintReviewTitle": "Complaint on {ref}",
      "opsSettlementLine": "{amount} to {to}",
      "opsDisputeNoteBothSides": "Both sides read this note with the decision.",
      "opsPickOutcome": "Pick an outcome first",
      "opsReturnsTitle": "Returns",
      "opsReturnCounts": "{open} awaiting return · {closed} returned",
      "opsEmptyReturns": "No returns waiting",
      "opsPickReturn": "Pick a return from the list",
      "opsReturnWaiting": "Awaiting return",
      "opsReturnDone": "Returned",
      "opsReturnDetails": "View details",
      "opsRecordReturn": "Record the return",
      "opsRecordReturnBody": "Record that the load is back with its owner. This closes the return for both sides.",
      "opsReturnReceiver": "Received by",
      "opsReturnNote": "Note",
      "opsReturnRecorded": "Return recorded",
      "opsReturnDetailTitle": "Return on {ref}",
      "opsReturnRoute": "Addresses",
      "opsReturnMoney": "Money",
      "opsCancelCharge": "Cancellation charge",
      "opsCompensationState": "Compensation state",
      "opsPlatformFee": "MOVZI share",
      "opsReturnTimeline": "Timeline",
      "opsPickedUp": "Loaded at",
      "opsCancelledAt": "Cancelled at",
      "opsReturnedAt": "Returned at",
      "opsCompOwed": "Owed",
      "opsCompCollected": "Collected",
      "opsCompNotDue": "Not due",
      "opsColPlate": "Plate",
      "opsColOutstanding": "Waiting",
      "galleryShort": "Gallery",
      "opsNavAppeals": "Appeals",
      "opsAppealsSearch": "Search by move or customer",
      "opsAppealsEmptyTitle": "No appeals waiting",
      "opsAppealsEmptyBody": "Every appeal has been reviewed. New ones land here as soon as a customer raises one.",
      "opsAppealsLoadMore": "Show more",
      "opsAppealsShownOf": "{shown} of {total}",
      "opsAppealsOpenTab": "Waiting",
      "opsAppealsDecidedTab": "Reviewed",
      "opsAppealsAllTab": "All",
      "opsAppealReasonLabel": "Why they appealed",
      "opsAppealOriginalLabel": "The decision being appealed",
      "opsAppealAppellant": "Raised by",
      "opsAppealUphold": "Keep the decision",
      "opsAppealOverturn": "Change the decision",
      "opsAppealNoteLabel": "Decision note",
      "opsAppealNoteHint": "What will the customer be told?",
      "opsAppealSettlementLabel": "Settlement (optional)",
      "opsAppealSettlementHint": "Amount in EGP",
      "opsAppealSubmit": "Send the decision",
      "opsAppealDecided": "Decision recorded.",
      "opsAppealSelfReview": "You took the original decision. Someone else should review this one.",
      "opsAppealNoteRequired": "Say why the decision is changing.",
      "opsAppealSettlementBad": "Enter a valid amount.",
      "driverPrefsTitle": "Navigation and alerts",
      "driverPrefsIntro": "These choices stay on this phone, not on the account. They work without a signal.",
      "driverPrefsNav": "Navigation app",
      "driverPrefsNavSystem": "Open the phone's default",
      "driverPrefsNavGoogle": "Google Maps",
      "driverPrefsNavWaze": "Waze",
      "driverPrefsNavApple": "Apple Maps",
      "driverPrefsSound": "Notification sound",
      "driverPrefsSoundDefault": "The usual alert",
      "driverPrefsSoundBell": "Bell",
      "driverPrefsSoundShort": "Short chime",
      "driverPrefsSoundSilent": "Silent",
      "driverPrefsLocalNote": "Change them here any time. If the app is removed, these go back to the default.",
      "driverPrefsRow": "Navigation and alert sound",
      "opsAppealOverturnNote": "Changing the decision records a settlement on the move, and both the customer and the driver are told.",
      "opsShownOf": "{shown} of {total}",
      "opsLoadMore": "Show more",
      "opsRequestsCount": "{n} requests",
      "opsPageSize": "Rows per page",
      "moveProblem": "Something wrong with this move?",
      "disputeFollowUp": "Follow the complaint",
      "helpIntro": "How can we help?",
      "helpSearchHint": "Search your question...",
      "helpNoResults": "No results found",
      "helpContactSupport": "Contact support",
      "helpStillNeed": "Need help?",
      "helpTeamCanHelp": "The MOVZI team answers here.",
      "helpQuickMoves": "My moves",
      "helpQuickComplaints": "Complaints",
      "helpReadCancellation": "Read the cancellation rules",
      "helpGoToAccount": "Open my account",
      "helpCatBooking": "Booking",
      "helpCatPricing": "Price",
      "helpCatCancellation": "Cancellation",
      "helpCatDelivery": "Delivery",
      "helpCatAccount": "Account",
      "contactTitle": "Talk to us",
      "contactIntro": "Pick what fits from the list below.",
      "contactAbout": "About move {ref}",
      "contactComplaintTitle": "Complaint about a move",
      "contactComplaintBody": "Open the move and tap “Report a problem”. The complaint arrives with the move's details and is followed up under “Complaints”.",
      "contactOpenComplaints": "Open complaints",
      "contactHelpTitle": "Common questions",
      "contactHelpBody": "Booking, price, cancellation and delivery: the answers are all in the help centre.",
      "contactOpenHelp": "Open the help centre",
      "contactNumberTitle": "Can't sign in to your account?",
      "contactNumberBody": "Your number is your account. To change it, open “Account”, then “Change phone number”: we send a code to the new number and the old one keeps working until you confirm.",
      "contactOpenAccount": "Open my account",
      "contactEmailTitle": "Email",
      "contactHoursTitle": "Support hours",
      "entryPayoutWithdrawal": "Withdrawal",
      "walletStatementNote": "Your balance is the fares that reached the wallet, minus what you withdrew. Cash-move commission comes off your next payout.",
      "statementWalletSection": "Wallet",
      "statementWalletNote": "Fares that reached the wallet, minus withdrawals and deductions.",
      "statementWalletTotal": "Wallet balance",
      "statementCashSection": "Cash in hand",
      "statementCashNote": "Cash fares you collected, minus the commission owed on them.",
      "statementCashNet": "Net cash in hand",
      "disputeSuccessRefHint": "This is the move your report is on. Quote it if you talk to support; it is how we find your complaint.",
      "kycWelcomeTitle": "Work with Movzi",
      "kycWelcomeBody": "Finish your details and upload the required documents so we can review your account.",
      "kycReadyToSend": "Everything is in. Review it and send.",
      "kycOpenCamera": "Open the camera",
      "kycFromGallery": "Choose from the gallery",
      "kycReviewPhoto": "Review the photo",
      "kycViewPhoto": "View it",
      "kycReplacePhoto": "Replace it",
      "kycDeletePhoto": "Delete it",
      "kycCaptureHint": "Photograph the document",
      "kycPurpose": "We review your details and documents before you can take moves.",
      "kycBarIncomplete": "Finish the missing documents to send them.",
      "kycFrameGuide": "Keep the whole document in frame.",
      "kycReflectionGuide": "Make sure the details are clear and there is no glare.",
      "preflightReady": "Photos added",
      "podPhotosRule": "Two at least; four is the most.",
      "podPhotoTipsTitle": "For clearer photos",
      "podPhotoTip1": "The whole load in frame",
      "podPhotoTip2": "Make sure the light is good",
      "podPhotoTip3": "Keep the drop-off spot visible",
      "podContinueToSignature": "Continue to signature",
      "podReviewTitle": "Review the delivery",
      "podCheckCode": "Delivery code verified",
      "podCheckPhotos": "Delivery photos uploaded",
      "podCheckSignature": "Recipient signature",
      "podCheckCash": "Cash collected",
      "podReviewPhotos": "Review the photos",
      "podCashDueTitle": "To collect",
      "podCashDueBody": "Take the amount from the recipient before you close the job.",
      "podCashYes": "Yes, I took the full amount",
      "podCashNotYet": "Not yet",
      "podCashDone": "Cash collected",
      "podCashRequired": "Record the cash collection before you close the job.",
      "podFinalConfirmTitle": "Close the job?",
      "podFinalConfirmBody": "Make sure you handed the goods over and recorded the proof this delivery needs.",
      "podFinalConfirmReview": "Check again",
      "podSignHere": "Sign here with your finger",
      "podUndo": "Undo",
      "podHandOver": "Hand the phone to the recipient",
      "recipientTitle": "Receiving this delivery",
      "recipientGreeting": "Hello {name}",
      "recipientBody": "Check your goods and make sure they arrived before you sign.",
      "recipientMeaning": "Your signature means the shipment arrived. If something is wrong, report it before you sign.",
      "recipientPay": "To pay",
      "recipientConfirm": "Received",
      "recipientBack": "Back",
      "podSignatureRetake": "Have him sign again",
      "podSignatureRecorded": "Signature recorded",
      "podReturnPhone": "Hand the phone back to the driver.",
      "podSuccessTitle": "Delivery recorded",
      "podSuccessPending": "Waiting for the customer to confirm receipt.",
      "podSuccessCash": "Cash you collected",
      "podSuccessEarnings": "Your earnings",
      "podSuccessCommission": "Platform commission",
      "podSuccessNearby": "See nearby jobs",
      "podSuccessDetails": "Job details",
      "podSuccessRef": "Job reference",
      "podSuccessNoEarnings": "Earnings are worked out when the delivery closes.",
      "complaintsTitle": "Complaints",
      "complaintsEmptyTitle": "No complaints",
      "complaintsEmptyBody": "If something goes wrong with a move, report it from the delivery page and it will appear here.",
      "complaintOpen": "Under review",
      "complaintResolved": "Decided",
      "complaintRaisedOn": "Raised {date}",
      "complaintOutcome": "Decision: {outcome}",
      "complaintOutcomeShipper": "Your complaint was upheld",
      "complaintOutcomeDriver": "Your complaint was not upheld",
      "complaintOutcomeSplit": "Decision: split",
      "complaintOutcomeNone": "No action needed",
      "phoneChangeCurrent": "Your current number",
      "phoneChangeKeep": "Your current number stays live until you confirm the new one.",
      "phoneChangeSendCode": "Send the verification code",
      "phoneChangeVerifyTitle": "Confirm the new number",
      "phoneChangeSentTo": "We sent the code to this number",
      "phoneChangeChangeNumber": "Change the number",
      "phoneChangeSame": "That is already your number.",
      "phoneChangeSuccess": "Your mobile number has been changed",
      "phoneChangeKept": "Your moves, wallet, addresses and complaints all stay as they are.",
      "opsCaseReference": "Application reference",
      "opsDriverReference": "Driver reference",
      "opsDecisionTitle": "Decision",
      "opsNoPapers": "This application carries no papers at all, so it cannot be approved. Reject it with a reason, or have the driver upload them first.",
      "opsMissingPapers": "Missing from this application: {papers}",
      "opsApproveBlocked": "This account cannot be approved before every required document has been reviewed.",
      "opsApproveBlockedCount": "{count} document(s) still need review or correction.",
      "opsCaseRoute": "Move",
      "opsCaseMoveState": "Move state",
      "opsEvidenceDriverSide": "What the driver photographed",
      "opsEvidenceCustomerSide": "What the customer sent",
      "opsEvidenceTitle": "Evidence",
      "opsEvidenceBefore": "Before loading",
      "opsEvidenceAfter": "After delivery",
      "opsEvidenceSignature": "Recipient signature",
      "opsEvidenceCodeOk": "Delivery code verified",
      "opsEvidenceCodeMissing": "No delivery was recorded, so no code was verified",
      "opsEvidenceNotCaptured": "The system holds no photos for this moment. That is not the same as the driver skipping them.",
      "opsEvidenceNone": "No photos.",
      "opsEvidenceCash": "Cash collection",
      "opsCashCollected": "{amount} collected",
      "opsCashPartial": "Part payment: {amount}",
      "opsCashRefused": "The recipient refused to pay",
      "opsCashWrong": "The amount collected was wrong",
      "opsTimelineTitle": "Move timeline",
      "opsTimelineEmpty": "No events recorded on this move.",
      "evCreated": "Move created",
      "evAccepted": "Driver accepted",
      "evDispatched": "Driver set off",
      "evAtDropoff": "Reached the drop-off",
      "evOtp": "Delivery code verified",
      "evDelivered": "Delivery recorded",
      "evCompleted": "Move closed",
      "evCancelled": "Move cancelled",
      "evDisputeRaised": "Complaint raised",
      "evDisputeResolved": "Complaint decided",
      "evShipperConfirmed": "Customer confirmed receipt",
      "evReturned": "Goods returned",
      "opsReturnStateTitle": "Return state",
      "opsReturnStateHeld": "The goods are still with the driver",
      "opsReturnStateReturned": "The return was recorded",
      "opsReturnStateNotPicked": "Cancelled before pickup, so there is nothing to return",
      "opsReturnProof": "Return photo",
      "opsReturnProofMissing": "No photo was recorded with the return.",
      "opsReturnBadgeNone": "Cancelled before pickup",
      "complaintsSubtitle": "Follow your reports and see the latest on each one.",
      "complaintFilterAll": "All",
      "complaintFilterOpen": "Under review",
      "complaintFilterResolved": "Resolved",
      "complaintFilterAppealed": "Appeals",
      "complaintsEmptyAction": "View my moves",
      "complaintAboutMove": "Complaint about move {ref}",
      "complaintUpdated": "Updated {when}",
      "complaintNeedsAction": "Needs your decision: you can appeal this result.",
      "complaintAwaitingDecision": "Waiting for the MOVZI team's decision.",
      "complaintDetailTitle": "Complaint details",
      "complaintStatusOpenSummary": "Your complaint is under review",
      "complaintStatusOpenBody": "The MOVZI team is going through what went wrong.",
      "complaintTimelineTitle": "Complaint progress",
      "complaintOriginalTitle": "What you reported",
      "complaintResolutionTitle": "The result",
      "complaintDecidedOn": "Decided {date}",
      "complaintCompensationApproved": "Compensation approved",
      "complaintCompensationPaid": "Paid",
      "complaintCompensationPending": "Not paid yet",
      "complaintNoCompensation": "This decision carries no compensation.",
      "complaintAppealButton": "Appeal the decision",
      "complaintAppealHint": "If something in the decision still needs a second look, you can appeal.",
      "complaintAppealDeadline": "You have until {date}. One appeal only.",
      "complaintAppealRaised": "Your appeal is in, and it is being reviewed.",
      "complaintAppealUpheld": "The appeal was reviewed and the decision stands.",
      "complaintAppealOverturned": "The appeal was reviewed and the decision changed.",
      "complaintStepRaised": "We received the complaint",
      "complaintStepOpened": "Review started",
      "complaintStepResolved": "Final decision",
      "complaintStepSettlement": "Compensation approved",
      "complaintStepAppealRaised": "We received your appeal",
      "complaintStepAppealDecided": "Appeal decision",
      "complaintStepDecisionPending": "Final decision",
      "complaintStepPending": "Not yet",
      "complaintViewMove": "Open the move",
      "complaintPhotosTitle": "Complaint photos",
      "bizChoiceTitle": "What will you use MOVZI for?",
      "bizChoiceIntro": "Pick the account that fits, and you can add another one at any time.",
      "bizChoicePersonalTitle": "Personal account",
      "bizChoicePersonalBody": "Move your home furniture, your appliances, or anything else.",
      "bizChoiceBusinessTitle": "Business account",
      "bizChoiceBusinessBody": "Run your cargo moves, track orders and manage your team in one place.",
      "bizChoiceContinue": "Continue",
      "bizChoiceHaveAccount": "Already have an account? Sign in",
      "bizChoiceDriverLink": "Want to drive with MOVZI?",
      "bizOnboardingStep1": "Your details",
      "bizOnboardingStep2": "Tell us about your business",
      "bizOnboardingStep3": "How much moving do you need?",
      "bizOnboardingName": "Full name",
      "bizOnboardingPhone": "Verified mobile number",
      "bizOnboardingEmail": "Email (optional)",
      "bizOnboardingBusinessName": "Business name",
      "bizOnboardingCategory": "Business category",
      "bizOnboardingGovernorate": "Governorate",
      "bizOnboardingArea": "Area",
      "bizOnboardingAddress": "Main branch address",
      "bizOnboardingVolume": "Expected monthly volume",
      "bizOnboardingCargo": "What you usually move",
      "bizOnboardingBranches": "How many branches or warehouses",
      "bizOnboardingCreate": "Create business account",
      "bizOnboardingNext": "Next",
      "bizOnboardingBack": "Back",
      "bizOnboardingSkip": "Skip",
      "bizOnboardingFailed": "We could not create the account. Try again.",
      "bizCatFurniture": "Furniture",
      "bizCatAppliances": "Appliances",
      "bizCatWholesale": "Wholesale",
      "bizCatEcommerce": "E-commerce",
      "bizCatFactory": "Factories",
      "bizCatWarehouse": "Warehousing",
      "bizCatEquipment": "Equipment",
      "bizCatOther": "Something else",
      "bizVol1to5": "1 to 5 moves",
      "bizVol6to20": "6 to 20 moves",
      "bizVol21to50": "21 to 50 moves",
      "bizVol51to100": "51 to 100 moves",
      "bizVol100plus": "More than 100 moves",
      "bizVolUnknown": "Not sure yet",
      "bizNavHome": "Home",
      "bizNavShipments": "Shipments",
      "bizNavNew": "New",
      "bizNavReports": "Reports",
      "bizNavCompany": "Company",
      "bizNavBranches": "Branches",
      "bizNavCustomers": "Customers",
      "bizNavTemplates": "Templates",
      "bizNavTeam": "Team",
      "bizNavSettings": "Settings",
      "bizNavSupport": "Support",
      "bizDashboardTodayShipments": "Today's moves",
      "bizDashboardInProgress": "In progress",
      "bizDashboardDelivered": "Delivered",
      "bizDashboardSpent": "Transport cost",
      "bizDashboardEstimated": "Estimated on live moves",
      "bizDashboardNewMove": "Book a new move",
      "bizDashboardAllBranches": "All branches",
      "bizDashboardQuickNew": "New move",
      "bizDashboardQuickRepeat": "Order again",
      "bizDashboardQuickAddresses": "Addresses",
      "bizDashboardQuickTemplates": "Templates",
      "bizDashboardActive": "Live shipments",
      "bizDashboardAttention": "Needs your attention",
      "bizDashboardTotalShipments": "Total shipments",
      "bizDashboardSpentActual": "Actual spend",
      "bizDashboardEstimateLine": "Estimated for active shipments: {amount}",
      "bizDashboardSwitch": "Switch",
      "bizDashboardBranchFilter": "Branch",
      "bizDashboardQuickCustomers": "Customers",
      "bizDashboardQuickBranches": "Branches",
      "bizShipmentTrack": "Track shipment",
      "bizShipmentResponsible": "Responsible employee",
      "bizShipmentReassign": "Change who is responsible",
      "bizShipmentReassignPick": "Choose the responsible employee",
      "bizShipmentCode": "Delivery code",
      "bizShipmentCodeShow": "Show the code",
      "bizShipmentCodeHint": "The code belongs to the recipient. Use it only if you need to help them complete the delivery.",
      "bizShipmentConfirm": "Confirm receipt for the company",
      "bizShipmentConfirmedBy": "Receipt confirmed by {name}",
      "bizShipmentNeedsReassign": "This shipment needs a new responsible employee",
      "bizShipmentRoute": "Shipment route",
      "bizShipmentFrom": "From",
      "bizShipmentTo": "to",
      "bizShipmentDriver": "Driver",
      "bizShipmentNoDriver": "No driver assigned yet",
      "bizShipmentPayment": "Who pays",
      "bizShipmentPaymentCompany": "The company",
      "bizShipmentPaymentRecipient": "The recipient",
      "bizShipmentDetails": "Shipment details",
      "bizDashboardReassignAlert": "{n} shipments need a new responsible employee",
      "bizDashboardReassignAlertOne": "One shipment needs a new responsible employee",
      "bizDashboardReassignAction": "Assign someone",
      "bizShipmentNoResponsible": "No responsible employee",
      "bizShipmentReference": "MOVZI reference",
      "bizShipmentOrderRef": "Company order",
      "bizAttentionOpen": "Open",
      "bizDashboardEmptyTitle": "Ready for your first move?",
      "bizDashboardEmptyBody": "Add your first order and we will find the right vehicle.",
      "bizDashboardEmptyAction": "Book the first move",
      "bizAttentionDelayed": "Delayed move",
      "bizAttentionScheduled": "Scheduled soon",
      "bizAttentionComplaint": "Open complaint",
      "bizAttentionInfo": "Information needed",
      "bizShipmentsTitle": "Company shipments",
      "bizShipmentsSearch": "Search order number or recipient",
      "bizShipmentsFilterAll": "All",
      "bizShipmentsFilterActive": "Live",
      "bizShipmentsFilterDone": "Finished",
      "bizShipmentsFilterCancelled": "Cancelled",
      "bizShipmentsEmpty": "No shipments in this filter",
      "bizShipmentsTrack": "Track",
      "bizShipmentsRepeat": "Order again",
      "bizShipmentsCancel": "Cancel shipment",
      "bizShipmentsCancelReason": "Reason for cancelling",
      "bizShipmentsOrderRef": "Order number",
      "bizShipmentsBranch": "Branch",
      "bizShipmentsCost": "Transport cost",
      "bizShipmentsBy": "Booked by",
      "bizShipmentsLoadMore": "Load more",
      "bizWorkspaceTitle": "Switch account",
      "bizWorkspacePersonal": "Personal account",
      "bizWorkspaceCreate": "Create a business account",
      "bizWorkspaceSwitchFailed": "We could not switch. Try again.",
      "bizInvitationsTitle": "Invitations",
      "bizInvitationAccept": "Accept",
      "bizInvitationReject": "Reject",
      "bizRoleOwner": "Owner",
      "bizRoleManager": "Manager",
      "bizRoleUnknown": "Role unknown",
      "bizCountBranchesZero": "No branches",
      "bizCountBranchesOne": "1 branch",
      "bizCountBranchesTwo": "2 branches",
      "bizCountBranchesFew": "{n} branches",
      "bizCountBranchesMany": "{n} branches",
      "bizCountCustomersZero": "No customers",
      "bizCountCustomersOne": "1 customer",
      "bizCountCustomersTwo": "2 customers",
      "bizCountCustomersFew": "{n} customers",
      "bizCountCustomersMany": "{n} customers",
      "bizCountTemplatesZero": "No templates",
      "bizCountTemplatesOne": "1 template",
      "bizCountTemplatesTwo": "2 templates",
      "bizCountTemplatesFew": "{n} templates",
      "bizCountTemplatesMany": "{n} templates",
      "bizCountMembersZero": "No members",
      "bizCountMembersOne": "1 member",
      "bizCountMembersTwo": "2 members",
      "bizCountMembersFew": "{n} members",
      "bizCountMembersMany": "{n} members",
      "bizCountShipmentsZero": "No shipments",
      "bizCountShipmentsOne": "1 shipment",
      "bizCountShipmentsTwo": "2 shipments",
      "bizCountShipmentsFew": "{n} shipments",
      "bizCountShipmentsMany": "{n} shipments",
      "bizMonth1": "Jan",
      "bizMonth2": "Feb",
      "bizMonth3": "Mar",
      "bizMonth4": "Apr",
      "bizMonth5": "May",
      "bizMonth6": "Jun",
      "bizMonth7": "Jul",
      "bizMonth8": "Aug",
      "bizMonth9": "Sep",
      "bizMonth10": "Oct",
      "bizMonth11": "Nov",
      "bizMonth12": "Dec",
      "bizTimeAm": "AM",
      "bizTimePm": "PM",
      "bizRoleDispatcher": "Dispatcher",
      "bizRoleAccountant": "Accountant",
      "bizRetry": "Try again",
      "bizSave": "Save",
      "bizCancel": "Cancel",
      "bizAdd": "Add",
      "bizClose": "Close",
      "bizLoading": "Loading…",
      "bizNoPermission": "Your role cannot do this",
      "bizStatusQuoted": "Quoted",
      "bizStatusRequested": "Waiting for a driver",
      "bizStatusAssigned": "Driver assigned, before pickup",
      "bizStatusEnRoute": "Driver heading to pickup",
      "bizStatusAtPickup": "Driver at pickup",
      "bizStatusLoaded": "Loaded",
      "bizStatusInTransit": "On the way to delivery",
      "bizStatusAtDropoff": "Waiting for delivery confirmation",
      "bizStatusDelivered": "Delivered",
      "bizStatusCompleted": "Completed",
      "bizStatusCancelled": "Cancelled",
      "bizStatusExpired": "Expired",
      "bizStatusDisputed": "Under review",
      "bizCostHidden": "Cost hidden for your role",
      "bizNewTitle": "New shipment",
      "bizNewStepOne": "Step 1 of 3 · From and to",
      "bizNewStepTwo": "Step 2 of 3 · Cargo",
      "bizNewStepThree": "Step 3 of 3 · Price",
      "bizNewStepLabel": "Step {n} of 3",
      "bizNewStepOneName": "Pickup and delivery",
      "bizNewStepTwoName": "What is moving",
      "bizNewStepThreeName": "Price and confirmation",
      "bizNewChange": "Change",
      "bizNewChooseBranch": "Choose the pickup branch",
      "bizNewChooseCustomer": "Choose a customer",
      "bizNewNewCustomer": "New customer",
      "bizNewSearchCustomer": "Search by name or phone",
      "bizNewNoMatch": "Nothing matches",
      "bizNewSelectedCustomer": "Customer",
      "bizNewContact": "Contact",
      "bizNewPickup": "Pickup from",
      "bizNewNoBranches": "No branches yet. Add one from the Branches page.",
      "bizNewPickBranch": "Pick the branch you are loading from",
      "bizNewSavedCustomers": "Saved customers",
      "bizNewDelivery": "Delivery",
      "bizNewReceiverName": "Recipient name",
      "bizNewReceiverPhone": "Recipient phone",
      "bizNewAddress": "Detailed address",
      "bizNewArea": "Area",
      "bizNewReceiverRequired": "Add the recipient name and number",
      "bizNewAreaRequired": "Choose the delivery area",
      "bizNewSaveCustomer": "Save the customer",
      "bizNewOrderInfo": "Order details",
      "bizNewDriverNote": "Instructions for the driver",
      "bizNewInternalNote": "Internal company notes",
      "bizNewCargo": "Cargo",
      "bizNewCustomCargo": "Custom cargo",
      "bizNewPieces": "{count} pieces",
      "bizNewLoadingHelp": "Loading help needed",
      "bizNewPrice": "Get the price",
      "bizNewQuote": "Vehicle and price",
      "bizNewKm": "km",
      "bizNewOverflow": "This load is larger than any available vehicle.",
      "bizNewPayment": "Who pays for the transport?",
      "bizNewPayCompany": "The company",
      "bizNewPayRecipient": "The recipient",
      "bizNewConfirm": "Confirm the booking",
      "bizCargoBoxes": "Boxes",
      "bizLoadFailed": "We could not load this",
      "bizLoadFailedBody": "Check your connection and try again.",
      "bizShipmentsFindingDriver": "Finding a driver",
      "bizCompanyTitle": "Company",
      "bizCompanyManage": "Manage the company",
      "bizCompanyFinance": "Money",
      "bizCompanySettings": "Settings",
      "bizCompanyData": "Company details",
      "bizCompanyExpenses": "Transport spending",
      "bizCompanyReceipts": "Receipts",
      "bizCompanyNotifications": "Notifications",
      "bizCompanyLanguage": "Language",
      "bizCompanyHelp": "Help and support",
      "bizCompanyComplaints": "Complaints",
      "bizCompanyVerification": "Verification",
      "bizCompanyVerified": "Verified",
      "bizCompanyBasic": "Basic account",
      "bizBranchAdd": "Add branch",
      "bizBranchPreferred": "Preferred branch",
      "bizBranchArchived": "Archived",
      "bizBranchSetPreferred": "Make preferred",
      "bizBranchArchive": "Archive",
      "bizBranchKindStore": "Showroom",
      "bizBranchKindWarehouse": "Warehouse",
      "bizBranchMain": "Main branch",
      "bizBranchMainHint": "New shipments start from the main branch.",
      "bizBranchesIntro": "The branches and warehouses this company works from.",
      "bizCustomersIntro": "The company address book: the customers its shipments go to.",
      "bizTemplatesIntro": "Saved cargo lists instead of retyping the same load every time.",
      "bizTeamIntro": "Everyone in the company and their role. Set each member’s role to match their work.",
      "bizTemplatePieces": "Template · {n} pieces",
      "bizCustomerAdd": "Add customer",
      "bizTemplateAdd": "Add template",
      "bizCustomerSearch": "Search by name or phone",
      "bizBranchEdit": "Edit",
      "bizBranchActions": "Branch actions",
      "bizTemplateArchiveConfirm": "Archive this template?",
      "bizCommonEdit": "Edit",
      "bizCustomerEmpty": "No saved customers yet",
      "bizTemplateEmpty": "No templates yet",
      "bizTeamInvite": "Invite a member",
      "bizTeamChangeRole": "Change role",
      "bizYou": "You",
      "bizInvitationRevoke": "Revoke invitation",
      "bizMemberSuspended": "Suspended",
      "bizMemberRemoved": "Left the company",
      "bizTeamEmptyInvites": "No pending invitations",
      "bizReportsTitle": "Reports",
      "bizReportsPeriodToday": "Today",
      "bizReportsPeriod7": "Last 7 days",
      "bizReportsPeriodMonth": "This month",
      "bizReportsPeriodLastMonth": "Last month",
      "bizReportsCompletedCost": "Completed transport cost",
      "bizReportsCount": "Shipments",
      "bizReportsCompleted": "Completed",
      "bizReportsActive": "Live",
      "bizReportsCancelled": "Cancelled",
      "bizReportsBreakdown": "Total {total} = completed {completed} + active {active} + cancelled {cancelled}",
      "bizReportsBreakdownWithOther": "Total {total} = completed {completed} + active {active} + cancelled {cancelled} + other states {other}",
      "bizReportsAverage": "Average per shipment",
      "bizReportsCompletion": "Completion rate",
      "bizReportsCompletionNote": "Out of moves that reached an end state",
      "bizReportsByBranch": "Spending by branch",
      "bizReportsTrend": "Moves by day",
      "bizReportsNoData": "No data in this period",
      "bizReportsExport": "Export CSV",
      "bizReportsHidden": "Money is hidden for your role",
      "bizOnboardingMainBranch": "Main branch",
      "wrongAppTitle": "This is the {app} app",
      "wrongAppBody": "This account does not belong to this app. Open {app} and sign in there.",
      "opsNavBusiness": "Business",
      "opsBusinessSearch": "Search company name or owner number",
      "opsBusinessCount": "{n} companies",
      "opsBusinessEmpty": "No companies yet",
      "opsBusinessIntro": "Every company on MOVZI Business and the state of its account.",
      "opsBusinessSuspend": "Suspend account",
      "opsBusinessRestore": "Reactivate account",
      "opsBusinessReason": "Reason for suspension",
      "opsBusinessRestoreBody": "The account works again and the company can sign in.",
      "opsBusinessActive": "Active",
      "opsBusinessSuspended": "Suspended",
      "bizShipmentCodeVerified": "The delivery code has been verified",
      "bizDashboardOpenReports": "Open reports",
      "bizHomeTodaySummary": "Today at a glance",
      "bizHomeSpentToday": "Today's transport spending",
      "bizHomeEstimatedActive": "Expected cost of live shipments",
      "bizAttentionReviewComplaint": "Review the complaint",
      "bizAttentionFollowDelay": "Follow up the delay",
      "bizAttentionAssign": "Assign someone",
      "bizAttentionAnswer": "Answer the request",
      "bizAttentionViewShipment": "View the shipment",
      "bizAttentionReassign": "Needs a new owner",
      "bizEmptyAddCustomer": "Add a customer",
      "bizEmptyCreateTemplate": "Create a template",
      "bizShipmentsPeriodAll": "All time",
      "bizShipmentsPeriodToday": "Today",
      "bizShipmentsPeriodWeek": "Last 7 days",
      "bizShipmentViewDetails": "View details",
      "bizShipmentViewCancelReason": "See why it was cancelled",
      "bizShipmentRepeat": "Book it again",
      "bizShipmentCancelReasonLabel": "Cancellation reason",
      "bizNewSchedule": "Pickup time",
      "bizNewScheduleAsap": "As soon as possible",
      "bizNewPickDate": "Date",
      "bizNewPickTime": "Time",
      "bizNewSummary": "Order summary",
      "bizNewBreakdown": "Price breakdown",
      "bizNewSubtotal": "Subtotal",
      "bizNewTotal": "Total",
      "bizNewCargoSummary": "Cargo",
      "bizNewQuoteExpired": "That price has expired. Get a fresh one before confirming.",
      "bizNewReprice": "Get a fresh price",
      "bizReportsEmptyTitle": "Nothing in this period",
      "bizReportsEmptyBody": "Try another period, or come back after your first completed shipment.",
      "bizReportsWiderPeriod": "Try the last 30 days",
      "bizReportsCompletionCount": "{completed} of {total} shipments reached a final state",
      "bizReportsByStatus": "Status breakdown",
      "bizReportsBranchNote": "The count covers every shipment in the period; the spending covers completed ones only.",
      "bizCountPiecesZero": "No pieces",
      "bizCountPiecesOne": "One piece",
      "bizCountPiecesTwo": "Two pieces",
      "bizCountPiecesFew": "{n} pieces",
      "bizCountPiecesMany": "{n} pieces",
      "bizTeamRemoveBlocked": "This employee is responsible for shipments that are still live. Move that responsibility before removing them.",
      "bizNewPiecesLabel": "Pieces",
      "bizTeamRemove": "Remove from the team",
      "bizTeamRemoveConfirm": "Remove {name} from the team? They lose access to the company; the shipment history stays as it is.",
      "bizBranchBookFrom": "Book from this branch",
      "bizTemplateUse": "Use this template",
      "bizTemplateCopy": "Duplicate",
      "bizCustomerBook": "Book a shipment",
      "bizTemplateActions": "Template actions",
      "opsBusinessDetails": "View details",
      "opsBusinessRegistered": "Registered",
      "opsBusinessTotal": "Companies",
      "opsBusinessActiveCount": "Active",
      "opsBusinessSuspendedCount": "Suspended",
      "opsBusinessNew": "New in 30 days",
      "opsBusinessAll": "All",
      "opsBusinessStatus": "Status",
      "opsBusinessCategory": "Category",
      "opsBusinessActions": "Actions",
      "opsBusinessCompany": "Company",
      "opsBusinessOwner": "Owner",
      "opsBusinessTeam": "Team",
      "opsBusinessShipments": "Shipments",
      "bizBranchSetMain": "Make this the main branch",
      "bizBranchMainSet": "This is now the company’s main branch",
      "bizNewLoadTitle": "Weight and volume",
      "bizNewWeight": "Estimated weight (kg)",
      "bizNewVolume": "Estimated volume (m3)",
      "bizNewLoadHint": "Leave it empty and we estimate from the cargo. If you fill it in, the vehicle and the price follow your numbers.",
      "authDriverBody": "Take transport jobs and follow your work and earnings in one place.",
      "authDriverBadge": "Driver app",
      "bizShipmentReassignConfirm": "Make {name} responsible for this shipment? Responsibility moves to them; the shipment record stays as it is.",
      "bizShipmentReassigned": "{name} is now responsible for this shipment",
      "bizShipmentDeliveryPanel": "Delivery",
      "bizShipmentDeliveredAt": "Delivered at",
      "bizShipmentVerification": "Delivery verification",
      "bizShipmentVerifyPending": "The recipient has not confirmed yet",
      "bizShipmentVerifyDone": "Confirmed by the recipient",
      "bizShipmentIssueOpen": "A complaint is open on this shipment",
      "bizShipmentReportIssue": "Report a problem",
      "bizShipmentIssueReason": "What went wrong",
      "bizShipmentIssueSent": "We have the problem; the MOVZI team will review it.",
      "bizShipmentIssueLate": "A complaint opens once the move is delivered.",
      "driverOffersTitle": "Available requests",
      "driverOffersEmptyTitle": "No requests right now",
      "bizShipmentsFilters": "Filters",
      "bizShipmentsFiltersCount": "Filters ({n})",
      "bizShipmentsPeriod": "Period",
      "bizApplyFilters": "Apply",
      "driverNew": "New driver",
      "reviewCargo": "Cargo",
      "reviewAddresses": "Addresses",
      "reviewTime": "Time",
      "reviewVehicle": "Vehicle",
      "reviewPrice": "Price details",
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
