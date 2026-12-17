// GENERATED from lib/l10n/app_ar.arb and app_en.arb.
// Regenerate by running the repo's own generator from lib/l10n:
//   python3 ../../tool/gen_l10n.py
// There is deliberately no l10n.yaml: Flutter's gen-l10n emits a different class
// without the isArabic getter that the app calls, so `pub get` must not touch
// this file. Hand-edits here are lost.
//
// Arabic is the default: [supportedLocales] puts ar first, and the fallback
// catalogue is Arabic. English is complete, not a partial translation.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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
  String get itemDimensions => _s("itemDimensions");
  String get itemLength => _s("itemLength");
  String get itemWidth => _s("itemWidth");
  String get itemHeight => _s("itemHeight");
  String get itemWeight => _s("itemWeight");
  String get categoryFurniture => _s("categoryFurniture");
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
  String get pickTime => _s("pickTime");
  String scheduledFor(String when) => _s("scheduledFor").replaceAll('{when}', when);
  String get priceTitle => _s("priceTitle");
  String get priceSubtitle => _s("priceSubtitle");
  String get recommendedVehicle => _s("recommendedVehicle");
  String get whyThisVehicle => _s("whyThisVehicle");
  String whyThisVehicleBody(String capacity, String payload, String vehicle, String volume, String weight) => _s("whyThisVehicleBody").replaceAll('{capacity}', capacity).replaceAll('{payload}', payload).replaceAll('{vehicle}', vehicle).replaceAll('{volume}', volume).replaceAll('{weight}', weight);
  String get changeVehicle => _s("changeVehicle");
  String vehicleCapacity(String payload, String volume) => _s("vehicleCapacity").replaceAll('{payload}', payload).replaceAll('{volume}', volume);
  String get stageRequested => _s("stageRequested");
  String get stageComingToPickup => _s("stageComingToPickup");
  String get stageOnTheWay => _s("stageOnTheWay");
  String get stageDelivered => _s("stageDelivered");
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
  String get receiverPhone => _s("receiverPhone");
  String get notesLabel => _s("notesLabel");
  String get notesHint => _s("notesHint");
  String get summaryTitle => _s("summaryTitle");
  String get confirmBooking => _s("confirmBooking");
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
  String get cancelJob => _s("cancelJob");
  String get cancelJobTitle => _s("cancelJobTitle");
  String get cancelJobBody => _s("cancelJobBody");
  String get cancelReasonLabel => _s("cancelReasonLabel");
  String get keepJob => _s("keepJob");
  String get cancelConfirm => _s("cancelConfirm");
  String trackLastUpdate(String when) => _s("trackLastUpdate").replaceAll('{when}', when);
  String get awaitingDriver => _s("awaitingDriver");
  String get awaitingDriverBody => _s("awaitingDriverBody");
  String get noTrackYet => _s("noTrackYet");
  String get pickupLabelShort => _s("pickupLabelShort");
  String get dropoffLabelShort => _s("dropoffLabelShort");
  String get otpShareHint => _s("otpShareHint");
  String get deliveryConfirmTitle => _s("deliveryConfirmTitle");
  String get deliveryConfirmBody => _s("deliveryConfirmBody");
  String get confirmReceipt => _s("confirmReceipt");
  String get reportProblem => _s("reportProblem");
  String get proofPhotos => _s("proofPhotos");
  String deliveredAt(String when) => _s("deliveredAt").replaceAll('{when}', when);
  String get rateDriver => _s("rateDriver");
  String get ratingTitle => _s("ratingTitle");
  String get ratingSubtitle => _s("ratingSubtitle");
  String get ratingCommentHint => _s("ratingCommentHint");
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

  static const Map<String, Map<String, String>> _catalog = <String, Map<String, String>>{
    'ar': <String, String>{
      "appName": "موڤزي",
      "appTagline": "إنت بتحجز. إحنا بننقل.",
      "roleShipper": "عندي حاجة عايز أنقلها",
      "roleDriver": "أنا سائق",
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
      "errorTitle": "حصلت مشكلة",
      "errorBody": "مقدرناش نحمّل الصفحة. اتأكد من النت وحاول تاني.",
      "emptyTitle": "لسه مفيش حاجة هنا",
      "emptyBody": "أي جديد هيظهر هنا.",
      "offlineTitle": "إنت مش متصل بالنت",
      "offlineBody": "حفظنا اللي عملته. هيتبعت لوحده أول ما الشبكة ترجع.",
      "syncing": "بنبعت اللي محفوظ…",
      "synced": "كل اللي محفوظ اتبعت",
      "pendingSync": "{count} في انتظار الإرسال",
      "syncFailed": "{count} مبعتوش. الصور لسه على الموبايل.",
      "syncFailedAction": "افتح إثبات التسليم",
      "requiredField": "الخانة دي مطلوبة",
      "invalidPhone": "اكتب رقم زي 01012345678",
      "invalidCode": "اكتب الأربع أرقام",
      "logout": "تسجيل الخروج",
      "language": "اللغة",
      "accountTitle": "الحساب",
      "signInTitle": "الدخول على موڤزي",
      "signInSubtitle": "بنبعت كود من 4 أرقام على موبايلك. مفيش باسورد.",
      "phoneLabel": "رقم الموبايل",
      "phoneHint": "01012345678",
      "sendCode": "ابعت الكود",
      "otpTitle": "اكتب الكود",
      "otpSubtitle": "اتبعت على {phone}",
      "otpLabel": "كود من 6 أرقام",
      "conditionTitle": "حالة البضاعة عند التحميل",
      "conditionBody": "صوّر البضاعة قبل التحميل. دي الصور اللي بنحتكم عليها لو حصل خلاف على التلف.",
      "conditionAddPhoto": "إضافة صورة",
      "conditionSave": "حفظ حالة البضاعة",
      "conditionSaved": "تم حفظ حالة البضاعة",
      "conditionQueued": "اتحفظت على الموبايل وهتترفع لما الشبكة ترجع",
      "conditionRequired": "محتاج صورة واحدة على الأقل",
      "conditionMaxReached": "أربع صور كفاية",
      "verifyCode": "تأكيد",
      "resendCode": "ابعت تاني",
      "devCodeNotice": "نسخة تجريبية: الكود {code}",
      "nameLabel": "اسمك",
      "nameHint": "محمد عادل",
      "signInAsDriver": "دخول كسائق",
      "signInAsShipper": "دخول كعميل",
      "driverSignInHint": "حساب السائق بيتطلب رخصة قيادة وأوراق عربية معتمدة.",
      "shipperHomeTitle": "بتنقل إيه النهاردة؟",
      "shipperGreeting": "أهلًا يا {name}",
      "newMove": "نقلة جديدة",
      "newMoveBody": "صور، عنوانين، وسعر في دقيقة.",
      "activeMove": "شغال دلوقتي",
      "noActiveMove": "مفيش نقلة جارية",
      "noActiveMoveBody": "لما تحجز، تتابع العربية من هنا.",
      "recentMoves": "آخر النقلات",
      "seeAll": "شوف الكل",
      "priceFrom": "من {amount}",
      "howItWorksTitle": "موڤزي بتشتغل إزاي",
      "howItWorks1": "صوّر الحاجة وقول هي إيه.",
      "howItWorks2": "إحنا بنختار العربية المناسبة ونقولك السعر.",
      "howItWorks3": "سائق بياخد النقلة. وإنت بتتابعه.",
      "stepOf": "خطوة {step} من {total}",
      "stepWhat": "بتنقل إيه؟",
      "stepWhere": "منين لفين؟",
      "stepWhen": "إمتى؟",
      "stepPrice": "العربية والسعر",
      "stepConfirm": "تأكيد الحجز",
      "whatTitle": "بتنقل إيه؟",
      "whatSubtitle": "ضيف كل نوع حاجة لوحده. الصور بتساعدنا نظبط الحجم.",
      "itemCategoryLabel": "نوع الحاجة",
      "addItem": "ضيف نوع تاني",
      "itemQuantity": "العدد",
      "itemDimensions": "المقاس بالسنتيمتر (اختياري)",
      "itemLength": "الطول",
      "itemWidth": "العرض",
      "itemHeight": "الارتفاع",
      "itemWeight": "الوزن بالكيلو (اختياري)",
      "categoryFurniture": "أثاث",
      "categoryAppliance": "أجهزة",
      "categoryCartons": "كراتين",
      "categoryStock": "بضاعة محل",
      "categoryOther": "حاجة تانية",
      "photosTitle": "صور الحاجة",
      "photosSubtitle": "لحد 4 صور. صورة واحدة واضحة لأكبر حاجة تكفي.",
      "addPhoto": "صوّر",
      "photosCount": "{count} من 4",
      "needsLoadingHelp": "محتاج حد يساعد في التحميل",
      "needsLoadingHelpHint": "إضافة 100 ج.م — السائق بييجي معاه عامل مساعد للتحميل.",
      "stairsLabel": "أدوار السلم",
      "stairsHint": "الدور الأرضي 0. كل دور بعد الأول بـ 40 ج.م.",
      "whereTitle": "منين لفين؟",
      "whereSubtitle": "اختار المنطقة، وبعدها الشارع والعمارة. السائق بيشوف العنوان بالتفصيل بعد ما ياخد النقلة.",
      "pickupLabel": "منطقة التحميل",
      "pickupHint": "اختار المنطقة اللي بتنقل منها",
      "dropoffLabel": "منطقة التسليم",
      "dropoffHint": "اختار المنطقة اللي بتنقل ليها",
      "pickupAddressLabel": "عنوان التحميل",
      "pickupAddressHint": "الشارع، العمارة، الدور",
      "dropoffAddressLabel": "عنوان التسليم",
      "dropoffAddressHint": "الشارع، العمارة، الدور",
      "selectZone": "اختار منطقة",
      "zoneSearchHint": "دوّر على منطقة",
      "distanceLabel": "المسافة",
      "sameZoneWarning": "التحميل والتسليم في نفس المنطقة. ده طبيعي لو النقلة قصيرة.",
      "whenTitle": "تيجي إمتى؟",
      "whenSubtitle": "دلوقتي معناها السائق يمشي أول ما يقبل النقلة.",
      "whenNow": "دلوقتي",
      "whenNowHint": "أول ما سائق يقبل، عادةً في أقل من 10 دقايق",
      "whenScheduled": "اختار ميعاد",
      "whenScheduledHint": "النهاردة أو أي يوم في الأسبوعين الجايين",
      "pickDate": "التاريخ",
      "pickTime": "الساعة",
      "scheduledFor": "محدد {when}",
      "priceTitle": "العربية والسعر",
      "priceSubtitle": "سعر واحد بدون فصال. ثابت لمدة 15 دقيقة.",
      "recommendedVehicle": "بنرشح لك",
      "whyThisVehicle": "ليه العربية دي",
      "whyThisVehicleBody": "حمولتك حوالي {volume} م³ و{weight} كجم. عربية {vehicle} تستوعب حتى {capacity} م³ وسعة {payload} كجم، فالحمولة في حدودها.",
      "changeVehicle": "غيّر العربية",
      "vehicleCapacity": "{payload} كجم · {volume} م³",
      "stageRequested": "تم الطلب",
      "stageComingToPickup": "جاي يستلم",
      "stageOnTheWay": "في الطريق",
      "stageDelivered": "تم التسليم",
      "stageCancelled": "النقلة ملغية",
      "stageDisputed": "فيه شكوى مفتوحة",
      "statusNow": "الحالة دلوقتي",
      "loadLabel": "الحمولة",
      "sizeDecidesClass": "الحجم هو اللي بيحدد الفئة",
      "loadOverMax": "الحمولة أكبر من الجامبو",
      "priceFixed": "الثمن ثابت زي ما هو",
      "priceBreakdownTitle": "السعر اتحسب إزاي",
      "baseFare": "أجرة الأساس",
      "distanceCharge": "المسافة",
      "loadingHelp": "مساعد تحميل",
      "stairsCharge": "السلم",
      "waitingCharge": "الانتظار",
      "returnLeg": "رحلة العودة",
      "totalLabel": "الإجمالي",
      "commissionLabel": "عمولة موڤزي",
      "driverPayoutLabel": "السائق ياخد",
      "alternativesTitle": "عربيات تانية",
      "quoteExpiresIn": "السعر ثابت {time}",
      "quoteExpired": "السعر ده انتهى. اطلب سعر جديد.",
      "refreshQuote": "احسب السعر تاني",
      "getPrice": "احسب التكلفة",
      "returnLegAvailable": "فيه رحلة عودة متاحة",
      "returnLegNote": "فيه عربية راجعة نفس الطريق. اطلب حمولة عودة بسعر أقل.",
      "confirmTitle": "تأكيد الحجز",
      "confirmSubtitle": "راجع التفاصيل. السائق بيكلم المستلم قبل ما يوصل.",
      "paymentMethod": "طريقة الدفع",
      "payCash": "كاش عند التسليم",
      "payCashHint": "تدفع للسائق لما الحاجة توصل. موڤزي بتاخد عمولتها من السائق.",
      "payOnline": "ادفع دلوقتي بالكارت",
      "payOnlineHint": "الدفع بالكارت لسه مش شغال. اختار كاش دلوقتي.",
      "payOnlineUnavailable": "الدفع بالكارت هيتفتح في التحديث الجاي. احجز كاش النهاردة.",
      "receiverName": "مين هيستلم",
      "receiverPhone": "موبايل المستلم",
      "notesLabel": "حاجة السائق لازم يعرفها",
      "notesHint": "كود البوابة، أي مدخل، قابل للكسر، اتصل قبل ما توصل",
      "summaryTitle": "الملخص",
      "confirmBooking": "احجز النقلة",
      "bookingSuccess": "اتحجزت",
      "bookingSuccessBody": "بنعرض نقلتك على السائقين القريبين. هتشوف العربية على الخريطة أول ما حد يقبل.",
      "viewTracking": "تابع النقلة",
      "trackingTitle": "نقلتك",
      "statusTimeline": "المراحل",
      "statusDraft": "مسودة",
      "statusQuoted": "اتسعرت",
      "statusRequested": "بندور على سائق",
      "statusAssigned": "سائق اتحدد",
      "statusEnRoutePickup": "السائق في الطريق",
      "statusAtPickup": "السائق عند التحميل",
      "statusLoaded": "اتحمّلت",
      "statusInTransit": "على الطريق",
      "statusAtDropoff": "عند التسليم",
      "statusDelivered": "تم التسليم",
      "statusCompleted": "مكتملة",
      "statusCancelled": "ملغية",
      "statusExpired": "انتهت",
      "statusDisputed": "تحت المراجعة",
      "driverLabel": "السائق",
      "callDriver": "اتصل بالسائق",
      "jobOtpTitle": "الكود ده للسائق",
      "jobOtpBody": "السائق بيكتبه عند بابك. بيه بنعرف إن الحاجة وصلت.",
      "cancelJob": "إلغاء النقلة",
      "cancelJobTitle": "تلغي النقلة دي؟",
      "cancelJobBody": "الإلغاء مجاني لحد ما الحاجة تتحمّل. بعد كده السائق شايل حاجتك.",
      "cancelReasonLabel": "بتلغي ليه؟",
      "keepJob": "سيب النقلة",
      "cancelConfirm": "أيوه، الغِ",
      "trackLastUpdate": "آخر تحديث {when}",
      "awaitingDriver": "مستنيين سائق",
      "awaitingDriverBody": "السائقين القريبين وصلهم طلبك. عادةً حد بيقبل في خلال عشر دقايق.",
      "noTrackYet": "الخريطة هتتملى أول ما السائق يتحرك.",
      "pickupLabelShort": "التحميل",
      "dropoffLabelShort": "التسليم",
      "otpShareHint": "اديه بس لما الحاجة تبقى في إيدك.",
      "deliveryConfirmTitle": "وصلت؟",
      "deliveryConfirmBody": "السائق سجّل التسليم. أكّد وقيّم، أو قولنا إيه اللي حصل.",
      "confirmReceipt": "أيوه، وصلت",
      "reportProblem": "حصلت مشكلة",
      "proofPhotos": "صور التسليم",
      "deliveredAt": "اتسلّمت {when}",
      "rateDriver": "قيّم السائق",
      "ratingTitle": "النقلة كانت إزاي؟",
      "ratingSubtitle": "تقييمك بيحدد مين ياخد النقلة الجاية.",
      "ratingCommentHint": "جملة واحدة تفيد اللي بعدك",
      "ratingTagsTitle": "إيه اللي كان كويس؟",
      "tagOnTime": "في الميعاد",
      "tagCareful": "حافظ على الحاجة",
      "tagPolite": "مؤدب",
      "tagGoodValue": "سعر عادل",
      "tagHelped": "ساعد في التحميل",
      "submitRating": "ابعت التقييم",
      "ratingThanks": "شكرًا",
      "ratingThanksBody": "شكراً لتقييمك! رأيك بيساعدنا نرشّح أفضل السائقين دايماً.",
      "backToHome": "رجوع للرئيسية",
      "starsLabel": "{count} من 5",
      "historyTitle": "نقلاتك",
      "historyEmpty": "لسه مفيش نقلات",
      "historyEmptyBody": "احجز أول نقلة وهتظهر هنا بسعرها والسائق اللي عملها.",
      "filterAll": "الكل",
      "filterActive": "جارية",
      "filterCompleted": "خلصت",
      "filterCancelled": "اتلغت",
      "jobNumber": "نقلة {id}",
      "repeatJob": "احجزها تاني",
      "onboardingTitle": "اشتغل مع موڤزي",
      "onboardingSubtitle": "خمس صور وعربيتك. بنراجع في يوم شغل واحد.",
      "kycTitle": "أوراقك",
      "kycSubtitle": "صوّر كل ورقة بشكل واضح ومستوي، بحيث تكون الزوايا الأربع ظاهرة وبدون انعكاس إضاءة.",
      "kycIdFront": "البطاقة، الوش",
      "kycIdBack": "البطاقة، الضهر",
      "kycLicence": "الرخصة",
      "kycVehicleRegistration": "رخصة العربية",
      "kycVehiclePhoto": "صورة العربية",
      "kycVehicleClass": "فئة العربية",
      "kycPlate": "رقم اللوحة",
      "plateHint": "س ط ع 1234",
      "kycSubmit": "ابعت للمراجعة",
      "kycSubmittedTitle": "أوراقك اتبعتت",
      "kycSubmittedBody": "بنراجع في خلال يوم شغل. هتشوف النقلات أول ما نوافق.",
      "kycPendingTitle": "تحت المراجعة",
      "kycPendingBody": "أوراقك مع الفريق. مفيش حاجة تانية تعملها.",
      "kycRejectedTitle": "محتاجين صور أوضح",
      "kycRejectedBody": "فيه حاجة في أوراقك مش واضحة. ابعتها تاني.",
      "kycApprovedTitle": "إنت مقبول",
      "kycApprovedBody": "شغّل الاستقبال والنقلات هتبدأ تيجي.",
      "kycAllRequired": "الخمس صور ورقم اللوحة مطلوبين",
      "kycPhotoHint": "اضغط عشان تصور",
      "kycRetake": "صوّر تاني",
      "feedTitle": "نقلات جنبك",
      "feedAvailable": "بستقبل نقلات",
      "feedUnavailable": "مش بستقبل",
      "feedAvailableBody": "ظاهر للعملاء في {zone}",
      "feedUnavailableBody": "شغّل الاستقبال عشان تشوف النقلات.",
      "feedEmpty": "مفيش نقلات دلوقتي",
      "feedEmptyBody": "هنعرض النقلات الجديدة هنا. سيب الاستقبال شغال عشان توصلك أول ما تنزل.",
      "acceptJob": "اقبل النقلة",
      "bidJob": "قدّم سعر",
      "bidAmount": "سعرك بالجنيه",
      "bidSubmit": "ابعت العرض",
      "bidPlaced": "العرض اتبعت. العميل هو اللي بيختار.",
      "jobDistance": "{km}",
      "jobPayout": "تاخد {amount}",
      "offeredJobs": "معروضة عليك",
      "myActiveJobs": "نقلاتك الشغالة",
      "biddable": "مفتوحة للعروض",
      "noActiveJobs": "مفيش نقلة في إيدك",
      "noActiveJobsBody": "خد واحدة من القائمة وهتظهر هنا مع الخطوة الجاية.",
      "activeJobTitle": "النقلة الحالية",
      "jobActionsTitle": "الخطوة الجاية",
      "advanceToEnRoute": "أنا في الطريق للتحميل",
      "advanceToAtPickup": "وصلت مكان التحميل",
      "advanceToLoaded": "الحاجة اتحمّلت",
      "advanceToInTransit": "أنا على الطريق",
      "advanceToAtDropoff": "وصلت مكان التسليم",
      "confirmAdvanceTitle": "تحدّث النقلة؟",
      "confirmAdvanceBody": "العميل هيشوف ده فورًا. مينفعش ترجع فيه.",
      "callShipper": "اتصل بالعميل",
      "shipperLabel": "العميل",
      "navigationHint": "افتح العنوان في تطبيق الخرايط",
      "waitingTimer": "انتظار {time}",
      "waitingStart": "ابدأ عداد الانتظار",
      "jobCompletedTitle": "النقلة اتسلّمت",
      "jobCompletedBody": "فلوسك في المحفظة. العمولة مخصومة خلاص.",
      "statusLocked": "خلّص الخطوة الحالية الأول",
      "podStart": "سجّل إثبات التسليم",
      "podTitle": "إثبات التسليم",
      "podStepOtp": "الكود",
      "podStepPhotos": "الصور",
      "podStepSignature": "التوقيع",
      "podOtpTitle": "كود المستلم",
      "podOtpBody": "اسأل اللي بيستلم عن كود من 4 أرقام. الكود على موبايله.",
      "podOtpHint": "4 أرقام",
      "podOtpVerify": "اتأكد من الكود",
      "podOtpWrong": "الكود مش صح. اسأل المستلم تاني.",
      "podOtpOk": "الكود صح",
      "podPhotosTitle": "صور الحاجة بعد التسليم",
      "podPhotosBody": "من صورة لأربعة. صوّر الحاجة وهي محطوطة، والعمارة في الكادر.",
      "podSignatureTitle": "توقيع على الشاشة",
      "podSignatureBody": "خلي المستلم يوقّع بصباعه.",
      "podSignatureClear": "امسح",
      "podSignatureRequired": "التوقيع مطلوب",
      "podSubmit": "اقفل التسليم",
      "podSubmittedTitle": "التسليم اتسجل",
      "podSubmittedBody": "العميل بيأكد ويقيّم. فلوسك تنزل المحفظة.",
      "podOfflineQueued": "اتحفظ على الموبايل. هيتبعت لوحده أول ما الشبكة ترجع.",
      "podGeofenceWarning": "إنت على بعد {meters} متر من التسليم. قرّب من موقع التسليم عشان تقدر تأكّد الاستلام.",
      "podGeofenceOk": "إنت عند مكان التسليم",
      "podRetrySync": "ابعت دلوقتي",
      "walletTitle": "المحفظة",
      "walletBalance": "المتاح",
      "walletPending": "في الطريق",
      "walletCommissionOwed": "عمولة عليك",
      "walletEntries": "آخر الحركات",
      "walletEmpty": "المحفظة لسه فاضية",
      "walletEmptyBody": "أول نقلة تخلصها هتحط فلوس هنا.",
      "earningsToday": "النهاردة",
      "earningsWeek": "الأسبوع ده",
      "earningsMonth": "الشهر ده",
      "jobEarnings": "لكل نقلة",
      "withdrawalInfo": "التحويل بيتم على رقم محفظتك كل يوم من الأحد للخميس.",
      "commissionCapWarning": "عمولتك بقت كبيرة. سددها عشان تكمل تستقبل نقلات.",
      "entryCommission": "عمولة",
      "entryPayout": "تحويل",
      "entryBonus": "مكافأة",
      "entryAdjustment": "تسوية",
      "entryCashCommissionOwed": "عمولة كاش مستحقة",
      "entryPayoutSettled": "الأرباح وصلت المحفظة",
      "entryDeduction": "عمولة مخصومة من الأرباح",
      "entryRemittance": "سداد عمولة",
      "entryReversal": "استرداد",
      "entryCancellationFee": "تعويض إلغاء",
      "errNetwork": "مفيش اتصال. حفظنا اللي عملته.",
      "errTimeout": "السيرفر اتأخر. حاول تاني.",
      "errUnauthorized": "جلستك انتهت. سجّل الدخول تاني.",
      "errForbidden": "حسابك مش مسموح له بكده.",
      "errNotFound": "مقدرناش نلاقي الحاجة دي.",
      "errConflict": "حد تاني حرّك النقلة الأول. اسحب لتحديث الصفحة.",
      "errValidation": "راجع البيانات وحاول تاني.",
      "errServer": "حصلت مشكلة عند موڤزي. حاول بعد دقيقة.",
      "errUnknown": "حصلت حاجة مش متوقعة.",
      "errQuoteExpired": "السعر ده انتهى. اطلب سعر جديد.",
      "errOfflineQueued": "مفيش اتصال. اتحفظ عشان يتبعت بعدين.",
      "errLocationDenied": "شغّل الموقع عشان دي تشتغل.",
      "sendLocationNow": "ابعت موقعي دلوقتي",
      "errCameraDenied": "إذن الكاميرا مقفول. افتحه من الإعدادات.",
      "reportProblemBody": "بنفتح بلاغ للنقلة دي وبنكلمك في خلال ساعة. إثبات السائق محفوظ عندنا.",
      "reportProblemSent": "البلاغ اتفتح. فريقنا هيكلمك في خلال ساعة.",
      "podSignatureHint": "المستلم يوقّع هنا بصباعه",
      "driverKycWaiting": "أوراقك مع الفريق. تقدر تتفرج على التطبيق في الوقت ده.",
      "feedZoneLabel": "منطقة الشغل",
      "bidAmountHint": "مثال 850",
      "earningsEmpty": "مفيش نقلات في الفترة دي",
      "earningsEmptyBody": "خلّص نقلة وهتلاقي فلوسها هنا.",
      "walletPayout": "تحويل على محفظتك",
      "activeJobNone": "اختار نقلة من القائمة الأول",
      "availabilityOn": "الاستقبال شغال",
      "availabilityOff": "الاستقبال مقفول",
      "plateRequired": "اكتب رقم اللوحة",
      "vehicleRequired": "اختار فئة عربيتك",
      "payUnknown": "صافي الأجر غير متاح",
      "moreMoves": "عرض نقلات أكتر",
      "noFilterMoves": "مفيش نقلات بالاختيار ده",
      "firstItem": "ابدأ بأكبر حاجة هتنقلها، وبعدها زوّد باقي الحاجات.",
      "futureTime": "اختار معاد بعد الوقت الحالي.",
      "reviewMove": "راجع النقلة",
      "selectedVehicle": "العربية المختارة",
      "lastPosition": "آخر تحديث للموقع",
      "trackFailed": "مقدرناش نحدّث موقع السواق.",
      "ratingFailed": "تقييمك موصلش. جرّب تبعته تاني.",
      "photoMissing": "الصورة مش متاحة",
      "checkStatus": "راجع حالة الطلب",
      "documentsReady": "الصور الجاهزة",
      "bidInvalid": "اكتب مبلغ صحيح بالجنيه أكبر من صفر.",
      "bidFailed": "العرض متبعتش. راجع المبلغ وجرّب تاني.",
      "moreOffers": "عرض طلبات أكتر",
      "goOnline": "استقبل طلبات",
      "availabilityFailed": "الحالة متغيرتش. جرّب تاني.",
      "callReceiver": "اتصل بالمستلم",
      "compareVehicles": "قارن العربيات",
      "comparisonOnly": "للمقارنة بس. الحجز بالعربية المقترحة وبالسعر الأصلي.",
      "backToQuote": "ارجع للسعر الأصلي",
      "comparisonPrice": "سعر للمقارنة",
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
      "syncFailed": "{count} could not be sent. The photos are still on your phone.",
      "syncFailedAction": "Open the proof",
      "requiredField": "This field is required",
      "invalidPhone": "Enter a phone number like 01012345678",
      "invalidCode": "Enter the 4 digits",
      "logout": "Sign out",
      "language": "Language",
      "accountTitle": "Account",
      "signInTitle": "Sign in to MOVZI",
      "signInSubtitle": "We send a 4-digit code to your phone. No password.",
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
      "conditionSaved": "Pickup photos saved",
      "conditionQueued": "Saved on the phone; it uploads when the signal is back",
      "conditionRequired": "Add at least one photo",
      "conditionMaxReached": "Four photos is the limit",
      "verifyCode": "Verify",
      "resendCode": "Send again",
      "devCodeNotice": "Test build: the code is {code}",
      "nameLabel": "Your name",
      "nameHint": "Mohamed Adel",
      "signInAsDriver": "Sign in as a driver",
      "signInAsShipper": "Sign in as a customer",
      "driverSignInHint": "Driver accounts need an approved licence and vehicle papers.",
      "shipperHomeTitle": "What are you moving today?",
      "shipperGreeting": "Hello, {name}",
      "newMove": "New move",
      "newMoveBody": "Photos, two addresses, a price in a minute.",
      "activeMove": "Happening now",
      "noActiveMove": "No move in progress",
      "noActiveMoveBody": "When you book, you can follow the van here.",
      "recentMoves": "Recent moves",
      "seeAll": "See all",
      "priceFrom": "From {amount}",
      "howItWorksTitle": "How MOVZI works",
      "howItWorks1": "Photograph the load and say what it is.",
      "howItWorks2": "We pick the right vehicle and show the price.",
      "howItWorks3": "A driver takes it. You watch it move.",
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
      "itemDimensions": "Size in cm (optional)",
      "itemLength": "Length",
      "itemWidth": "Width",
      "itemHeight": "Height",
      "itemWeight": "Weight in kg (optional)",
      "categoryFurniture": "Furniture",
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
      "whenSubtitle": "Now means the driver leaves as soon as one accepts.",
      "whenNow": "Now",
      "whenNowHint": "As soon as a driver accepts, usually under 10 minutes",
      "whenScheduled": "Pick a time",
      "whenScheduledHint": "Today or any day in the next two weeks",
      "pickDate": "Date",
      "pickTime": "Time",
      "scheduledFor": "Scheduled for {when}",
      "priceTitle": "Your vehicle and price",
      "priceSubtitle": "One price, no haggling. It holds for 15 minutes.",
      "recommendedVehicle": "We recommend",
      "whyThisVehicle": "Why this one",
      "whyThisVehicleBody": "Your load is about {volume} m³ and {weight} kg. A {vehicle} carries up to {capacity} m³ and {payload} kg, so it fits.",
      "changeVehicle": "Change the vehicle",
      "vehicleCapacity": "{payload} kg · {volume} m³",
      "stageRequested": "Requested",
      "stageComingToPickup": "Coming to pick up",
      "stageOnTheWay": "On the way",
      "stageDelivered": "Delivered",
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
      "quoteExpiresIn": "Price holds for {time}",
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
      "payOnline": "Pay now by card",
      "payOnlineHint": "Card payment is not live yet. Choose cash for now.",
      "payOnlineUnavailable": "Card payment opens in the next release. Book with cash today.",
      "receiverName": "Who receives it",
      "receiverPhone": "Receiver's mobile",
      "notesLabel": "Anything the driver should know",
      "notesHint": "Gate code, which entrance, fragile, call before arriving",
      "summaryTitle": "Summary",
      "confirmBooking": "Book the move",
      "bookingSuccess": "Booked",
      "bookingSuccessBody": "We are offering your move to drivers nearby. You will see the van on the map as soon as one accepts.",
      "viewTracking": "Follow the move",
      "trackingTitle": "Your move",
      "statusTimeline": "Progress",
      "statusDraft": "Draft",
      "statusQuoted": "Priced",
      "statusRequested": "Finding a driver",
      "statusAssigned": "Driver assigned",
      "statusEnRoutePickup": "Driver on the way",
      "statusAtPickup": "Driver at pickup",
      "statusLoaded": "Loaded",
      "statusInTransit": "On the road",
      "statusAtDropoff": "At the drop-off",
      "statusDelivered": "Delivered",
      "statusCompleted": "Completed",
      "statusCancelled": "Cancelled",
      "statusExpired": "Expired",
      "statusDisputed": "Under review",
      "driverLabel": "Driver",
      "callDriver": "Call the driver",
      "jobOtpTitle": "Give this code to the driver",
      "jobOtpBody": "The driver types it at your door. It is how we know the load arrived.",
      "cancelJob": "Cancel the move",
      "cancelJobTitle": "Cancel this move?",
      "cancelJobBody": "You can cancel free until the van is loaded. After that the driver is already carrying your load.",
      "cancelReasonLabel": "Why are you cancelling?",
      "keepJob": "Keep the move",
      "cancelConfirm": "Yes, cancel",
      "trackLastUpdate": "Updated {when}",
      "awaitingDriver": "Waiting for a driver",
      "awaitingDriverBody": "Drivers nearby have your request. Usually one accepts within ten minutes.",
      "noTrackYet": "The map fills in when the driver starts moving.",
      "pickupLabelShort": "Pickup",
      "dropoffLabelShort": "Drop-off",
      "otpShareHint": "Share it only when the load is in your hands.",
      "deliveryConfirmTitle": "Did it arrive?",
      "deliveryConfirmBody": "The driver recorded delivery. Confirm and rate, or tell us what went wrong.",
      "confirmReceipt": "Yes, it arrived",
      "reportProblem": "Something went wrong",
      "proofPhotos": "Delivery photos",
      "deliveredAt": "Delivered {when}",
      "rateDriver": "Rate the driver",
      "ratingTitle": "How was the move?",
      "ratingSubtitle": "Your rating decides which drivers get the next job.",
      "ratingCommentHint": "A sentence helps the next customer",
      "ratingTagsTitle": "What went well?",
      "tagOnTime": "On time",
      "tagCareful": "Careful with the load",
      "tagPolite": "Polite",
      "tagGoodValue": "Fair price",
      "tagHelped": "Helped carry",
      "submitRating": "Send the rating",
      "ratingThanks": "Thank you",
      "ratingThanksBody": "Thanks for your rating. It helps us keep the best drivers busy.",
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
      "walletPending": "On the way",
      "walletCommissionOwed": "Commission you owe",
      "walletEntries": "Recent movements",
      "walletEmpty": "Nothing in the wallet yet",
      "walletEmptyBody": "Your first completed load puts money here.",
      "earningsToday": "Today",
      "earningsWeek": "This week",
      "earningsMonth": "This month",
      "jobEarnings": "Per load",
      "withdrawalInfo": "Payouts go to your wallet number every evening, Sunday to Thursday.",
      "commissionCapWarning": "Your commission balance is high. Clear it to keep taking loads.",
      "entryCommission": "Commission",
      "entryPayout": "Payout",
      "entryBonus": "Bonus",
      "entryAdjustment": "Adjustment",
      "entryCashCommissionOwed": "Cash commission owed",
      "entryPayoutSettled": "Payout landed in the wallet",
      "entryDeduction": "Commission deducted from payout",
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
      "reportProblemBody": "We open a case for this move and call you within the hour. The driver's proof stays on file.",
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
