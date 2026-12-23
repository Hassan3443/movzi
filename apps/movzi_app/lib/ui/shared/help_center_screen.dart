import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../shipper/history_screen.dart';
import '../shipper/request/request_flow_screen.dart';
import 'contact_screen.dart';
import 'policy_content.dart';
import 'policy_screens.dart';
import 'wide_page.dart';

/// One question and its answer, with the category it belongs to and, where the
/// answer can do something, the route that does it.
class HelpFaq {
  const HelpFaq({
    required this.category,
    required this.questionAr,
    required this.questionEn,
    required this.answerAr,
    required this.answerEn,
    this.action,
  });

  final HelpCategory category;
  final String questionAr;
  final String questionEn;
  final String answerAr;
  final String answerEn;

  /// The label of the button that acts on the answer, when there is one.
  final String? action;

  String question(bool arabic) => arabic ? questionAr : questionEn;
  String answer(bool arabic) => arabic ? answerAr : answerEn;
}

enum HelpCategory { booking, pricing, cancellation, delivery, account }

const List<HelpFaq> helpFaqs = <HelpFaq>[
  HelpFaq(
    category: HelpCategory.booking,
    questionAr: 'إزاي أحجز نقلة؟',
    questionEn: 'How do I book a move?',
    answerAr: 'من الرئيسية: «احجز نقلة»، بعدين اختار الحاجة والعناوين والميعاد. '
        'السعر بيظهر قبل التأكيد، ومش هتدفع حاجة قبل كده.',
    answerEn: 'From home: “Book a move”, then choose what you are moving, the '
        'addresses and the time. The price appears before you confirm.',
  ),
  HelpFaq(
    category: HelpCategory.booking,
    questionAr: 'أقدر أغيّر الميعاد؟',
    questionEn: 'Can I change the time?',
    answerAr: 'الميعاد بيتحدد وقت الحجز. لو محتاج تغيّره، كلّم السواق من شاشة النقلة '
        'بعد ما يستلمها.',
    answerEn: 'The time is set when you book. If it needs to change, call the '
        'driver from the move screen once he has it.',
  ),
  HelpFaq(
    category: HelpCategory.delivery,
    questionAr: 'أعرف مكان السواق إزاي؟',
    questionEn: 'How do I see where the driver is?',
    answerAr: 'افتح النقلة من «نقلاتي» وهتلاقي الخريطة وآخر موقع وصله السواق. '
        'لو الموقع قديم، زرار التحديث بيجيب آخر حاجة.',
    answerEn: 'Open the move from “My moves”: the map shows the driver’s last '
        'position, and refresh fetches the newest one.',
    action: 'moves',
  ),
  HelpFaq(
    category: HelpCategory.delivery,
    questionAr: 'أعمل إيه لو السواق اتأخر؟',
    questionEn: 'What if the driver is late?',
    answerAr: 'شوف آخر تحديث في شاشة النقلة، وكلّمه من زرار الاتصال. لو التأخير '
        'كبير ومش قادر تكمل، تقدر تلغي من نفس الشاشة والسعر بيتحسب على المرحلة.',
    answerEn: 'Check the last update on the move and call him from that screen. '
        'If it cannot go ahead, you can cancel there and the fee follows the stage.',
    action: 'moves',
  ),
  HelpFaq(
    category: HelpCategory.delivery,
    questionAr: 'أعمل إيه لو حاجتي وصلت متضررة؟',
    questionEn: 'What if my things arrived damaged?',
    answerAr: 'من شاشة النقلة اضغط «بلّغ عن مشكلة» قبل ما تأكد الاستلام، واكتب اللي حصل '
        'وصوّره لو تقدر. البلاغ بيمنع تأكيد الاستلام لحد ما يتحل.',
    answerEn: 'On the move screen tap “Report a problem” before confirming receipt, '
        'and describe what happened. The report stops the confirmation until it is resolved.',
    action: 'moves',
  ),
  HelpFaq(
    category: HelpCategory.cancellation,
    questionAr: 'أقدر ألغي النقلة إمتى؟',
    questionEn: 'When can I cancel?',
    answerAr: 'قبل وصول السواق الإلغاء مجاني. بعد تسجيل وصوله وقبل التحميل الرسوم 10%، وبعد التحميل سعر النقلة بالكامل. هتشوف المبلغ قبل التأكيد.',
    answerEn: 'Free before arrival, 10% after recorded arrival at pickup and the full price after loading. Review the fee before confirming.',
    action: 'cancellation',
  ),
  HelpFaq(
    category: HelpCategory.pricing,
    questionAr: 'السعر بيتحسب إزاي؟',
    questionEn: 'How is the price worked out?',
    answerAr: 'السعر بيعتمد على فئة العربية والمسافة، وبيظهر كامل قبل التأكيد: الأجرة '
        'والعمولة وحاجة زي رسوم التحميل لو موجودة.',
    answerEn: 'The price follows the vehicle class and the distance, and the whole '
        'breakdown appears before you confirm.',
  ),
  HelpFaq(
    category: HelpCategory.account,
    questionAr: 'أغيّر رقم الموبايل إزاي؟',
    questionEn: 'How do I change my phone number?',
    answerAr: 'من «حسابي» وبعدين «تغيير رقم الموبايل». بنبعت كود على الرقم الجديد، '
        'والقديم بيفضل شغال لحد ما تأكد.',
    answerEn: 'From “Account”, then “Change phone number”. We send a code to the new '
        'number and the old one keeps working until you confirm.',
    action: 'account',
  ),
  HelpFaq(
    category: HelpCategory.account,
    questionAr: 'أتابع الشكوى منين؟',
    questionEn: 'Where do I follow a complaint?',
    answerAr: 'من «الشكاوى» في حسابك: كل نقلة فيها شكوى مفتوحة أو اتاخد فيها قرار '
        'بتظهر هناك، والقرار تقدر تعترض عليه من نفس المكان.',
    answerEn: 'From “Complaints” in your account: every move with an open or decided '
        'complaint is listed there, and a decision can be appealed from the same place.',
    action: 'complaints',
  ),
];

/// The help centre: a real search over the answers, the questions grouped, and
/// the three places a customer actually wants to go.
///
/// It used to be a list of five long text cards, which is a document, not help:
/// nothing could be searched and every answer ended without a way to act.
class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key, this.driver = false});

  /// A driver asks about booking, price and cancellation - not about confirming
  /// receipt, which is the customer's step. The driver sees those three groups
  /// and the complaints route, nothing written for the other side of the move.
  final bool driver;

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Arabic is typed with and without hamza, with and without diacritics, and
  /// with ة written as ه. A search that misses those misses the customer's own
  /// words, so both sides are normalised before they are compared.
  static String _normalise(String input) {
    final StringBuffer out = StringBuffer();
    for (final int rune in input.toLowerCase().runes) {
      final String ch = String.fromCharCode(rune);
      if (RegExp(r'[\u064B-\u0652\u0670\u0640]').hasMatch(ch)) continue; // diacritics, tatweel
      switch (ch) {
        case 'أ':
        case 'إ':
        case 'آ':
        case 'ٱ':
          out.write('ا');
        case 'ى':
          out.write('ي');
        case 'ة':
          out.write('ه');
        case 'ؤ':
          out.write('و');
        case 'ئ':
          out.write('ي');
        default:
          out.write(ch);
      }
    }
    return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  List<HelpFaq> get _results {
    final String needle = _normalise(_query.text);
    final List<HelpFaq> pool = widget.driver
        ? helpFaqs
            .where((HelpFaq f) =>
                f.category == HelpCategory.booking ||
                f.category == HelpCategory.pricing ||
                f.category == HelpCategory.cancellation)
            .toList(growable: false)
        : helpFaqs;
    if (needle.isEmpty) return pool;
    return pool
        .where((HelpFaq faq) =>
            _normalise(faq.questionAr).contains(needle) ||
            _normalise(faq.answerAr).contains(needle) ||
            faq.questionEn.toLowerCase().contains(needle) ||
            faq.answerEn.toLowerCase().contains(needle))
        .toList(growable: false);
  }

  void _act(String action, bool arabic) {
    switch (action) {
      case 'moves':
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => HistoryScreen(
              onNewMove: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const RequestFlowScreen()),
              ),
            ),
          ),
        );
      case 'complaints':
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => const ComplaintsScreen()),
        );
      case 'cancellation':
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => const PolicyScreen(doc: cancellationPolicy)),
        );
      case 'account':
        // The change-phone flow lives on the account screen this help centre was
        // opened from, so the honest route is back to it.
        Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool arabic = l10n.isArabic;
    final List<HelpFaq> results = _results;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpCenter)),
      body: WidePage(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xxl),
          children: <Widget>[
            Text(l10n.helpIntro, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.helpSearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _query.clear(),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // The three places a customer with a problem actually wants, each one
            // a route that exists rather than a paragraph about one.
            Row(
              children: <Widget>[
                if (!widget.driver) ...<Widget>[
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.local_shipping_outlined,
                      label: l10n.helpQuickMoves,
                      onTap: () => _act('moves', arabic),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Expanded(
                  child: _QuickAction(
                    icon: Icons.report_gmailerrorred_rounded,
                    label: l10n.helpQuickComplaints,
                    onTap: () => _act('complaints', arabic),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (results.isEmpty)
              _NoResults(
                l10n: l10n,
                onReset: () => _query.clear(),
                onContact: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
                ),
              )
            else
              for (final HelpCategory category in HelpCategory.values)
                if (results.any((HelpFaq f) => f.category == category)) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs, top: AppSpacing.xs),
                    child: Text(
                      _categoryLabel(category, l10n),
                      style: theme.textTheme.titleSmall?.copyWith(color: AppColors.deepGreen),
                    ),
                  ),
                  for (final HelpFaq faq in results.where((HelpFaq f) => f.category == category))
                    _FaqRow(
                      faq: faq,
                      arabic: arabic,
                      l10n: l10n,
                      onAction: faq.action == null ? null : () => _act(faq.action!, arabic),
                    ),
                ],
            // The support panel is the answer to an empty search, so it is not
            // repeated under one: two "talk to us" blocks a line apart read as a
            // page that ran out of ideas (Hassan, section 13).
            if (results.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.greenTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(l10n.helpStillNeed, style: theme.textTheme.titleSmall),
                        Text(
                          l10n.helpTeamCanHelp,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const ContactScreen(),
                      ),
                    ),
                    child: Text(l10n.helpContactSupport),
                  ),
                ],
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }

  String _categoryLabel(HelpCategory category, AppLocalizations l10n) {
    switch (category) {
      case HelpCategory.booking:
        return l10n.helpCatBooking;
      case HelpCategory.pricing:
        return l10n.helpCatPricing;
      case HelpCategory.cancellation:
        return l10n.helpCatCancellation;
      case HelpCategory.delivery:
        return l10n.helpCatDelivery;
      case HelpCategory.account:
        return l10n.helpCatAccount;
    }
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: AppSpacing.iconMd, color: AppColors.deepGreen),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          ],
        ),
      ),
    );
  }
}

/// One question. Closed it shows the question only; open it shows the answer and,
/// where there is something to do, the button that does it.
class _FaqRow extends StatefulWidget {
  const _FaqRow({
    required this.faq,
    required this.arabic,
    required this.l10n,
    this.onAction,
  });

  final HelpFaq faq;
  final bool arabic;
  final AppLocalizations l10n;
  final VoidCallback? onAction;

  @override
  State<_FaqRow> createState() => _FaqRowState();
}

class _FaqRowState extends State<_FaqRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          onTap: () => setState(() => _open = !_open),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.faq.question(widget.arabic),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.expand_more_rounded, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: AlignmentDirectional.topStart,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.faq.answer(widget.arabic),
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                      ),
                      if (widget.onAction != null)
                        TextButton(
                          onPressed: widget.onAction,
                          child: Text(_label(widget.l10n)),
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const Divider(height: 1, color: AppColors.divider),
      ],
    );
  }

  String _label(AppLocalizations l10n) {
    switch (widget.faq.action) {
      case 'moves':
        return l10n.helpQuickMoves;
      case 'complaints':
        return l10n.helpQuickComplaints;
      case 'cancellation':
        return l10n.helpReadCancellation;
      default:
        return l10n.helpGoToAccount;
    }
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.l10n, required this.onContact, required this.onReset});

  final AppLocalizations l10n;
  final VoidCallback onContact;

  /// Clears the search: a dead end with only "contact us" leaves the person
  /// with a box full of the words that found nothing.
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        const Icon(Icons.search_off_rounded, size: AppSpacing.iconLg, color: AppColors.inkMuted),
        const SizedBox(height: AppSpacing.sm),
        Text(l10n.helpNoResults, style: theme.textTheme.titleSmall, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            TextButton(onPressed: onReset, child: Text(l10n.searchClear)),
            TextButton(onPressed: onContact, child: Text(l10n.helpContactSupport)),
          ],
        ),
      ],
    );
  }
}
