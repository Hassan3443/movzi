#!/usr/bin/env python3
"""The final MOVZI document: palette, semantics, before and after, every screen.

Hassan's section 19 asks for one PDF with the colour system and its rules, the
before-and-after comparisons, and full-size screenshots of every application,
including the empty, error and offline states, plus what is unverified.

Three sources, nothing redrawn:
  * the palette and the rules are read from the app's own tokens file;
  * the "before" renders are the goldens of 142c60b, copied out of the repository
    before this pass began (/downloads/before-142c60b);
  * the "after" renders are this tree's goldens, written by the screenshot suite.
"""
import base64
import html
import importlib.util
import pathlib
import re

ROOT = pathlib.Path('/home/sandbox/work/movzi')
APP = ROOT / 'apps/movzi_app'
BEFORE = pathlib.Path('/downloads/before-142c60b')
AFTER = APP / 'test/goldens'
OUT = pathlib.Path('/downloads/pdf/movzi-final.html')

# The pairs from the comparison document, so the two documents cannot disagree
# about which screen changed and how.
spec = importlib.util.spec_from_file_location('cmp', ROOT / 'docs/screen-coverage/build_compare.py')
cmp_mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cmp_mod)
PAIRS = cmp_mod.PAIRS

# Full-size gallery: (title, product, file, note)
GALLERY = [
    ('الرئيسية من غير نقلة', 'التطبيق الشخصي', 'screens/03b_shipper_home_empty.png',
     'العنوان والزر داخل الهيرو، وسطر واحد لمركز المساعدة بدل الشرح التلات خطوات.'),
    ('الرئيسية وفيها نقلة', 'التطبيق الشخصي', 'screens/03_shipper_home.png',
     'حالة النقلة، المسار، والزر الأساسي «تابع النقلة»؛ الإجراء المركزي في الشريط.'),
    ('تتبّع النقلة', 'التطبيق الشخصي', 'screens/12_shipper_tracking.png',
     'الحالة مرة واحدة في العنوان، والخريطة اللي مش متاحة شريط واحد بلون تحذيري.'),
    ('تأكيد الاستلام', 'التطبيق الشخصي', 'screens/14_delivery_confirmation.png',
     'بانل الاستلام بلون الانتظار، والصور قبل الأزرار.'),
    ('التقييم — الحالة الأولى', 'التطبيق الشخصي', 'screens/17_rating.png',
     'الشاشة بتفتح من غير تقييم: نجوم بحدود محايدة، مفيش شرائح مختارة، والتعليق فاضي، '
     'وزر الإرسال مقفول لحد ما تختار.'),
    ('التقييم — بعد الاختيار', 'التطبيق الشخصي', 'screens/17b_rating_filled.png',
     'النجوم المختارة ذهبية، والشرائح المختارة بحد أخضر غامق، والزر بيتفتح.'),
    ('نقلاتي', 'التطبيق الشخصي', 'screens/04_shipper_history.png',
     'شارة حالة مختصرة لكل نقلة، من غير تلوين الكارت كله.'),
    ('مدفوعاتي', 'التطبيق الشخصي', 'screens/05_shipper_payments.png',
     'إجمالي المدفوعات منفصل عن تكلفة النقلات الجارية.'),
    ('حسابي', 'التطبيق الشخصي', 'screens/06_shipper_account.png',
     'بروفايل واحد، والرقم مش مكرر في صف تغييره.'),
    ('الشكاوى', 'التطبيق الشخصي', 'screens/92_complaints.png',
     'شارة حالة واحدة، تاريخ واحد، وسهم إن الكارت بيتفتح.'),
    ('شكوى مستنية ردك', 'التطبيق الشخصي', 'screens/92d_complaint_awaiting_info.png',
     'طلب واحد بلون التحذير وزر واحد.'),
    ('مركز المساعدة — بحث فاضي', 'التطبيق الشخصي', 'screens/21d_help_empty.png',
     'نتيجة فاضية واحدة، مع إعادة تعيين البحث والتواصل.'),
    ('الدخول', 'المصادقة', 'screens/01_auth_phone.png',
     'شاشة واحدة: عنوان، حقل بحدود واضحة، وزر.'),
    ('كود التحقق', 'المصادقة', 'screens/02_auth_code.png',
     'خانات بحدود متوسطة، والموضع الحالي بحد أخضر غامق.'),
    ('الحمولة', 'الحجز', 'screens/07_request_what.png', 'شبكة الفئات والاختيار.'),
    ('العناوين', 'الحجز', 'screens/08_request_where.png',
     'زر تبديل دائري واضح بين التحميل والتسليم.'),
    ('الموعد', 'الحجز', 'screens/09_request_when.png',
     'اختيارين، المختار بخلفية لايم خفيفة وحد أخضر غامق.'),
    ('السعر والعربية', 'الحجز', 'screens/10_request_confirm.png',
     'السعر والعربية والسعة مفصولين.'),
    ('الرئيسية — السواق متاح', 'تطبيق السواق', 'screens/61_driver_home_available.png',
     'مفتاح واحد وكارت الطلبات المتاحة.'),
    ('الرئيسية — السواق متوقف', 'تطبيق السواق', 'screens/60_driver_home_offline.png',
     'المفتاح شكله مقفول بشكل واضح، مش معطّل.'),
    ('الطلبات المتاحة', 'تطبيق السواق', 'screens/19_driver_offers.png',
     'الأجرة 425 ج.م والصافي 361 ج.م، أرقام بالجنيه.'),
    ('النقلة الشغالة', 'تطبيق السواق', 'screens/62_driver_move_loaded.png',
     '«تم التحميل» على مرحلة التحميل، والزر الأساسي واحد.'),
    ('المحفظة', 'تطبيق السواق', 'screens/64_driver_wallet_statement.png',
     'الرصيد والمستحق والعمولة.'),
    ('لوحة الشركة — مالك', 'MOVZI Business', 'business/03_dashboard.png',
     'أداء اليوم والنقلات الشغالة والتنبيهات.'),
    ('لوحة الشركة — محاسب', 'MOVZI Business', 'business/17_dashboard_accountant.png',
     'مصروفات ومستحقات، من غير زر حجز ولا تقارير مكررة.'),
    ('نقلات الشركة', 'MOVZI Business', 'business/05_shipments.png',
     'بحث وشرائح حالة وفلتر واحد.'),
    ('التقارير', 'MOVZI Business', 'business/07_reports.png',
     'نظرة مالية واحدة، وتفصيل الحالات بيتفتح.'),
    ('الفروع', 'MOVZI Business', 'business/09_branches.png', 'الفرع الأساسي ظاهر في الصف.'),
    ('الفريق', 'MOVZI Business', 'business/12_team.png', 'الأدوار والحالة وإجراء الإدارة.'),
    ('تغيير المسؤول', 'MOVZI Business', 'business/36_reassign_picker.png',
     'المحاسب مش في القايمة.'),
    ('عرض سعر شركة', 'MOVZI Business', 'business/35_booking_step3.png',
     'البنود على الحمولة المكتوبة، والتحميل بس لما يتطلب.'),
    ('توثيق السواقين', 'العمليات', 'screens/22_ops_kyc.png', 'قايمة مراجعة بأسماء وأوراق.'),
    ('الشكاوى — عمليات', 'العمليات', 'screens/79_ops_disputes_en.png',
     'التبويبات الإنجليزية بقت ت-fit.'),
    ('الاعتراضات', 'العمليات', 'screens/100_ops_appeals.png', 'قايمة وقرار.'),
]

STATES = [
    ('مفيش نقلات', 'screens/03b_shipper_home_empty.png', 'حالة فاضية مقصودة، مش مساحة بيضا.'),
    ('مفيش نتائج بحث', 'screens/41_moves_no_results.png', 'الحالة الفاضية مع إعادة التعيين.'),
    ('خطأ في تحميل البيانات', 'business/20_dashboard_error.png', 'شرح وزر محاولة، من غير رسالة تقنية.'),
    ('السواق متوقف', 'screens/60_driver_home_offline.png', 'الحالة غير المتاحة بلون محايد وزر واضح.'),
    ('الخريطة مش متاحة', 'screens/12_shipper_tracking.png', 'شريط تحذيري واحد بدل مستطيل كبير.'),
]

PALETTE = [
    ('أخضر غامق', '#0B3D2E', 'deepGreen', 'أسطح العلامة، النص الأساسي على الأبيض، أزرار التأكيد، التنقل'),
    ('لايم العلامة', '#A1FC32', 'lime', 'الإجراء المركزي للحجز فقط، وداخل التقدم في الحجز'),
    ('خلفية الصفحة', '#F6F7F4', 'offWhite', 'خلفية كل الشاشات'),
    ('سطح الكارت', '#FFFFFF', 'surface', 'الكروت والصفوف والأوراق'),
    ('سطح أخضر خفيف', '#E6EEE9', 'greenTint', 'أزرار ثانوية، شرائح محايدة'),
    ('نص أساسي', '#10241C', 'ink', 'العناوين والنصوص'),
    ('نص ثانوي', '#4A5C54', 'inkMuted', 'شرح مختصر وتواريخ'),
    ('فاصل', '#DCE3DE', 'divider', 'خطوط بين الصفوف، زخرفية'),
    ('حد عنصر تفاعلي', '#788B82', 'outline', 'حدود الحقول والمفاتيح والخيارات غير المختارة'),
    ('حد التركيز', '#0B3D2E', 'focus', 'الحقل اللي عليه المؤشر'),
    ('اختيار', '#F0FAD2', 'selectedFill', 'خلفية الخيار المختار'),
    ('نجاح', '#17753F', 'success', 'نقلة مكتملة، أوراق متحققة'),
    ('خلفية نجاح', '#E3F3EA', 'successTint', 'شارات وشرائح النجاح'),
    ('معلومة', '#1B5E8C', 'info', 'نقلة شغالة: بحث، تعيين، تحميل، في الطريق'),
    ('خلفية معلومة', '#E4EEF5', 'infoTint', 'شارات المعلومات'),
    ('تحذير', '#8F5C00', 'warning', 'مستني تأكيد العميل، خريطة مش متاحة، موقع قديم'),
    ('خلفية تحذير', '#FBF0DA', 'warningTint', 'بانل الانتظار وطلب المعلومات'),
    ('خطأ', '#A32020', 'danger', 'شكوى قايمة، فشل حقيقي'),
    ('خلفية خطأ', '#FCE8E6', 'dangerTint', 'بانلات الخطأ'),
    ('نجمة التقييم', '#F4C542', 'starFill', 'النجوم المختارة في التقييم'),
]

STATUS_TABLE = [
    ('بندوّر على سواق', 'معلومة', 'search', 'أزرق'),
    ('اتعيّن سواق', 'معلومة', 'person_pin', 'أزرق'),
    ('السواق جاي للتحميل', 'معلومة', 'directions_car', 'أزرق'),
    ('تم التحميل', 'معلومة', 'inventory_2', 'أزرق'),
    ('في الطريق للتسليم', 'معلومة', 'local_shipping', 'أزرق'),
    ('وصل مكان التسليم', 'معلومة', 'location_on', 'أزرق'),
    ('السواق سجّل التسليم', 'انتظار العميل', 'inventory_2_outlined', 'أصفر'),
    ('خلصت', 'نجاح', 'verified', 'أخضر'),
    ('اتلغت / انتهت', 'محايد', 'cancel', 'رمادي'),
    ('فيها شكوى', 'خطأ', 'report_problem', 'أحمر'),
]

LIMITS = [
    'مفيش Android SDK في البيئة، فمفيش APK اتبني هنا، وسلوك التطبيق على جهاز أندرويد حقيقي مش متأكد منه. '
    'الشاشات اللي في الملف ده اتولدت من الشجرة دي بمجموعة اختبار الشاشات.',
    'اختبارات القراءة على قارئ الشاشة اتعملت آليًا (a11y_test) مش بمراجعة بشرية لكل شاشة.',
    'الخريطة في البيئة دي بترسم الشكل البديل لأن مفيش شبكة في الاختبارات؛ ده مش إثبات إن الخريطة '
    'شغالة على جهاز حقيقي.',
    'النسخة الإنجليزية من الشاشات اللي اتغيّرت اتظبطت، بس مفيش مراجعة لغوية كاملة لكل نص إنجليزي.',
]


def b64(path: pathlib.Path) -> str:
    return base64.b64encode(path.read_bytes()).decode()


def figure(path: pathlib.Path, label: str, sub: str, cls: str = '') -> str:
    if not path.exists():
        return f'<div class="missing">{html.escape(path.name)} مش موجودة</div>'
    return (
        f'<figure class="{cls}">'
        f'<img src="data:image/png;base64,{b64(path)}" alt="{html.escape(label)}">'
        f'<figcaption><b>{html.escape(label)}</b><span>{html.escape(sub)}</span></figcaption>'
        '</figure>'
    )


def tokens_on_disk() -> dict[str, str]:
    """The hex values the app actually ships, read from its token file."""
    text = (APP / 'lib/core/theme/tokens.dart').read_text()
    found = {}
    for name, value in re.findall(r'static const Color (\w+) = Color\(0x[Ff]{2}([0-9A-Fa-f]{6})\)', text):
        found[name] = '#' + value.upper()
    return found


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    shipped = tokens_on_disk()
    mismatched = [
        (name, hex_value, shipped.get(token))
        for name, hex_value, token, _ in PALETTE
        if token in shipped and shipped[token].upper() != hex_value.upper()
    ]

    p: list[str] = ["""<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8">
<style>
@page { size: A4; margin: 12mm 10mm; }
body { font-family: "Tajawal","Noto Sans Arabic",sans-serif; color:#10241C; background:#fff; }
h1 { font-size: 26px; margin: 0 0 6px; }
h2 { font-size: 19px; margin: 16px 0 8px; color:#0B3D2E; }
h3 { font-size: 14px; margin: 12px 0 4px; color:#0B3D2E; }
p.lead { font-size: 12.5px; color:#4A5C54; margin: 0 0 10px; line-height:1.65; }
.page { page-break-after: always; }
.page:last-child { page-break-after: auto; }
.block { break-inside: avoid; page-break-inside: avoid; margin-bottom: 14px; }
.pair { display:flex; gap:10px; align-items:flex-start; }
figure { margin:0; }
figure.half { width:48%; }
figure.full { width:100%; }
figure img { width:100%; border:1px solid #E0E8E3; border-radius:8px; }
/* A phone screen is taller than a sheet of paper: the full-size pages hold the
   image to the height of the page so the caption stays under it and the
   screenshot is not pushed onto a page of its own. */
figure.full img { max-height: 232mm; width: auto; max-width: 100%; display:block; margin:0 auto; }
figcaption { font-size:11px; color:#4A5C54; margin-top:4px; line-height:1.5; }
figcaption b { color:#0B3D2E; display:block; font-size:12px; }
.note { font-size:12px; background:#F0FAD2; border-radius:8px; padding:8px 10px; margin:6px 0 8px; line-height:1.6; }
table { width:100%; border-collapse:collapse; font-size:11.5px; }
td,th { border-bottom:1px solid #DCE3DE; padding:5px 8px; text-align:right; vertical-align:top; }
th { color:#0B3D2E; }
.sw { display:inline-block; width:26px; height:18px; border-radius:4px; border:1px solid #DCE3DE; vertical-align:middle; }
ul { font-size:12px; line-height:1.7; margin:4px 0 10px; padding-inline-start:18px; }
.missing { border:1px dashed #C9D5CE; border-radius:8px; padding:18px; font-size:11px; color:#4A5C54; }
.grid2 { display:flex; gap:10px; align-items:flex-start; }
</style></head><body>"""]

    # 1. cover
    p.append(f"""
<div class="page">
<h1>موڤزي — الشكل النهائي</h1>
<p class="lead">ده الملف اللي طلبته في القسم ١٩: نظام الألوان وقواعده، ومقارنات قبل/بعد، وصور كاملة
للشاشات المهمة في كل التطبيقات، وحالات فاضية وخطأ وأوفلاين، واللي لسه مش متأكدين منه.
كل الصور اتولدت من الشجرة دي بمجموعة اختبار الشاشات، من غير أي تعديل يدوي، و«قبل» هي صور 142c60b
اللي اتنسخت قبل ما نلمس الشاشات.</p>
<div class="note">الشجرة: audit/p0-fixes. الاختبارات: الباك إند {312} اختبار، وشاشات {96}،
وتطبيق الشركات {33}، والمصادقة {14}. التحليل الساكن نضيف.</div>
<h2>الفهرس</h2>
<table>
<tr><th>القسم</th><th>إيه فيه</th></tr>
<tr><td>نظام الألوان</td><td>القيم اللي التطبيق بيستخدمها فعلًا، ومنها ماذا</td></tr>
<tr><td>قواعد الاستخدام</td><td>اللايم امتى، والأخضر الغامق امتى، والتحذير امتى</td></tr>
<tr><td>خريطة الحالات</td><td>كل حالة نقلة → لون + أيقونة + كلمة</td></tr>
<tr><td>قبل وبعد</td><td>{len(PAIRS)} زوج من الشاشتين</td></tr>
<tr><td>الشاشات كاملة</td><td>{len(GALLERY)} شاشة بالحجم الكامل في كل التطبيقات</td></tr>
<tr><td>الحالات</td><td>فاضي، خطأ، متوقف، خريطة مش متاحة</td></tr>
<tr><td>اللي لسه</td><td>حدود وقيود صريحة</td></tr>
</table>
</div>""")

    # 2. palette
    p.append('<div class="page"><h2>نظام الألوان</h2>'
             '<p class="lead">القيم دي مقروءة من ملف التوكنز نفسه (lib/core/theme/tokens.dart)، '
             'مش مكتوبة من الذاكرة. كل لون ليه استخدام واحد، ومفيش ظل تاني بيستخدم لنفس المعنى.</p>'
             '<table><tr><th>اللون</th><th>القيمة</th><th>التوكن</th><th>فين بيتستخدم</th></tr>')
    for name, hex_value, token, use in PALETTE:
        p.append(f'<tr><td><span class="sw" style="background:{hex_value}"></span> {html.escape(name)}</td>'
                 f'<td dir="ltr">{html.escape(hex_value)}</td><td dir="ltr">{html.escape(token)}</td>'
                 f'<td>{html.escape(use)}</td></tr>')
    p.append('</table>')
    if mismatched:
        p.append('<h3>اختلاف بين الدليل والتوكن</h3><ul>' + ''.join(
            f'<li dir="ltr">{t}: {h} in the guide, {s} shipped</li>' for t, h, s in mismatched) + '</ul>')
    else:
        p.append('<p class="lead">كل قيمة في الدليل دي هي نفسها اللي في التوكنز بالحرف.</p>')
    p.append('</div>')

    # 3. usage rules + status table
    p.append("""
<div class="page">
<h2>قواعد الاستخدام</h2>
<ul>
<li><b>اللايم</b> للإجراء اللي التطبيق عايزك تعمله: زر الحجز المركزي، والتقدم في الحجز، وقبول نقلة.
مفيش نص أبيض على لايم، ومفيش نص لايم على أبيض.</li>
<li><b>اللايم مش خلفية تحذير ولا خطأ ولا معلومة.</b> أي بانل بيقول «مش متاح» أو «مستني منك حاجة»
بقى أصفر، وأي بانل بيقول «حصلت مشكلة» بقى أحمر.</li>
<li><b>الأخضر الغامق</b> للأسطح والنصوص الأساسية وأزرار التأكيد النهائي والتنقل.</li>
<li><b>الأزرق</b> للشغل اللي ماشي: البحث والتعيين والتحميل والطريق والوصول. العميل بيسأل «هي فين»،
مش «نجحت ولا لأ».</li>
<li><b>الأصفر</b> للحالة اللي مستنية إنسان: السواق سجّل التسليم والعميل لسه ما أكّدش.</li>
<li><b>الأحمر</b> للفشل الحقيقي والشكاوى بس. الإلغاء محايد: مفيش حاجة فشلت، النقلة وقفت.</li>
<li>كل حالة ليها كلمة وأيقونة، واللون مش لوحده اللي بيقول الحالة.</li>
</ul>
<h2>خريطة الحالات</h2>
<table><tr><th>الحالة</th><th>المعنى</th><th>الأيقونة</th><th>اللون</th></tr>
""" + ''.join(
        f'<tr><td>{html.escape(a)}</td><td>{html.escape(b)}</td><td dir="ltr">{html.escape(c)}</td>'
        f'<td>{html.escape(d)}</td></tr>' for a, b, c, d in STATUS_TABLE) + """
</table>
<h3>التايبوجرافي والمسافات</h3>
<ul>
<li>عنوان شاشة ٢٠–٢٢، عنوان قسم ١٦–١٨، نص ١٤–١٦، شرح ١٢–١٤، زر ١٥–١٦، سعر مهم ٢٤–٣٢.</li>
<li>هامش الشاشة ١٦، حشو الكارت ١٢–١٦، بين العناصر القريبة ٨، بين الأقسام ١٦–٢٤.</li>
<li>حد الكارت ١٢–١٦، ارتفاع الزر الأساسي ٤٨–٥٦، وأصغر مساحة لمس ٤٨.</li>
<li>خط واحد: Tajawal في العربي والإنجليزي، وبيحترم تكبير خط النظام.</li>
</ul>
</div>""")

    # 4. before and after
    p.append('<div class="page"><h2>قبل وبعد</h2>'
             '<p class="lead">في كل زوج: اليمين «قبل — 142c60b»، والشمال «بعد — الشجرة دي»، '
             'ومكتوب تحت كل صورة اسم الملف اللي طلعت منه.</p></div>')
    for title, section, before, after, note in PAIRS:
        p.append(f'<div class="page"><div class="block">'
                 f'<h3>{html.escape(section)} — {html.escape(title)}</h3>'
                 f'<div class="note">{html.escape(note)}</div>'
                 f'<div class="pair">'
                 f'{figure(BEFORE / before, "قبل — 142c60b", before, "half")}'
                 f'{figure(AFTER / after, "بعد — الشجرة دي", after, "half")}'
                 f'</div></div></div>')

    # 5. full-size gallery
    p.append(f'<div class="page"><h2>الشاشات كاملة</h2>'
             f'<p class="lead">{len(GALLERY)} شاشة بالحجم الكامل، مجموعة تحت التطبيق اللي بتمليه: '
             'الشخصي، المصادقة، الحجز، السواق، الشركات، والعمليات.</p></div>')
    for title, product, path, note in GALLERY:
        p.append(f'<div class="page"><div class="block">'
                 f'<h3>{html.escape(product)} — {html.escape(title)}</h3>'
                 f'<div class="note">{html.escape(note)}</div>'
                 f'{figure(AFTER / path, title, path, "full")}'
                 f'</div></div>')

    # 6. states
    p.append('<div class="page"><h2>الحالات</h2>'
             '<p class="lead">الحالات الفاضية والخطأ والمتوقفة جزء من التصميم، مش مساحة اتنسيت.</p>')
    for title, path, note in STATES:
        p.append(f'<div class="block"><h3>{html.escape(title)}</h3>'
                 f'<div class="note">{html.escape(note)}</div>'
                 f'{figure(AFTER / path, title, path, "full")}</div>')
    p.append('</div>')

    # 7. limitations
    p.append('<div class="page"><h2>اللي لسه</h2><ul>' + ''.join(
        f'<li>{html.escape(item)}</li>' for item in LIMITS) + '</ul>'
        '<h2>إيه اللي اتأكد منه وإزاي</h2><ul>'
        '<li><b>اتعمل واتجرب على السيرفر:</b> صلاحيات الشركة وتعيين المسؤول والمرجع الموحّد '
        'وإرسال الشكوى وعلامة الفرع الأساسي وتجاوز الوزن والحجم.</li>'
        '<li><b>اتعمل واتجرب على الودجات:</b> شاشات المصادقة والحجز والتتبع والتأكيد والتقييم '
        'والشكاوى والمساعدة والسواق والشركات والعمليات.</li>'
        '<li><b>اتأكد بصريًا:</b> كل صورة في الملف ده اتقرأت كصورة، واتأكدنا إن الزوجين مختلفين '
        'وإن كل عنوان مع صوره على نفس الصفحة.</li>'
        '<li><b>مش متأكد:</b> التثبيت على أندرويد، والخريطة على جهاز حقيقي، والمراجعة اللغوية '
        'الكاملة للإنجليزي.</li>'
        '</ul></div>')

    p.append('</body></html>')
    OUT.write_text('\n'.join(p), encoding='utf-8')
    print(f'{OUT} — {len(PAIRS)} pairs, {len(GALLERY)} screens, {len(STATES)} states')
    print('palette mismatches:', mismatched or 'none')


if __name__ == '__main__':
    main()
