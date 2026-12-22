/// The help and policy text, kept in one place so the account page can show it
/// without a second source of truth.
///
/// These are still unapproved. They describe what this app actually does today -
/// the cancellation fee, the return trip, what a driver keeps, what happens to
/// the wallet - and the owner has not signed the wording off. That state is
/// recorded here, for a developer, and nowhere on screen: a customer reading the
/// terms, or an investor opening the demo, is never told the text is a draft and
/// never sees a person's name in it. Any change in the app's rules has to come
/// back to this file.
///
/// Every block carries both languages. A policy page with an English title and
/// Arabic paragraphs is not a translated policy, it is a broken page: a reader who
/// cannot read Arabic is being asked to agree to something he cannot read.
library;

class PolicyBlock {
  const PolicyBlock(
    this.headingAr,
    this.bodyAr, {
    required this.headingEn,
    required this.bodyEn,
  });

  final String headingAr;
  final String bodyAr;
  final String headingEn;
  final String bodyEn;

  String heading(bool arabic) => arabic ? headingAr : headingEn;
  String body(bool arabic) => arabic ? bodyAr : bodyEn;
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

/// When this text last changed, taken from the commit that last touched this
/// file (`git log -1 --format=%cs -- lib/ui/shared/policy_content.dart`). A real
/// date from real metadata: a policy page with a date reads as maintained, and
/// the one thing that must never appear on it is a date nobody can check.
const String policiesUpdatedOn = '2026-12-20';

/// The approval state, kept where a developer meets it. It is not rendered:
/// nothing in the app may tell a reader that these terms are a draft, and
/// nothing in the app may carry a person's name.
const bool policiesAwaitOwnerApproval = true;

const PolicyDoc privacyPolicy = PolicyDoc(
  titleAr: 'سياسة الخصوصية',
  titleEn: 'Privacy policy',
  blocks: <PolicyBlock>[
    PolicyBlock(
      'إيه اللي بنحتفظ بيه',
      'اسمك ورقم موبايلك، لأنه رقم الدخول بتاعك. البريد الإلكتروني لو كتبته، وهو اختياري '
          'وبنستخدمه لو محتاجين نتواصل معاك. عنوانين كل نقلة: التحميل والتسليم، واسم ورقم '
          'اللي هيستلم البضاعة، لأن السواق محتاجهم.',
      headingEn: 'What we keep',
      bodyEn: 'Your name and mobile number, because the number is how you sign in. '
          'Your email address if you chose to add one: it is optional, and we use it only '
          'when we need to reach you. Both addresses of every move - pickup and delivery - '
          'and the name and number of the person receiving the goods, because the driver '
          'needs them at the door.',
    ),
    PolicyBlock(
      'صور وتوقيع',
      'وقت التسليم السواق بياخد صور للبضاعة وتوقيع اللي استلم، وأحيانًا كود تسليم. الصور '
          'والتوقيع بيتحفظوا مع النقلة، لأنهم الدليل لو حصل خلاف على حالة البضاعة.',
      headingEn: 'Photos and signature',
      bodyEn: 'At delivery the driver takes photos of the goods and a signature from the '
          'person who received them, and sometimes a delivery code. The photos and the '
          'signature stay with the move, because they are the record if the condition of '
          'the goods is ever disputed.',
    ),
    PolicyBlock(
      'الموقع',
      'موقع السواق بيتابع أثناء النقلة الشغالة بس، عشان تعرف هو فين. بعد ما النقلة تخلص أو '
          'تتلغي، مفيش متابعة.',
      headingEn: 'Location',
      bodyEn: 'The driver\'s location is followed only while the move is running, so you '
          'can see where he is. Once the move is finished or cancelled, nothing is tracked.',
    ),
    PolicyBlock(
      'الفلوس',
      'إحنا مش بنحتفظ بأرقام كروت. الدفع كاش عند التسليم، والمستحقات بتتسجل في محفظة السواق.',
      headingEn: 'Money',
      bodyEn: 'We do not store card numbers. Payment is cash on delivery, and what the '
          'driver is owed is recorded in his wallet.',
    ),
    PolicyBlock(
      'مين بيشوف إيه',
      'السواق بيشوف عنوان التحميل والتسليم واسم المستلم ورقمه، ومش بيشوف بريدك. الدعم بيشوف '
          'تفاصيل النقلة لما تفتح شكوى. حسابك بيتقفل لما تطلبه، والسجل اللي الطرف التاني '
          'محتاجه بيفضل موجود.',
      headingEn: 'Who sees what',
      bodyEn: 'The driver sees the pickup and delivery addresses and the receiver\'s name '
          'and number, and never sees your email. Support sees the details of a move when '
          'you open a complaint. Your account is closed when you ask for it, and the record '
          'the other side of a move needs stays in place.',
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
      headingEn: 'Before loading',
      bodyEn: 'If you cancel before the goods are loaded, nobody is compensated. The '
          'cancellation is free.',
    ),
    PolicyBlock(
      'بعد التحميل',
      'لو لغيت بعد ما البضاعة اتحملت، السواق بياخد تعويض عن النقلة، والمبلغ بيظهر لك قبل ما '
          'تأكد الإلغاء. السواق بيرجع البضاعة لعنوان التحميل، والتعويض بيغطي النقلة دي.',
      headingEn: 'After loading',
      bodyEn: 'If you cancel once the goods are loaded, the driver is compensated for the '
          'trip, and the amount is shown to you before you confirm the cancellation. The '
          'driver brings the goods back to the pickup address, and that compensation pays '
          'for the return.',
    ),
    PolicyBlock(
      'الإلغاء نهائي',
      'بعد ما تأكد الإلغاء بعد التحميل، مفيش رجوع في القرار. السواق بيفضل شايف النقلة الملغية '
          'عشان يقرا التفاصيل والتعويض.',
      headingEn: 'The cancellation is final',
      bodyEn: 'Once you have confirmed a cancellation after loading, it cannot be undone. '
          'The driver still sees the cancelled move, so he can read the details and the '
          'compensation.',
    ),
    PolicyBlock(
      'الدفع',
      // The app offers one method to a person - cash at the door - while a
      // company pays for its own shipments on account. The old wording said cash
      // was the only way any move could be paid, which contradicted every
      // company-paid shipment the app itself shows (Hassan, section 13).
      'نقلاتك الشخصية بتتدفع كاش عند التسليم، ومفيش دفع بالبطاقة في التطبيق دلوقتي. نقلات '
          'الشركات بتتحسب على حساب الشركة، والسواق بياخد أجره من محفظته.',
      headingEn: 'Payment',
      bodyEn: 'Your own moves are paid in cash at the door; card payment is not in the app '
          'today. Company shipments are billed to the company, and the driver is paid from '
          'his wallet.',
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
      headingEn: 'What MOVZI does',
      bodyEn: 'MOVZI connects you with a driver who moves goods. We are not the carrier and '
          'not a party to the agreement about the goods themselves, but the price, the '
          'tracking and any compensation all run through the app.',
    ),
    PolicyBlock(
      'السعر',
      'السعر اللي بيظهر في عرض السعر هو اللي بتحاسب عليه كاش عند التسليم. أي إضافة بعد الحجز '
          'بتتسجل كمبلغ منفصل على النقلة، مش بتتخفي.',
      headingEn: 'The price',
      bodyEn: 'The price shown in the quote is what you pay in cash on delivery. Anything '
          'added after booking is recorded as a separate amount on the move, never hidden '
          'inside the total.',
    ),
    PolicyBlock(
      'التحميل والتسليم',
      'السواق بيثبت إنه استلم من العنوان الصح، والتسليم بيتم بكود أو توقيع وصور. لو البضاعة '
          'وصلت متضررة، البلاغ بيتم من شاشة النقلة قبل ما تقفل.',
      headingEn: 'Pickup and delivery',
      bodyEn: 'The driver records that he collected from the right address, and the '
          'delivery is closed with a code or a signature and photos. If the goods arrive '
          'damaged, the complaint is raised from the move\'s own screen before it closes.',
    ),
    PolicyBlock(
      'البضاعة الممنوعة',
      'ممنوع شحن أي حاجة غير قانونية أو خطرة. المسؤولية على اللي طلب النقلة، والحساب بيتوقف '
          'لو اتثبت غير كده.',
      headingEn: 'Prohibited goods',
      bodyEn: 'Nothing illegal or hazardous may be shipped. Responsibility rests with the '
          'person who booked the move, and an account is suspended if that is not the case.',
    ),
    PolicyBlock(
      'الخلافات',
      'أي خلاف بيتفتح من التطبيق، والنقلة مش بتقفل غير لما الشكوى تتحل. القرار النهائي في '
          'التعويض لمكتب MOVZI.',
      headingEn: 'Disputes',
      bodyEn: 'Any dispute is raised in the app, and the move does not close while the '
          'complaint is open. The final decision on compensation belongs to the MOVZI desk.',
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

// The help centre and contact us are screens now, not documents: they search,
// they open routes, and they can say a channel is not configured instead of
// printing an address nobody reads. What was here claimed a support mailbox and
// opening hours the backend does not have, so it is gone rather than left for a
// later reader to trust.
