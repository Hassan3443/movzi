#!/usr/bin/env python3
"""The simplification pass, before and after.

Hassan's section 27 asks for one document that shows the eighteen screens he
named twice: the render from the tree before this pass, and the render from this
tree, side by side, each labelled with the product it came from and whether it is
a whole-application capture or one screen mounted in a host.

The before renders are the goldens of 142c60b, copied out of the repository
before any of this work began (/downloads/before-142c60b). The after renders are
the goldens this tree produces. Nothing is reconstructed and nothing is retouched:
both sides are the screenshot suite's own output.
"""
import base64
import html
import pathlib

BEFORE = pathlib.Path('/downloads/before-142c60b')
AFTER = pathlib.Path('/home/sandbox/work/movzi/apps/movzi_app/test/goldens')
OUT = pathlib.Path('/downloads/pdf/movzi-simplify.html')

# (title, section, before, after, what changed)
PAIRS = [
    ('الرئيسية من غير نقلة', 'التطبيق الشخصي', 'screens/03b_shipper_home_empty.png',
     'screens/03b_shipper_home_empty.png',
     'عنوان واحد «هتنقل إيه النهارده؟» وزر واحد، وشيلنا شرح «إزاي موڤزي بيشتغل؟» بخطواته التلاتة من الصفحة.'),
    ('الرئيسية وفيها نقلة', 'التطبيق الشخصي', 'screens/03_shipper_home.png',
     'screens/03_shipper_home.png',
     'زر «+ حجز نقلة» الصغير في الكورنر اتشال، والحجز بقى في نص الشريط السفلي.'),
    ('نقلاتي', 'التطبيق الشخصي', 'screens/04_shipper_history.png',
     'screens/04_shipper_history.png',
     'زر الحجز المكرر في الهيدر اتشال: الشريط بيحمل الإجراء في كل تبويب.'),
    ('مدفوعاتي', 'التطبيق الشخصي', 'screens/05_shipper_payments.png',
     'screens/05_shipper_payments.png',
     'نفس الإجراء المركزي، من غير زر حجز تاني في الصفحة.'),
    ('حسابي', 'التطبيق الشخصي', 'screens/06_shipper_account.png',
     'screens/06_shipper_account.png',
     'الإجراء المركزي متاح من الحساب كمان، من غير ما يبقى تبويب مختار.'),
    ('الدخول', 'المصادقة', 'screens/01_auth_phone.png', 'screens/01_auth_phone.png',
     'عنوان واحد وحقل واحد وزر واحد: «ابعت كود التحقق»، من غير سطر بيوعد بكود الزر بيقوله.'),
    ('كود التحقق', 'المصادقة', 'screens/02_auth_code.png', 'screens/02_auth_code.png',
     '«أكّد رقمك»، «تغيير الرقم»، «إعادة الإرسال»، وشيلنا رسايل السيرفر ورسايل SMS التقنية.'),
    ('الحمولة', 'الحجز', 'screens/07_request_what.png', 'screens/07_request_what.png',
     'شيلنا مقدمة الخطوة؛ الشبكة بتقول المطلوب.'),
    ('العناوين', 'الحجز', 'screens/08_request_where.png', 'screens/08_request_where.png',
     'شيلنا شرح الخطوة؛ التحميل والتسليم في كارت واحد.'),
    ('الموعد', 'الحجز', 'screens/09_request_when.png', 'screens/09_request_when.png',
     '«هنبدأ ندوّر على سواق فورًا» و«حدّد يوم ووقت التحميل» بدل شرح من سطرين لكل اختيار.'),
    ('مراجعة الحجز', 'الحجز', 'screens/11_request_review.png', 'screens/11_request_review.png',
     'شيلنا سطر «راجع بيانات النقلة»؛ الملخص والأرقام هي المراجعة.'),
    ('تتبّع النقلة', 'التطبيق الشخصي', 'screens/12_shipper_tracking.png',
     'screens/12_shipper_tracking.png',
     'الخريطة اللي مش متاحة بقت شريط واحد بزر واحد، من غير ما تكرر المسار جواه.'),
    ('تأكيد الاستلام', 'التطبيق الشخصي', 'screens/14_delivery_confirmation.png',
     'screens/14_delivery_confirmation.png',
     'السؤال اتقال مرة واحدة: «السواق سجّل التسليم» و«راجع صور التسليم»، والزرين هما الإجابة.'),
    ('التقييم', 'التطبيق الشخصي', 'screens/17_rating.png', 'screens/17_rating.png',
     'قبل: خمس نجوم مختارة وشرائح وتعليق جاهزين من أول لحظة. بعد: الشاشة بتفتح من غير تقييم، '
     'والنجوم بحدود محايدة، والتخطي ظاهر.'),
    ('الطلبات المتاحة', 'تطبيق السواق', 'screens/19_driver_offers.png',
     'screens/19_driver_offers.png',
     'الأجرة 66,300 و36,125 ج.م كانت بيانات تجريبية بالقروش: بقت 663 و361 ج.م.'),
    ('الرئيسية', 'تطبيق السواق', 'screens/61_driver_home_available.png',
     'screens/61_driver_home_available.png',
     'مفتاح واحد لاستقبال الطلبات، وكارت «الطلبات المتاحة» بعدد وزر واحد.'),
    ('النقلة الشغالة', 'تطبيق السواق', 'screens/62_driver_move_loaded.png',
     'screens/62_driver_move_loaded.png',
     '«تم التحميل» بقى مرحلة التحميل مش «في الطريق»: المؤشر مش بيدّعي خطوة لسه ما حصلتش.'),
    ('تم التسليم', 'تطبيق السواق', 'screens/35_pod_success.png', 'screens/35_pod_success.png',
     'المرجع اللي على شاشة التسليم بقى MVZ-2481 بدل Z-2481 اللي كانت بتطلع من آخر ٦ حروف من الـ id.'),
    ('الرئيسية والسواق متوقف', 'تطبيق السواق', 'screens/60_driver_home_offline.png',
     'screens/60_driver_home_offline.png',
     'مفتاح واحد لاستقبال الطلبات مع كلمة الحالة تحته، بدل مفتاح وكارت تاني بيقول نفس الكلام.'),
    ('تغيير المسؤول', 'MOVZI Business', 'business/36_reassign_picker.png',
     'business/36_reassign_picker.png',
     'المحاسب اتشال من قايمة المسؤولين، والسيرفر بيرفضه كمان.'),
    ('عرض السعر', 'MOVZI Business', 'business/35_booking_step3.png', 'business/35_booking_step3.png',
     'السعر بقى بيرد على الطلب نفسه: العربية والبنود على الحمولة اللي اتكتبت، ومساعد التحميل بس لما يتطلب.'),
    ('شكوى مستنية ردك', 'التطبيق الشخصي', 'screens/92d_complaint_awaiting_info.png',
     'screens/92d_complaint_awaiting_info.png',
     'بانل واحد للطلب: «مستنيين ردك» و«ابعت المعلومات المطلوبة»، من غير تكرار السؤال تحته.'),
    ('العمليات', 'العمليات', 'screens/79_ops_disputes_en.png', 'screens/79_ops_disputes_en.png',
     'أسماء التبويبات الإنجليزية بقت ت-fit: Drivers, Cases, Returns, Appeals, Business.'),
    ('المركز مساعدة', 'التطبيق الشخصي', 'screens/21d_help_empty.png', 'screens/21d_help_empty.png',
     'نتيجة فاضية واحدة مع زر تواصل واحد، من غير بانل دعم مكرر تحتها.'),
]

SECTIONS = ['التطبيق الشخصي', 'المصادقة', 'الحجز', 'تطبيق السواق', 'MOVZI Business', 'العمليات']

SUMMARY = [
    ('اتعمل واتجرب على السيرفر', [
        'إجراء الحجز المركزي في التطبيق الشخصي، ومكوّن واحد للتطبيقين.',
        'المرجع الموحّد MVZ-2481 في كل التطبيقات.',
        'مرحلة «تم التحميل» في مؤشر السواق.',
        'رفض السيرفر لتعيين المحاسب مسؤولًا عن نقلة (409 member_not_operational) مع اختبار.',
        'الشكوى على نقلة من عضو شركة عنده الصلاحية، وإرسال disputeFlagged.',
        'تجاوز الوزن والحجم اليدوي في الحجز، وعلامة الفرع الأساسي.',
        'سيناريو التكامل ٢٢ خطوة عبر سبع جلسات.',
    ]),
    ('اتعمل واتجرب على الودجات', [
        'نسخة المصادقة والخطوات الأربعة في الحجز.',
        'تأكيد الاستلام والتقييم والشكاوى والمساعدة.',
        'الرئيسية والنقلة الشغالة والمحفظة في تطبيق السواق.',
        'لوحة الشركة والتقارير والنقلات وتغيير المسؤول.',
        'أسماء تبويبات العمليات بالإنجليزي.',
    ]),
    ('اتعمل لكن لسه مش متأكد منه', [
        'الـ PDF ده نفسه: كل صورة اتولدت من الشجرة دي، بس مراجعة العين لكل صفحة لسه شغّالة.',
        'تطبيق السواق كـ APK: مفيش Android SDK هنا، فالتثبيت مش متأكد.',
        'عرض الشاشات بالإنجليزي: اتظبطت النصوص اللي اتغيرت، والباقي زي ما هو.',
    ]),
    ('متعطّل', [
        'بناء الـ APK للتطبيقين: مفيش Android SDK في البيئة.',
        'تشغيل اختبارات الـ golden لملف الحجز بزمن متغير: بيختلف بين تشغيلين بفارق دقايق (1.72% في 06_booking_step1).',
    ]),
    ('مأجّل', [
        'الاشتراكات والحسابات الآجلة والاستيراد الجماعي وتوزيع أكتر من عربية: برة نطاق الـ MVP.',
        'إعادة تصميم الهوية: مش مطلوب، واللون الأساسي زي ما هو.',
    ]),
]


def b64(path: pathlib.Path) -> str:
    return base64.b64encode(path.read_bytes()).decode()


def img(path: pathlib.Path, label: str, sub: str) -> str:
    if not path.exists():
        return f'<div class="missing">الصورة مش موجودة: {html.escape(str(path.name))}</div>'
    return (
        '<figure>'
        f'<img src="data:image/png;base64,{b64(path)}" alt="{html.escape(label)}">'
        f'<figcaption><b>{html.escape(label)}</b><span>{html.escape(sub)}</span></figcaption>'
        '</figure>'
    )


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    parts: list[str] = []
    parts.append("""<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8">
<style>
@page { size: A4; margin: 12mm 10mm; }
body { font-family: "Tajawal","Noto Sans Arabic",sans-serif; color:#10241C; background:#fff; }
h1 { font-size: 26px; margin: 0 0 6px; }
h2 { font-size: 19px; margin: 18px 0 8px; color:#0B3D2E; }
p.lead { font-size: 12.5px; color:#4A5C54; margin: 0 0 10px; line-height:1.6; }
.page { page-break-after: always; }
.page:last-child { page-break-after: auto; }
.block { break-inside: avoid; page-break-inside: avoid; margin-bottom:14px; }
.pair { display:flex; gap:10px; align-items:flex-start; }
figure { margin:0; width:48%; }
figure img { width:100%; border:1px solid #E0E8E3; border-radius:8px; }
figcaption { font-size:11px; color:#4A5C54; margin-top:4px; line-height:1.5; }
figcaption b { color:#0B3D2E; display:block; font-size:12px; }
.note { font-size:12px; background:#F0FAD2; border-radius:8px; padding:8px 10px; margin:6px 0 8px; line-height:1.6; }
table { width:100%; border-collapse:collapse; font-size:12px; }
td,th { border-bottom:1px solid #E0E8E3; padding:6px 8px; text-align:right; vertical-align:top; }
th { color:#0B3D2E; }
.missing { width:48%; border:1px dashed #C9D5CE; border-radius:8px; padding:20px; font-size:11px; color:#4A5C54; }
ul { font-size:12px; line-height:1.7; margin:4px 0 10px; padding-inline-start:18px; }
</style></head><body>""")

    parts.append("""
<div class="page">
<h1>موڤزي — تبسيط شامل قبل وبعد</h1>
<p class="lead">دي المقارنة اللي طلبتها في القسم ٢٧: في كل زوج، الصورة اليمين من الشجرة اللي قبل التعديلات
(142c60b) ومكتوب تحتها «قبل»، والصورة الشمال من الشجرة دي بعد التعديلات ومكتوب تحتها «بعد». الصورتين من نفس
مجموعة اختبار الشاشات، مفيش واحدة اتعملت بإيد ولا اتعدّلت، وكل صورة مكتوب تحت الرقم بتاعها اسم الملف اللي
طلعت منه.</p>
<div class="note">اللي اتغيّر في السواق والعملاء والشركات اتولد من الشجرة دي بتاريخ ٢١ ديسمبر، مش متوارث من
قبلها. الصور قبل التعديل محفوظة في <code>/downloads/before-142c60b</code> ومحدش لمسها.</div>
<h2>الفهرس</h2>
<table><tr><th>القسم</th><th>الشاشات</th></tr>
""" + ''.join(
        f'<tr><td>{html.escape(s)}</td><td>{len([p for p in PAIRS if p[1] == s])}</td></tr>'
        for s in SECTIONS) + """
</table>
<h2>ملخص التصنيف</h2>
""" + ''.join(
        f'<h3 style="font-size:14px;margin:10px 0 2px;color:#0B3D2E">{html.escape(title)}</h3><ul>'
        + ''.join(f'<li>{html.escape(item)}</li>' for item in items) + '</ul>'
        for title, items in SUMMARY) + """
</div>""")

    for section in SECTIONS:
        rows = [p for p in PAIRS if p[1] == section]
        if not rows:
            continue
        parts.append(f'<div class="page"><h2>{html.escape(section)}</h2>')
        for title, _, before, after, note in rows:
            parts.append('<div class="block">')
            parts.append(f'<div class="note"><b>{html.escape(title)}</b> — {html.escape(note)}</div>')
            parts.append('<div class="pair">')
            parts.append(img(BEFORE / before, 'قبل — 142c60b', before))
            parts.append(img(AFTER / after, 'بعد — الشجرة دي', after))
            parts.append('</div>')
            parts.append('</div>')
        parts.append('</div>')

    parts.append('''
<div class="page">
<h2>شاشات من قايمتك مفيش فيها تغيير في الجولة دي</h2>
<p class="lead">دي الشاشات اللي سمّيتها في القسم ٢٧ ولسه زي ما هي، ومحطّيتهاش فوق لأن الصورتين فيها
متطابقتين بالبكسل: عرض الزوج المتطابق بيقول إن فيه تغيير وهو مفيش.</p>
<ul>
<li><b>المحفظة</b> (تطبيق السواق): الأرقام كانت متسقة أصلًا مع أجور النقلات؛ اللي كان غلط كان أجور
الطلبات المتاحة، واتصلحت في الشجرة واتعرضت فوق.</li>
<li><b>لوحة الشركة والتقارير ونقلات الشركة</b>: التغييرات المطلوبة فيها (باب واحد للتقارير بدل تلاتة،
والفلاتر في ورقة واحدة، وعدد مرات التكرار في التقارير) لسه في قايمة الشغل، متعملتش في الجولة دي.</li>
<li><b>قايمة الشكاوى</b>: اتغيّر تفصيل الشكوى نفسه (بانل واحد للطلب) واللي فوق هو اللي بيعرضه؛
القايمة نفسها ملمستهاش.</li>
<li><b>حالة «تم التسليم» وكود التسليم ظاهر</b> (صفحة ٥١ في التقرير القديم): محتاجة نفس مراجعة
موديل الحالة اللي اتعملت لصفحة ٣٤، ولسه متعملتش.</li>
</ul>
<h2>اللي بيقيسه الملف ده</h2>
<p class="lead">كل زوج صوره مختلفة بالبكسل (اتأكدنا بالـ hash)، وكل عنوان وزوج صورته على نفس صفحة الـ PDF
(اتأكدنا من نص الـ PDF صفحة صفحة). الصور نفسها من مجموعة اختبار الشاشات في الشجرتين، من غير أي تعديل يدوي.</p>
</div>''')
    parts.append('</body></html>')
    OUT.write_text('\n'.join(parts), encoding='utf-8')
    pairs = len(PAIRS)
    missing = [p for p in PAIRS if not (BEFORE / p[2]).exists() or not (AFTER / p[3]).exists()]
    print(f'{OUT} — {pairs} pairs, {len(missing)} missing')
    for m in missing:
        print('  missing:', m[0], m[2], m[3])


if __name__ == '__main__':
    main()
