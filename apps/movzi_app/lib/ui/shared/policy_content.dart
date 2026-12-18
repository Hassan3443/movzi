/// The help and policy text, kept in one place so the account page can show it
/// without a second source of truth.
///
/// These are DRAFTS. They describe what this app actually does today - the
/// cancellation fee, the return trip, what a driver keeps, what happens to the
/// wallet - and every screen that renders them says so at the top. The wording
/// needs Hassan's approval before launch, and any change in the app's rules has
/// to come back to this file.
library;

class PolicyBlock {
  const PolicyBlock(this.heading, this.body);

  final String heading;
  final String body;
}

class PolicyDoc {
  const PolicyDoc({
    required this.titleAr,
    required this.titleEn,
    required this.blocks,
  });

  final String titleAr;
  final String titleEn;
  final List<PolicyBlock> blocks;

  String title(bool arabic) => arabic ? titleAr : titleEn;
}

/// Shown above every policy body. One sentence, in the reader's language.
const String draftNoticeAr = 'مسودة: الصياغة دي محتاجة موافقة حسن قبل الإطلاق.';
const String draftNoticeEn = 'Draft: Hassan has to approve this wording before launch.';

const PolicyDoc privacyPolicy = PolicyDoc(
  titleAr: 'سياسة الخصوصية',
  titleEn: 'Privacy policy',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'إيه اللي بنحتفظ بيه',
      'اسمك ورقم موبايلك، لأنه رقم الدخول بتاعك. البريد الإلكتروني لو كتبته، وهو اختياري '
          'وبنستخدمه لو محتاجين نتواصل معاك. عنوانين كل نقلة: التحميل والتسليم، واسم ورقم '
          'اللي هيستلم البضاعة، لأن السواق محتاجهم.',
    ),
    PolicyBlock(
      'صور وتوقيع',
      'وقت التسليم السواق بياخد صور للبضاعة وتوقيع اللي استلم، وأحيانًا كود تسليم. الصور '
          'والتوقيع بيتحفظوا مع النقلة، لأنهم الدليل لو حصل خلاف على حالة البضاعة.',
    ),
    PolicyBlock(
      'الموقع',
      'موقع السواق بيتابع أثناء النقلة الشغالة بس، عشان تعرف هو فين. بعد ما النقلة تخلص أو '
          'تتلغي، مفيش متابعة.',
    ),
    PolicyBlock(
      'الفلوس',
      'إحنا مش بنحتفظ بأرقام كروت. الدفع كاش عند التسليم، والمستحقات بتتسجل في محفظة السواق.',
    ),
    PolicyBlock(
      'مين بيشوف إيه',
      'السواق بيشوف عنوان التحميل والتسليم واسم المستلم ورقمه، ومش بيشوف بريدك. الدعم بيشوف '
          'تفاصيل النقلة لما تفتح شكوى. حسابك بيتقفل لما تطلبه، والسجل اللي الطرف التاني '
          'محتاجه بيفضل موجود.',
    ),
  ],
);

const PolicyDoc cancellationPolicy = PolicyDoc(
  titleAr: 'سياسة الإلغاء',
  titleEn: 'Cancellation policy',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'قبل التحميل',
      'لو لغيت النقلة قبل ما البضاعة تتحمل، مفيش تعويض على حد. الإلغاء مجاني.',
    ),
    PolicyBlock(
      'بعد التحميل',
      'لو لغيت بعد ما البضاعة اتحملت، السواق بياخد تعويض عن النقلة، والمبلغ بيظهر لك قبل ما '
          'تأكد الإلغاء. السواق بيرجع البضاعة لعنوان التحميل، والتعويض بيغطي المشوار ده.',
    ),
    PolicyBlock(
      'الإلغاء نهائي',
      'بعد ما تأكد الإلغاء بعد التحميل، مفيش رجوع في القرار. السواق بيفضل شايف النقلة الملغية '
          'عشان يقرا التفاصيل والتعويض.',
    ),
    PolicyBlock(
      'لو الدفع كان أونلاين',
      'التعويض بيتسجل على حسابك، والباقي بيرجع لمحفظتك. لو فيه مبلغ لسه ما اتسوّاش، بيظهر في '
          'كشف المحفظة.',
    ),
  ],
);

const PolicyDoc termsDoc = PolicyDoc(
  titleAr: 'الشروط والأحكام',
  titleEn: 'Terms',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'دور MOVZI',
      'MOVZI بيوصلك بسواق نقل بضائع. إحنا مش ناقلين ومش طرف في اتفاق البضاعة نفسها، لكن '
          'الأسعار والتتبع والتعويضات كلها بتمشي من خلال التطبيق.',
    ),
    PolicyBlock(
      'السعر',
      'السعر اللي بيظهر في عرض السعر هو اللي بتحاسب عليه كاش عند التسليم. أي إضافة بعد الحجز '
          'بتتسجل كمبلغ منفصل على النقلة، مش بتتخفي.',
    ),
    PolicyBlock(
      'التحميل والتسليم',
      'السواق بيثبت إنه استلم من العنوان الصح، والتسليم بيتم بكود أو توقيع وصور. لو البضاعة '
          'وصلت متضررة، البلاغ بيتم من شاشة النقلة قبل ما تقفل.',
    ),
    PolicyBlock(
      'البضاعة الممنوعة',
      'ممنوع شحن أي حاجة غير قانونية أو خطرة. المسؤولية على اللي طلب النقلة، والحساب بيتوقف '
          'لو اتثبت غير كده.',
    ),
    PolicyBlock(
      'الخلافات',
      'أي خلاف بيتفتح من التطبيق، والنقلة مش بتقفل غير لما الشكوى تتحل. القرار النهائي في '
          'التعويض لمكتب MOVZI.',
    ),
  ],
);

/// The rows of the help card, in order, with the doc each one opens.
class HelpRow {
  const HelpRow(this.labelAr, this.labelEn, this.doc);

  final String labelAr;
  final String labelEn;
  final PolicyDoc? doc;

  String label(bool arabic) => arabic ? labelAr : labelEn;
}

const PolicyDoc helpDoc = PolicyDoc(
  titleAr: 'مركز المساعدة',
  titleEn: 'Help centre',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'النقلة وصلت متأخرة',
      'افتح النقلة من «النقلات» وشوف آخر تحديث للموقع. لو السواق واقف، اتصل بيه من زرار الاتصال '
          'في شاشة النقلة.',
    ),
    PolicyBlock(
      'البضاعة وصلت متضررة',
      'من شاشة النقلة، اضغط «فيه مشكلة» قبل ما النقلة تقفل، واكتب اللي حصل. النقلة مش هتقفل '
          'غير لما الشكوى تتحل.',
    ),
    PolicyBlock(
      'عايز ألغي',
      'قبل التحميل الإلغاء مجاني. بعد التحميل بيظهر لك التعويض قبل ما تأكد.',
    ),
    PolicyBlock(
      'رقم الموبايل اتغير',
      'من «حسابي» → «تغيير رقم الموبايل». بنبعت كود على الرقم الجديد، ورقمك القديم بيفضل شغال '
          'لحد ما تأكد.',
    ),
    PolicyBlock(
      'محتاج تتكلم مع حد',
      'كلّمنا على support@movzi.app، أو من «الشكاوى السابقة» لو عندك شكوى مفتوحة بالفعل.',
    ),
  ],
);

const PolicyDoc contactDoc = PolicyDoc(
  titleAr: 'كلّمنا',
  titleEn: 'Contact us',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'الدعم',
      'support@movzi.app - بنرد من الأحد للخميس، من 9 الصبح لـ 6 المغرب.',
    ),
    PolicyBlock(
      'شكوى على نقلة',
      'افتح النقلة من «النقلات» واضغط «فيه مشكلة». ده أسرع طريق لأن تفاصيل النقلة بتوصل مع '
          'الشكوى.',
    ),
    PolicyBlock(
      'حساب أو رقم',
      'لو مش قادر تدخل بحسابك، اكتب لنا من بريد تاني واذكر رقمك، وهنرجع لك.',
    ),
  ],
);
