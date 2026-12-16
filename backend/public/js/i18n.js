const dict = {
  ar: {
    tagline: 'You Book. We Move.',
    heroTitle: 'انقل شحنتك بسهولة، بسعر واضح من البداية',
    heroSub: 'حدّد نوع الشحنة ومسارها، ويصلك السعر والعربية المناسبة في ثوانٍ. سائقون موثوقون بعربيات ربع نقل ونص نقل وجامبو.',
    heroBadge: 'نقل خفيف · القاهرة والإسكندرية',
    liveQuote: 'عرض سعر مباشر',
    pickRole: 'اختر وضع العرض',
    signInAs: 'الدخول بصفة',
    shipper: 'عميل', driver: 'سائق', ops: 'التشغيل',
    signOut: 'تسجيل الخروج', language: 'English',
    demoNote: 'حسابات تجريبية جاهزة. الدخول بضغطة واحدة دون رمز تحقق.',
    demoOff: 'الحسابات التجريبية غير مفعّلة',
    demoOffBody: 'الخادم يعمل دون ملف .env. انسخ .env.example إلى .env داخل مجلد backend ثم أعد التشغيل لتظهر حسابات العميل والسائق والتشغيل.',
    demoRoute: 'مدينة نصر → مصر الجديدة',
    demoTotal: '327 ج.م',
    whyBody: 'الحجم والوزن يحددان الفئة: ربع نقل أو نص نقل أو جامبو.',
    proofBody: 'كود استلام وصور ونطاق 500 متر وتوقيع إلكتروني.',
    walletBody: '85% من قيمة النقلة للسائق فور التسليم، و15% عمولة MOVZI.',
    openSimulator: 'افتح المحاكي المباشر',
    simulator: 'المحاكي المباشر',
    simulatorSubtitle: 'العميل والسائق والتشغيل على شاشة واحدة، وكل إجراء يُنفَّذ فعليًا على الخادم.',
    simShipper: 'شاشة العميل', simDriver: 'شاشة السائق', simOps: 'التشغيل',
    simNewMove: 'نقلة جديدة', simBook: 'تأكيد الحجز', simAccept: 'قبول النقلة',
    simAdvance: 'الخطوة التالية', simPod: 'تسجيل إثبات التسليم', simReset: 'بدء نقلة جديدة',
    simWaiting: 'بانتظار نقلة جديدة', simNoJob: 'لا توجد نقلة بعد', simRefresh: 'تحديث',
    simGmv: 'إجمالي المبيعات', simCommission: 'عمولة المنصة', simState: 'حالة الطلب', inFlight: 'نقلات جارية',
    unitKg: 'كجم',
    simOtpHint: 'الرمز الذي يُبلَّغ للسائق',
    newRequest: 'طلب نقل جديد', whatMoving: 'ما الذي تنقله؟',
    from: 'من', to: 'إلى', when: 'الموعد', address: 'العنوان',
    loadingHelp: 'أحتاج مساعدة في التحميل', stairs: 'عدد الأدوار (سلالم)',
    photos: 'صور الشحنة (اختياري)', getQuote: 'احسب التكلفة',
    recommended: 'العربية المناسبة', why: 'السبب', priceDetails: 'تفاصيل السعر',
    total: 'الإجمالي', book: 'حجز', bookNow: 'تأكيد الحجز',
    payCod: 'الدفع نقدًا عند التسليم', payOnline: 'الدفع الإلكتروني', payment: 'طريقة الدفع',
    receiver: 'اسم المستلم', receiverPhone: 'هاتف المستلم', notes: 'ملاحظات',
    alternatives: 'فئات أكبر', returnLeg: 'رحلة العودة',
    addReturnLeg: 'إضافة رحلة العودة', returnLegNote: 'خصم 40% على مسافة العودة',
    myJobs: 'طلباتي', jobFeed: 'الطلبات المتاحة', activeJob: 'الطلب الحالي',
    wallet: 'المحفظة', balance: 'الرصيد', pending: 'قيد التسوية', owed: 'عمولة مستحقة',
    accept: 'قبول النقلة', skip: 'تخطي', advance: 'الخطوة التالية',
    proof: 'إثبات التسليم', otp: 'رمز الاستلام', photosProof: 'صور التسليم', signature: 'توقيع المستلم',
    submitProof: 'تأكيد التسليم', rate: 'تقييم السائق', stars: 'التقييم',
    conditionPhotos: 'صور الشحنة عند التحميل', settle: 'سداد العمولة', adjustments: 'تعديلات بعد الرحلة', approveAdj: 'قبول', declineAdj: 'رفض',
    dashboard: 'لوحة التشغيل', kycQueue: 'طلبات التوثيق', ledger: 'السجل المالي', disputes: 'الشكاوى',
    jobs: 'الطلبات', approve: 'قبول', reject: 'رفض', dispatch: 'تعيين سائق',
    empty: 'لا توجد بيانات بعد', loading: 'جارٍ التحميل…', saved: 'تم الحفظ',
    distance: 'المسافة', vehicle: 'العربية', payout: 'مستحقات السائق',
    cancel: 'إلغاء الطلب', cancelReason: 'سبب الإلغاء', confirm: 'تأكيد',
    pickupZone: 'منطقة التحميل', dropoffZone: 'منطقة التسليم',
    timeline: 'تتبع الطلب', track: 'آخر موقع', noTrack: 'لا يوجد تتبع بعد',
    otpHelp: 'الرمز الظاهر للمستلم، يُبلَّغ للسائق شفهيًا',
    completed: 'مكتملة', gmv: 'حجم الأعمال', takeRate: 'نسبة المنصة',
    fillRate: 'نسبة التغطية', onTime: 'في الوقت', activeDrivers: 'سائقون متاحون',
    jobsToday: 'طلبات اليوم', commission: 'عمولة', settlement: 'التسوية',
    categories: { furniture: 'أثاث', appliance: 'أجهزة', cartons: 'كراتين', stock: 'بضاعة', electronics: 'إلكترونيات', mattress: 'مراتب', building_materials: 'مواد بناء', other: 'أخرى' },
    quantity: 'الكمية', addItem: 'إضافة', items: 'الأصناف', status: 'الحالة',
    vehicleLight: 'ربع نقل', vehicleMedium: 'نص نقل', vehicleJumbo: 'جامبو',
    voiceTitle: 'تسجيل الطلب بالصوت',
    voiceHint: 'اضغط على الميكروفون واذكر ما تنقله ومسار النقلة.',
    voiceListening: 'جارٍ الاستماع…',
    voiceUnsupported: 'هذا المتصفح لا يدعم الإدخال الصوتي. اختر إحدى الجمل التالية.',
    voiceExamples: 'أمثلة يمكن استخدامها',
    voiceUnderstood: 'تم تحويل الطلب إلى بيانات النموذج',
    voiceNoMatch: 'لم يتم التعرف على الطلب. أعد المحاولة بجملة أخرى.',
    trackShare: 'رابط تتبع للمستلم',
    trackShareBody: 'يفتحه المستلم دون حساب ويطّلع على حالة النقلة ورمز التسليم.',
    copyLink: 'نسخ الرابط', openLink: 'فتح الرابط', linkCopied: 'تم نسخ الرابط',
    trackTitle: 'تتبع النقلة', trackSubtitle: 'دون تسجيل دخول، ويمكن فتحه في أي وقت.',
    trackDriver: 'السائق', trackNoDriver: 'جارٍ البحث عن سائق',
    trackOtp: 'رمز التسليم', trackOtpHelp: 'يُبلَّغ للسائق عند الوصول',
    trackInvalid: 'الرابط غير صحيح أو النقلة غير موجودة.',
    trackDone: 'تم تسليم الشحنة', trackRoute: 'المسار',
    remitTitle: 'سداد العمولة',
    remitOwed: 'المطلوب سداده',
    remitFawry: 'كود فوري', remitFawryHint: 'رمز يُدفع في أي فرع فوري أو من التطبيق.',
    remitInstapay: 'تحويل إنستاباي', remitInstapayHint: 'تحويل من تطبيق البنك إلى حساب MOVZI.',
    remitCash: 'نقدًا', remitCashHint: 'تسليم المبلغ للمكتب أو للمندوب.',
    remitReference: 'رقم العملية',
    remitConfirm: 'تأكيد السداد',
    remitDone: 'تم سداد العمولة',
    closeLabel: 'إلغاء', online: 'متاح', offline: 'غير متاح', capLabel: 'الحد الأقصى',
    colType: 'النوع', colChannel: 'القناة', colOutcome: 'النتيجة', colNote: 'ملاحظة',
    stateOpen: 'مفتوحة', stateClosed: 'مغلقة', stateAvailable: 'متاح', stateOffline: 'غير متصل',
    liveBadge: 'مباشر', last30d: 'آخر 30 يومًا', deliveryWindow: 'نافذة التسليم', waitingReview: 'بانتظار المراجعة',
    noDriverForClass: 'لا يوجد سائق معتمد لهذه الفئة',
    outcomeShipper: 'لصالح العميل', outcomeDriver: 'لصالح السائق', outcomeSplit: 'تقسيم بين الطرفين', outcomeNoAction: 'بدون إجراء',
    cancelReasonDefault: 'تغيرت الخطة', overflowNote: 'الحمولة تتجاوز أكبر فئة متاحة', opsNote: 'مراجعة من فريق التشغيل',
  },
  en: {
    tagline: 'You Book. We Move.',
    heroTitle: 'Move your load at a clear price from the start',
    heroSub: 'Tell us what you are moving and where. MOVZI returns the price and the right vehicle in seconds, with vetted drivers across Cairo and Alexandria.',
    heroBadge: 'Light freight · Cairo & Alexandria',
    liveQuote: 'Live quote',
    pickRole: 'Choose a demo view',
    signInAs: 'Sign in as',
    shipper: 'Shipper', driver: 'Driver', ops: 'Ops',
    signOut: 'Sign out', language: 'العربية',
    demoNote: 'Seeded demo accounts. One tap, no verification code.',
    demoOff: 'Demo accounts are off',
    demoOffBody: 'This server is running without .env. Copy .env.example to .env in backend/ and restart to get the shipper, driver and ops accounts.',
    demoRoute: 'Nasr City → Heliopolis',
    demoTotal: 'EGP 327',
    whyBody: 'Size and weight decide the class: Light, Medium or Jumbo.',
    proofBody: 'Collection code, photos, a 500 m geofence and an electronic signature.',
    walletBody: '85% of the trip value to the driver on delivery, 15% MOVZI commission.',
    openSimulator: 'Open the live simulator',
    simulator: 'Live simulator',
    simulatorSubtitle: 'Shipper, driver and ops on one screen. Every action runs on the real server.',
    simShipper: 'Shipper', simDriver: 'Driver', simOps: 'Ops',
    simNewMove: 'New move', simBook: 'Confirm the booking', simAccept: 'Accept the job',
    simAdvance: 'Next step', simPod: 'Record proof of delivery', simReset: 'Start a new move',
    simWaiting: 'Waiting for a new move', simNoJob: 'No move yet', simRefresh: 'Refresh',
    simGmv: 'GMV', simCommission: 'Platform commission', simState: 'Order state', inFlight: 'In flight',
    unitKg: 'kg',
    simOtpHint: 'The code you give the driver',
    newRequest: 'New move', whatMoving: 'What are you moving?',
    from: 'From', to: 'To', when: 'When', address: 'Address',
    loadingHelp: 'I need loading help', stairs: 'Stairs (floors)',
    photos: 'Photos (optional)', getQuote: 'Calculate the price',
    recommended: 'Recommended vehicle', why: 'Why', priceDetails: 'Price breakdown',
    total: 'Total', book: 'Book', bookNow: 'Confirm booking',
    payCod: 'Cash on delivery', payOnline: 'Pay online', payment: 'Payment method',
    receiver: 'Receiver name', receiverPhone: 'Receiver phone', notes: 'Notes',
    alternatives: 'Larger classes', returnLeg: 'Return leg',
    addReturnLeg: 'Add the return leg', returnLegNote: '40% off the return distance',
    myJobs: 'My moves', jobFeed: 'Available jobs', activeJob: 'Active job',
    wallet: 'Wallet', balance: 'Balance', pending: 'Pending', owed: 'Commission owed',
    accept: 'Accept this load', skip: 'Skip', advance: 'Advance',
    proof: 'Proof of delivery', otp: 'Collection code', photosProof: 'Delivery photos', signature: 'Receiver signature',
    submitProof: 'Confirm delivery', rate: 'Rate your driver', stars: 'Rating',
    conditionPhotos: 'Pickup condition photos', settle: 'Settle commission', adjustments: 'Post-trip adjustments', approveAdj: 'Approve', declineAdj: 'Decline',
    dashboard: 'Ops dashboard', kycQueue: 'KYC queue', ledger: 'Ledger', disputes: 'Disputes',
    jobs: 'Jobs', approve: 'Approve', reject: 'Reject', dispatch: 'Dispatch',
    empty: 'No records yet', loading: 'Loading…', saved: 'Saved',
    distance: 'Distance', vehicle: 'Vehicle', payout: 'Driver earnings',
    cancel: 'Cancel job', cancelReason: 'Reason', confirm: 'Confirm',
    pickupZone: 'Pickup zone', dropoffZone: 'Dropoff zone',
    timeline: 'Timeline', track: 'Last position', noTrack: 'No pings yet',
    otpHelp: 'The code shown to the receiver, given to the driver verbally',
    completed: 'Completed', gmv: 'GMV', takeRate: 'Take rate',
    fillRate: 'Fill rate', onTime: 'On time', activeDrivers: 'Active drivers',
    jobsToday: 'Jobs today', commission: 'Commission', settlement: 'Settlement',
    categories: { furniture: 'Furniture', appliance: 'Appliances', cartons: 'Cartons', stock: 'Shop stock', electronics: 'Electronics', mattress: 'Mattresses', building_materials: 'Building materials', other: 'Other' },
    quantity: 'Quantity', addItem: 'Add', items: 'Items', status: 'Status',
    vehicleLight: 'Light', vehicleMedium: 'Medium', vehicleJumbo: 'Jumbo',
    voiceTitle: 'Record the request by voice',
    voiceHint: 'Tap the microphone and state what you are moving and the route.',
    voiceListening: 'Listening…',
    voiceUnsupported: 'This browser does not support voice input. Choose one of the sentences below.',
    voiceExamples: 'Example sentences',
    voiceUnderstood: 'The request has been filled into the form',
    voiceNoMatch: 'The request could not be read. Try another sentence.',
    trackShare: 'Receiver tracking link',
    trackShareBody: 'The receiver opens it without an account and sees the trip status and the collection code.',
    copyLink: 'Copy the link', openLink: 'Open the link', linkCopied: 'Link copied',
    trackTitle: 'Track the move', trackSubtitle: 'No sign-in required, and it can be opened at any time.',
    trackDriver: 'Driver', trackNoDriver: 'Finding a driver',
    trackOtp: 'Collection code', trackOtpHelp: 'Given to the driver on arrival',
    trackInvalid: 'This link is not valid, or the move no longer exists.',
    trackDone: 'The load has been delivered', trackRoute: 'Route',
    remitTitle: 'Settle commission',
    remitOwed: 'Amount due',
    remitFawry: 'Fawry code', remitFawryHint: 'A code paid at any Fawry outlet or in the Fawry app.',
    remitInstapay: 'InstaPay transfer', remitInstapayHint: 'A transfer from your bank app to the MOVZI account.',
    remitCash: 'Cash', remitCashHint: 'Hand the amount to the office or the courier.',
    remitReference: 'Reference',
    remitConfirm: 'Confirm the payment',
    remitDone: 'Commission settled',
    closeLabel: 'Close', online: 'Online', offline: 'Offline', capLabel: 'Cap',
    colType: 'Type', colChannel: 'Channel', colOutcome: 'Outcome', colNote: 'Note',
    stateOpen: 'Open', stateClosed: 'Closed', stateAvailable: 'Available', stateOffline: 'Offline',
    liveBadge: 'Live', last30d: 'Last 30 days', deliveryWindow: 'Delivery window', waitingReview: 'Waiting review',
    noDriverForClass: 'No approved driver for this class',
    outcomeShipper: 'Upheld, shipper', outcomeDriver: 'Upheld, driver', outcomeSplit: 'Split', outcomeNoAction: 'No action',
    cancelReasonDefault: 'Plans changed', overflowNote: 'The load exceeds the largest class', opsNote: 'Reviewed by ops',
  },
};

export const statusLabel = {
  ar: {
    draft: 'مسودة', quoted: 'عرض سعر', requested: 'جاري البحث عن سائق', assigned: 'تم تعيين سائق',
    en_route_pickup: 'في الطريق إلى التحميل', at_pickup: 'عند موقع التحميل', loaded: 'تم التحميل',
    in_transit: 'في الطريق', at_dropoff: 'عند موقع التسليم', delivered: 'تم التسليم', completed: 'مكتملة',
    cancelled: 'ملغية', expired: 'منتهية', disputed: 'شكوى مفتوحة',
  },
  en: {
    draft: 'Draft', quoted: 'Quoted', requested: 'Finding a driver', assigned: 'Driver assigned',
    en_route_pickup: 'En route to pickup', at_pickup: 'At pickup', loaded: 'Loaded',
    in_transit: 'In transit', at_dropoff: 'At dropoff', delivered: 'Delivered', completed: 'Completed',
    cancelled: 'Cancelled', expired: 'Expired', disputed: 'Disputed',
  },
};

/** A driver's KYC state, as ops and the driver see it. */
export const kycLabel = {
  ar: { approved: 'موثّق', submitted: 'قيد المراجعة', pending_kyc: 'بانتظار التوثيق', rejected: 'مرفوض' },
  en: { approved: 'Approved', submitted: 'Submitted', pending_kyc: 'Pending KYC', rejected: 'Rejected' },
};

/** Wallet and ledger vocabulary: entry kinds, settlement states, payment channels. */
export const ledgerKindLabel = {
  ar: {
    commission: 'عمولة', cash_commission_owed: 'عمولة كاش مستحقة', payout: 'تحويل للسائق',
    payout_settled: 'تحويل مُسوّى', remittance: 'سداد عمولة', adjustment: 'تعديل', deduction: 'خصم',
  },
  en: {
    commission: 'Commission', cash_commission_owed: 'Cash commission owed', payout: 'Driver payout',
    payout_settled: 'Payout settled', remittance: 'Commission payment', adjustment: 'Adjustment',
    deduction: 'Deduction',
  },
};

export const ledgerStateLabel = {
  ar: { settled: 'مُسوّى', pending: 'قيد التسوية' },
  en: { settled: 'Settled', pending: 'Pending' },
};

export const channelLabel = {
  ar: { cash: 'كاش', wallet: 'المحفظة' },
  en: { cash: 'Cash', wallet: 'Wallet' },
};

export const cityLabel = {
  ar: { Cairo: 'القاهرة', Giza: 'الجيزة', Alexandria: 'الإسكندرية' },
  en: {},
};

export const kycText = (s) => kycLabel[lang()]?.[s] ?? s;
export const ledgerKindText = (s) => ledgerKindLabel[lang()]?.[s] ?? s;
export const ledgerStateText = (s) => ledgerStateLabel[lang()]?.[s] ?? s;
export const channelText = (s) => channelLabel[lang()]?.[s] ?? s;
export const cityText = (c) => cityLabel[lang()]?.[c] ?? c;
/** The arrow that means "next" in the current direction. */
export const arrow = () => (lang() === 'ar' ? '←' : '→');

export const lang = () => (localStorage.getItem('movzi.lang') || 'ar');
export function t(key) {
  const l = lang();
  const v = dict[l]?.[key];
  if (v !== undefined) return v;
  const fallback = dict.en[key];
  return fallback === undefined ? key : fallback;
}
export function tc(category) {
  return t('categories')[category] || category;
}
export function statusText(status) {
  return statusLabel[lang()][status] || statusLabel.en[status] || status;
}
export const VEHICLE_NAME_KEY = { V1: 'vehicleLight', V2: 'vehicleMedium', V3: 'vehicleJumbo' };
export function vehicleLabel(code) {
  return t(VEHICLE_NAME_KEY[code] || 'vehicle');
}
