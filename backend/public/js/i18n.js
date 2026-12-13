const dict = {
  ar: {
    tagline: 'You Book. We Move.',
    heroTitle: 'انقل أي حاجة… من غير وجع دماغ',
    heroSub: 'قول إيه اللي بتنقله ومنين لفين، وMOVZI يجيبلك السعر والعربية المناسبة في ثواني. سواقين موثوقين بعربيات ربع نقل ونص نقل وجامبو.',
    heroBadge: 'نقل خفيف · القاهرة والإسكندرية',
    pickRole: 'اختار وضع العرض',
    signInAs: 'ادخل كـ',
    shipper: 'عميل', driver: 'سواق', ops: 'التشغيل',
    signOut: 'خروج', language: 'English',
    demoNote: 'حسابات تجريبية جاهزة — ضغطة واحدة بدون OTP.',
    newRequest: 'طلب نقل جديد', whatMoving: 'بتنقل إيه؟',
    from: 'من', to: 'إلى', when: 'امتى', address: 'العنوان',
    loadingHelp: 'محتاج مساعدة في التحميل', stairs: 'عدد الأدوار (سلالم)',
    photos: 'صور الحاجة (اختياري)', getQuote: 'احسب السعر',
    recommended: 'العربية المناسبة', why: 'ليه؟', priceDetails: 'تفاصيل السعر',
    total: 'الإجمالي', book: 'احجز', bookNow: 'تأكيد الحجز',
    payCod: 'كاش عند التسليم', payOnline: 'دفع أونلاين',
    receiver: 'اسم المستلم', receiverPhone: 'تليفون المستلم',
    alternatives: 'بدائل أكبر', returnLeg: 'رحلة العودة',
    addReturnLeg: 'أضف رحلة العودة', returnLegNote: 'خصم 40% على مسافة العودة',
    myJobs: 'طلباتي', jobFeed: 'الطلبات المتاحة', activeJob: 'الطلب الحالي',
    wallet: 'المحفظة', balance: 'الرصيد', pending: 'قيد التسوية', owed: 'عمولة مستحقة',
    accept: 'اقبل الطلب', skip: 'تخطي', advance: 'تحديث الحالة',
    proof: 'إثبات التسليم', otp: 'كود المستلم', photosProof: 'صور التسليم', signature: 'توقيع المستلم',
    submitProof: 'تأكيد التسليم', rate: 'قيّم السواق', stars: 'التقييم',
    conditionPhotos: 'صور الحاجة وقت التحميل', settle: 'سداد العمولة', adjustments: 'تعديلات بعد الرحلة', approveAdj: 'موافقة', declineAdj: 'رفض',
    dashboard: 'لوحة التشغيل', kycQueue: 'طلبات التوثيق', ledger: 'الدفاتر', disputes: 'الشكاوى',
    jobs: 'الطلبات', approve: 'قبول', reject: 'رفض', dispatch: 'تعيين سواق',
    empty: 'مفيش حاجة هنا لسه', loading: 'لحظة…', saved: 'تم',
    distance: 'المسافة', vehicle: 'العربية', payout: 'صافي للسواق',
    cancel: 'إلغاء الطلب', cancelReason: 'سبب الإلغاء', confirm: 'تأكيد',
    pickupZone: 'منطقة التحميل', dropoffZone: 'منطقة التسليم',
    timeline: 'تتبع الطلب', track: 'آخر موقع', noTrack: 'مفيش تتبع لسه',
    otpHelp: 'الكود اللي المستلم بيشوفه — قوله للسواق',
    completed: 'تم التسليم', gmv: 'حجم الأعمال', takeRate: 'نسبة المنصة',
    fillRate: 'نسبة التغطية', onTime: 'في الوقت', activeDrivers: 'سواقين متاحين',
    jobsToday: 'طلبات النهاردة', commission: 'عمولة', settlement: 'التسوية',
    categories: { furniture: 'عفش', appliance: 'أجهزة', cartons: 'كراتين', stock: 'بضاعة', electronics: 'إلكترونيات', mattress: 'مراتب', building_materials: 'مواد بناء', other: 'أخرى' },
    quantity: 'الكمية', addItem: 'أضف', items: 'الأصناف', status: 'الحالة',
  },
  en: {
    tagline: 'You Book. We Move.',
    heroTitle: 'Move anything. Without the headache.',
    heroSub: 'Tell us what you are moving and where. MOVZI prices it instantly and picks the right vehicle — Light, Medium or Jumbo — with vetted drivers across Cairo and Alexandria.',
    heroBadge: 'Light freight · Cairo & Alexandria',
    pickRole: 'Pick a demo surface',
    signInAs: 'Sign in as',
    shipper: 'Shipper', driver: 'Driver', ops: 'Ops',
    signOut: 'Sign out', language: 'العربية',
    demoNote: 'Seeded demo accounts — one tap, no OTP.',
    newRequest: 'New move', whatMoving: 'What are you moving?',
    from: 'From', to: 'To', when: 'When', address: 'Address',
    loadingHelp: 'I need loading help', stairs: 'Stairs (floors)',
    photos: 'Photos (optional)', getQuote: 'Get my price',
    recommended: 'Recommended vehicle', why: 'Why', priceDetails: 'Price breakdown',
    total: 'Total', book: 'Book', bookNow: 'Confirm booking',
    payCod: 'Cash on delivery', payOnline: 'Pay online',
    receiver: 'Receiver name', receiverPhone: 'Receiver phone',
    alternatives: 'Bigger options', returnLeg: 'Return leg',
    addReturnLeg: 'Add the return leg', returnLegNote: '40% off the return distance',
    myJobs: 'My moves', jobFeed: 'Available jobs', activeJob: 'Active job',
    wallet: 'Wallet', balance: 'Balance', pending: 'Pending', owed: 'Commission owed',
    accept: 'Accept job', skip: 'Skip', advance: 'Advance',
    proof: 'Proof of delivery', otp: 'Receiver code', photosProof: 'Delivery photos', signature: 'Receiver signature',
    submitProof: 'Confirm delivery', rate: 'Rate your driver', stars: 'Rating',
    conditionPhotos: 'Pickup condition photos', settle: 'Settle commission', adjustments: 'Post-trip adjustments', approveAdj: 'Approve', declineAdj: 'Decline',
    dashboard: 'Ops dashboard', kycQueue: 'KYC queue', ledger: 'Ledger', disputes: 'Disputes',
    jobs: 'Jobs', approve: 'Approve', reject: 'Reject', dispatch: 'Dispatch',
    empty: 'Nothing here yet', loading: 'One moment…', saved: 'Saved',
    distance: 'Distance', vehicle: 'Vehicle', payout: 'Driver payout',
    cancel: 'Cancel job', cancelReason: 'Reason', confirm: 'Confirm',
    pickupZone: 'Pickup zone', dropoffZone: 'Dropoff zone',
    timeline: 'Timeline', track: 'Last position', noTrack: 'No pings yet',
    otpHelp: 'The code the receiver sees — read it to the driver',
    completed: 'Delivered', gmv: 'GMV', takeRate: 'Take rate',
    fillRate: 'Fill rate', onTime: 'On time', activeDrivers: 'Active drivers',
    jobsToday: 'Jobs today', commission: 'Commission', settlement: 'Settlement',
    categories: { furniture: 'Furniture', appliance: 'Appliances', cartons: 'Cartons', stock: 'Shop stock', electronics: 'Electronics', mattress: 'Mattresses', building_materials: 'Building materials', other: 'Other' },
    quantity: 'Qty', addItem: 'Add', items: 'Items', status: 'Status',
  },
};

export const statusLabel = {
  ar: {
    draft: 'مسودة', quoted: 'سعر جاهز', requested: 'بانتظار سواق', assigned: 'اتعين سواق',
    en_route_pickup: 'في الطريق للتحميل', at_pickup: 'عند التحميل', loaded: 'اتحمّل',
    in_transit: 'في الطريق', at_dropoff: 'عند التسليم', delivered: 'اتسلّم', completed: 'مكتمل',
    cancelled: 'ملغي', expired: 'منتهي', disputed: 'شكوى',
  },
  en: {
    draft: 'Draft', quoted: 'Quoted', requested: 'Waiting for a driver', assigned: 'Driver assigned',
    en_route_pickup: 'En route to pickup', at_pickup: 'At pickup', loaded: 'Loaded',
    in_transit: 'In transit', at_dropoff: 'At dropoff', delivered: 'Delivered', completed: 'Completed',
    cancelled: 'Cancelled', expired: 'Expired', disputed: 'Disputed',
  },
};

export const lang = () => (localStorage.getItem('movzi.lang') || 'ar');
export function t(key) {
  const l = lang();
  const v = dict[l][key];
  return v === undefined ? key : v;
}
export function tc(category) {
  return t('categories')[category] || category;
}
export function statusText(status) {
  return statusLabel[lang()][status] || status;
}
