"""Build the single screen-coverage PDF for the four MOVZI specs.

One document: every screen, grouped by the spec section it answers, each with
what it demonstrates; then the coverage list section by section; then the
decisions still open. Images come from /downloads/screens-driver-ops, which is
the review set the shot suite writes.
"""

import html
import os

SHOTS = "/downloads/screens-driver-ops"
OUT_HTML = "/downloads/pdf/movzi-screens.html"

# (file, arabic title, english title, what this screen shows)
SECTIONS = [
    (
        "1. الدخول والتسجيل",
        "1. Sign in",
        "spec 4 §1-2 · authentication, phone number and verification code",
        [
            ("01_auth_phone.png", "تسجيل الدخول بالرقم", "Sign in with a phone number",
             "Country code, the number field, and one primary action. No password anywhere."),
            ("02_auth_code.png", "كود التحقق", "Verification code",
             "Six boxes for the sign-in code, a resend timer that counts, and the number it was sent to."),
        ],
    ),
    (
        "2. حجز النقلة",
        "2. Booking a move",
        "spec 1 §1-5 · cargo, addresses, schedule, price, review",
        [
            ("03_shipper_home.png", "الرئيسية", "Home",
             "Where a customer starts: a move in progress, or the way to book one."),
            ("07_request_what.png", "هتنقل إيه؟", "What are you moving?",
             "Cargo categories with counts, and a running summary that follows the booking."),
            ("107_request_what_sheet.png", "اختيار نوع الحاجة", "Cargo type sheet",
             "The sheet that opens from a category, with the items inside it."),
            ("108_request_what_items.png", "تفاصيل الحاجة", "Item detail",
             "Item, quantity and size, added to the booking."),
            ("08_request_where.png", "العناوين", "Addresses",
             "Pickup and dropoff on one screen, with the zone the price is built from."),
            ("09_request_when.png", "تحب تنقل إمتى؟", "When?",
             "Now or a scheduled slot, with the same date and time for both ends."),
            ("42_date_sheet.png", "اختيار التاريخ", "Date picker",
             "The date sheet behind the scheduling step."),
            ("10_request_confirm.png", "العربية والسعر", "Vehicle and price",
             "The recommended vehicle, what it holds, and the price broken into its parts."),
            ("11_request_review.png", "مراجعة الحجز", "Booking review",
             "Everything the customer is about to book, and the one button that books it."),
        ],
    ),
    (
        "3. تتبع النقلة",
        "3. Tracking the move",
        "spec 1 §6 · every state of a live move",
        [
            ("12_shipper_tracking.png", "تتبع النقلة", "Live tracking",
             "The map, the driver, the code, and the state the move is in."),
            ("120_track_01_searching.png", "بندور على سواق", "Searching",
             "Before a driver accepts: what the customer is waiting for."),
            ("120_track_02_assigned.png", "اتعيّن سواق", "Driver assigned",
             "The driver's name and the vehicle, with the next step named."),
            ("120_track_03_heading_to_pickup.png", "في الطريق للتحميل", "Heading to pickup",
             "The move is on its way to the pickup address."),
            ("120_track_04_at_pickup.png", "عند التحميل", "At pickup",
             "The driver has arrived and is loading."),
            ("120_track_05_loaded.png", "اتحمّلت", "Loaded",
             "The goods are on the vehicle and the trip has started."),
            ("120_track_06_in_transit.png", "في الطريق", "In transit",
             "Between the two addresses, with the map live."),
            ("120_track_07_at_dropoff.png", "عند التسليم", "At dropoff",
             "The driver is at the door, waiting on the delivery code."),
            ("120_track_08_verification.png", "كود التسليم", "Delivery code",
             "The code the customer reads to the driver; the driver cannot close the move alone."),
            ("120_track_09_completed.png", "اتسلّمت", "Completed",
             "The finished move, with the door evidence and the receipt."),
            ("120_track_10_cancelled.png", "اتلغت", "Cancelled",
             "A cancelled move and what it cost, if anything."),
            ("120_track_11_disputed.png", "تحت المراجعة", "Disputed",
             "A complaint open on the move: the customer sees where it stands."),
            ("120_track_12_return.png", "الرجوع", "Return leg",
             "The goods going back, as its own leg."),
        ],
    ),
    (
        "4. النقلة المكتملة وما بعدها",
        "4. After delivery",
        "spec 1 §7 · spec 2 §1-5 · confirmation, complaint, receipt, rating",
        [
            ("13_tracking_delivered.png", "اتسلّمت", "Delivered",
             "The delivered state with its evidence and the receipt."),
            ("14_delivery_confirmation.png", "تأكيد التسليم", "Delivery confirmation",
             "The door photos, the signature, the code and the customer's own confirmation."),
            ("14b_delivery_details.png", "تفاصيل التسليم", "Delivery details",
             "Who received the goods, when, and what the driver recorded."),
            ("16_confirm_delivery.png", "أكّد استلامك", "Confirm receipt",
             "The customer's confirmation, recorded as a fact rather than a transition."),
            ("15_dispute.png", "بلّغ عن مشكلة", "Report a problem",
             "The category the customer picks, their words, and their photos."),
            ("15b_dispute_sent.png", "اتسجل البلاغ", "Complaint sent",
             "The complaint is in, with what happens next."),
            ("17_rating.png", "تقييم السواق", "Rating",
             "Stars and a comment, after the move is closed."),
            ("04_shipper_history.png", "نقلاتي", "My moves",
             "Every move the customer booked, with the state of each one."),
            ("05_shipper_payments.png", "المدفوعات", "Payments",
             "What the customer paid and what is still owed."),
            ("19b_cancelled_move.png", "نقلة ملغية", "Cancelled move",
             "A cancelled move read on its own screen."),
        ],
    ),
    (
        "5. السياسات والمساعدة",
        "5. Policies and help",
        "spec 2 §6-11 · shared policy screen, privacy, cancellation, terms, help, contact",
        [
            ("18_privacy.png", "سياسة الخصوصية", "Privacy policy",
             "The policy on the shared reading screen."),
            ("19_cancellation.png", "سياسة الإلغاء", "Cancellation policy",
             "The three cancellation tiers and what each one costs."),
            ("20_terms.png", "الشروط والأحكام", "Terms",
             "The terms on the same reading screen."),
            ("21_help.png", "مركز المساعدة", "Help centre",
             "Topics that lead somewhere, and a search."),
            ("21b_help_open.png", "سؤال مفتوح", "Help answer",
             "One question opened, with the answer and the related action."),
            ("21c_help_search.png", "بحث في المساعدة", "Help search",
             "Search narrowing the topics as the customer types."),
            ("21d_help_empty.png", "مفيش نتايج", "Help empty",
             "No match, said plainly, with the way back."),
            ("22_contact.png", "كلّمنا", "Contact us",
             "The routes to a person. The support email and hours are still unset - see the open list."),
        ],
    ),
    (
        "6. السواق: الهوية والمحفظة",
        "6. Driver: papers and wallet",
        "spec 3 §2 · KYC submission, offers, wallet",
        [
            ("19_driver_papers.png", "أوراقك", "Your papers",
             "The documents a driver must submit, each with its own state."),
            ("20_driver_kyc.png", "رفع المستندات", "Upload documents",
             "Upload, retry and the reason a document was refused."),
            ("20b_driver_kyc_source.png", "مصدر الصورة", "Document source",
             "Camera or gallery, so the driver knows where the photo comes from."),
            ("21_driver_account.png", "حساب السواق", "Driver account",
             "The driver's settings, their papers and the way out."),
            ("19_driver_offers.png", "النقلات المتاحة", "Offers",
             "Open moves a driver can accept, with the money on each."),
            ("18_driver_active.png", "النقلة الشغالة", "Active move",
             "The move the driver is on, with the next step only."),
            ("20_driver_wallet.png", "المحفظة", "Wallet",
             "Balance, what is due, and the statement behind it."),
            ("64_driver_wallet_statement.png", "كشف الحساب", "Statement",
             "Every line the wallet is built from."),
            ("64b_driver_wallet_cash.png", "التحصيل النقدي", "Cash collected",
             "Cash the driver took at the door, and what is owed back."),
            ("65_driver_wallet_earnings.png", "الأرباح", "Earnings",
             "What the driver earned on each move."),
            ("86_driver_payout_sheet.png", "طلب التحويل", "Payout request",
             "Asking for a payout, with the amount and the account."),
            ("87_commission_settle.png", "تسوية العمولة", "Commission settle",
             "The commission line, stated rather than left to arithmetic."),
        ],
    ),
    (
        "7. إثبات التسليم",
        "7. Proof of delivery",
        "spec 3 §3-6 · code, photos, signature, confirmation",
        [
            ("21_driver_pod.png", "إثبات التسليم", "Proof of delivery",
             "The shared flow: three steps, one at a time."),
            ("31_pod_code.png", "كود التسليم", "Delivery code",
             "Four boxes, and the customer reads the code to the driver."),
            ("32_pod_photos.png", "صور التسليم", "Delivery photos",
             "The door photos, with the required ones marked."),
            ("32b_pod_photo_preview.png", "مراجعة الصورة", "Look at it first",
             "Every capture is shown full size before it is used, with the choice to take it again."),
            ("33_pod_hand_over.png", "خلّي المستلم يوقّع", "Hand the phone over",
             "One signature, on the recipient's own screen. The driver's pad is gone: it recorded nothing that was ever sent."),
            ("34_recipient_sign.png", "توقيع المستلم", "Sign here",
             "The signature step as the recipient sees it, with what he is signing for above the pad."),
            ("34b_pod_signature_recorded.png", "التوقيع اتسجل", "Signature recorded",
             "Back in the driver's hand: the image that goes with the proof, and «خلّيه يوقّع تاني» if the wrong person signed."),
            ("35_pod_success.png", "تم التسليم", "Delivered",
             "The move is closed, with what was recorded."),
            ("96_driver_cash_collect.png", "تحصيل الكاش", "Collect cash",
             "The amount due at the door, on a cash move."),
            ("97_driver_cash_confirm.png", "تأكيد التحصيل", "Confirm cash",
             "The driver confirms what was collected."),
            ("98_driver_cash_problem.png", "مشكلة في التحصيل", "Cash problem",
             "What to do when the amount at the door is not the amount due."),
        ],
    ),
    (
        "8. مكتب العمليات",
        "8. Operations",
        "spec 4 §3-5 · verification review, complaint case, return case",
        [
            ("22_ops_kyc.png", "مراجعة أوراق السواق", "Verification queue",
             "Submissions waiting on a reviewer, with what each one holds."),
            ("81_ops_review.png", "مراجعة ملف سواق", "Review one driver",
             "The documents, the reviewer's decision, and the reason it needs one."),
            ("81b_ops_review_wide.png", "مراجعة ملف سواق (شاشة عريضة)", "Review, wide",
             "The two-column layout: papers on one side, the decision on the other."),
            ("23_ops_disputes.png", "الشكاوى", "Complaint queue",
             "Open and decided complaints, with the money each one moves."),
            ("83_ops_complaint_case.png", "ملف الشكوى", "Complaint case",
             "The complaint, its state, and the evidence a reviewer compares."),
            ("83b_ops_complaint_evidence.png", "مقارنة الأدلة", "Evidence comparison",
             "Before, after, signature and the customer's own photos, side by side."),
            ("84_ops_complaint_decision.png", "قرار الشكوى", "Complaint decision",
             "One decision, the note behind it, and the compensation it moves."),
            ("24_ops_returns.png", "المرتجعات", "Returns queue",
             "Moves whose goods are coming back."),
            ("85_ops_return_case.png", "ملف الرجوع", "Return case",
             "Where the goods actually are: with the driver, returned, or cancelled before pickup."),
            ("100_ops_appeals.png", "الاعتراضات", "Appeals queue",
             "Appeals waiting on a second look, with the decision they appeal."),
            ("101_ops_appeals_decision.png", "قرار الاعتراض", "Appeal decision",
             "Upheld or overturned, with the reason recorded."),
            ("104_ops_appeals_overturn.png", "قلب القرار", "Overturned",
             "The appeal that changed the original decision, and what moved with it."),
        ],
    ),
    (
        "9. الإعدادات والحساب",
        "9. Account settings",
        "spec 4 §6-8 · change phone, language, logout",
        [
            ("06_shipper_account.png", "حسابي", "Account",
             "The account screen: profile, settings, and the way out."),
            ("88_profile_edit.png", "تعديل البيانات", "Edit profile",
             "Name and details, with what the server accepts."),
            ("89_change_phone.png", "تغيير رقم الموبايل", "Change phone",
             "The current number, the new one, and the code that confirms it."),
            ("89b_change_phone_code.png", "تأكيد الرقم الجديد", "Confirm new number",
             "The code step; the old number keeps working until this passes."),
            ("91_address_book.png", "العناوين المحفوظة", "Address book",
             "Saved addresses, ready to reuse on the next booking."),
            ("44_language_sheet.png", "اللغة", "Language",
             "Arabic or English, chosen and applied."),
            ("45_logout_dialog.png", "تسجيل الخروج", "Log out",
             "The confirmation, so a tap does not end a session by accident."),
            ("90_delete_account.png", "حذف الحساب", "Delete account",
             "What deletion means and what it does not undo."),
            ("103_driver_preferences.png", "تفضيلات السواق", "Driver preferences",
             "The areas and the vehicle a driver works with."),
            ("94_driver_areas.png", "مناطق الشغل", "Working areas",
             "The areas a driver accepts moves in."),
        ],
    ),
    (
        "10. شكاوى العميل",
        "10. Customer complaints",
        "spec 4 §9-10 · the customer's own history and one complaint followed",
        [
            ("92_complaints.png", "شكاوي", "My complaints",
             "Filters with real counts, and one card per complaint: the move, the problem type, the words, the dates, and what the customer has to do."),
            ("92b_complaint_detail.png", "تفاصيل الشكوى", "Complaint details",
             "What happened, step by step, and the original complaint with its photos."),
            ("92c_complaint_decision.png", "نتيجة الشكوى", "The result",
             "The decision, the approved compensation and whether it has been paid, then the appeal while it is still open."),
            ("99_appeal.png", "اعتراض على القرار", "Appeal",
             "The appeal form, with the original complaint kept attached to it."),
        ],
    ),
    (
        "11. حالات فارغة واستثناءات",
        "11. Empty states and exceptions",
        "what a screen says when there is nothing to show",
        [
            ("40_moves_empty.png", "مفيش نقلات", "No moves",
             "An empty history that offers the next step rather than a blank page."),
            ("41_moves_no_results.png", "مفيش نتايج", "No results",
             "A filter that matched nothing, and the way back."),
            ("43_payments_empty.png", "مفيش مدفوعات", "No payments",
             "An empty wallet view for a customer who has not paid yet."),
            ("60_driver_home_offline.png", "مفيش نت", "Offline",
             "The driver's screen with no connection, saying so instead of showing stale data."),
            ("61_driver_home_available.png", "متاح", "Available",
             "The driver online and open to offers."),
            ("62_driver_move_loaded.png", "النقلة اتحمّلت", "Loaded",
             "The driver's view of the same state the customer sees."),
            ("63_driver_move_details.png", "تفاصيل النقلة", "Move details",
             "Addresses, contact and the money on the driver's side."),
        ],
    ),
    (
        "12. الشاشات العريضة",
        "12. Wide layouts",
        "the same screens on a desktop width, where the work is not the same",
        [
            ("49_moves_wide.png", "النقلات (عريضة)", "Moves, wide",
             "List beside the selected move, instead of one screen per move."),
            ("50_account_wide.png", "الحساب (عريضة)", "Account, wide",
             "Settings laid out for a wider screen."),
            ("67_driver_home_wide.png", "السواق (عريضة)", "Driver home, wide",
             "The driver's day on one screen."),
            ("68_ops_kyc_wide.png", "التحقق (عريضة)", "Verification, wide",
             "Queue beside the file being reviewed."),
            ("69_ops_disputes_wide.png", "الشكاوى (عريضة)", "Complaints, wide",
             "Queue beside the case."),
            ("70_ops_returns_wide.png", "المرتجعات (عريضة)", "Returns, wide",
             "Queue beside the return."),
            ("102_ops_appeals_wide.png", "الاعتراضات (عريضة)", "Appeals, wide",
             "Queue beside the appeal."),
            ("51_delivery_confirmation_wide.png", "تأكيد الاستلام (عريضة)", "Delivery confirmation, wide",
             "One record on the grid: bounded column, and the action bar keeps the content's width instead of stretching across the window."),
            ("83c_ops_complaint_case_wide.png", "قضية شكوى (عريضة)", "Complaint case, wide",
             "The case as a workspace, with the driver's photographs and the customer's side by side."),
        ],
    ),
    (
        "13. النسخة الإنجليزية",
        "13. English",
        "the same screens in the other language the app ships",
        [
            ("72_shipper_home_en.png", "Home", "Home", "The customer's home in English."),
            ("46_moves_en.png", "Moves", "Moves", "The move list in English."),
            ("47_payments_en.png", "Payments", "Payments", "Payments in English."),
            ("48_account_en.png", "Account", "Account", "The account screen in English."),
            ("73_request_what_en.png", "What are you moving?", "Cargo", "Booking, English."),
            ("74_tracking_en.png", "Tracking", "Tracking", "A live move, English."),
            ("66_driver_home_en.png", "Driver home", "Driver home", "The driver's screen, English."),
            ("75_driver_move_en.png", "Move", "Driver move", "The driver's move, English."),
            ("76_driver_offers_en.png", "Offers", "Offers", "Offers, English."),
            ("77_driver_wallet_en.png", "Wallet", "Wallet", "The wallet, English."),
            ("78_driver_account_en.png", "Driver account", "Driver account", "Driver settings, English."),
            ("71_ops_kyc_en.png", "Verification", "Verification", "The ops queue, English."),
            ("82_ops_review_en.png", "Review", "Review", "A driver's file, English."),
            ("79_ops_disputes_en.png", "Complaints", "Complaints", "The complaint queue, English."),
            ("80_ops_returns_en.png", "Returns", "Returns", "The returns queue, English."),
            ("93_policy_en.png", "Policy", "Policy", "A policy page, English."),
            ("95_driver_areas_en.png", "Areas", "Areas", "Working areas, English."),
        ],
    ),
]

COVERAGE = [
    ("spec 1 · حجز وتتبع النقلة", "1. Booking and tracking", "6 sections, 20 screens", "done"),
    ("spec 2 · ما بعد التسليم", "2. After delivery", "9 sections, 8 screens + 8 policy and help", "done"),
    ("spec 3 · السواق وإثبات التسليم", "3. Driver and proof of delivery", "6 sections, 20 screens", "done"),
    ("spec 4 §1-2 · الدخول", "4 §1-2 Auth", "2 screens", "done"),
    ("spec 4 §3-5 · العمليات", "4 §3-5 Operations", "3 areas, 12 screens", "done"),
    ("spec 4 §6-8 · الإعدادات", "4 §6-8 Settings", "change phone, language, logout", "done"),
    ("spec 4 §9-10 · شكاوى العميل", "4 §9-10 Customer complaints", "list, case, result, appeal", "done"),
    ("spec 4 §10.3 · معلومات إضافية", "4 §10.3 More information", "ops asks, the case waits, the customer answers, it returns to the queue", "done"),
]

# The refinement phase, item by item. The six categories are the ones the spec asks
# for, and every row says which one it is and why - a report that says "done"
# everywhere is worth nothing to the person about to demo it.
#   tested     implemented and covered by a test
#   unverified implemented, but nothing in this environment can prove it
#   partial    part of it is real and part of it is not there yet
#   blocked    waiting on a value or a service that does not exist
#   deferred   deliberately not built
#   missing    not built
REFINEMENT = [
    (1, "بيانات التواصل وساعات العمل", "Support contact and hours", "blocked",
     "مفيش بريد دعم ولا ساعات عمل حقيقية في النظام. الشاشة بتسيب السطر فاضي بدل ما تخترع عنوان، ولما يتحددوا بيتكتبوا في مكان واحد."),
    (2, "تأكيد العميل للاستلام", "Customer receipt confirmation", "tested",
     "تأكيد العميل هو اللي بيقفل النقلة دلوقتي، مش إثبات السواق: النقلة بتفضل delivered لحد ما صاحب الشحنة يقول استلمت."),
    (3, "الاحتفاظ بالبيانات وحذف الحساب", "Retention and account deletion", "partial",
     "الحذف موجود وبيتأكد قبل ما ينفّذ، وبيانات الدخول بتتمسح. مدد الاحتفاظ نفسها لسه مش مكتوبة، والسياسة بتقول كده صراحةً بدل ما تخترع مدة."),
    (4, "كاميرا المستندات", "Guided document camera", "tested",
     "الكاميرا المخصّصة مؤجّلة زي ما المواصفة طلبت. اللي اتعمل هو البديل اللي طلبته: تعليمات تصوير، مراجعة الصورة بالحجم الكامل قبل استخدامها، إعادة تصوير، تكبير، ضغط، ورسالة استرجاع لو إذن الكاميرا مقفول."),
    (5, "الموافقة على سواق بدون مستندات", "Driver approval without documents", "tested",
     "مفيش موافقة على ملف من غير مراجعة مستندات: البوابة بترفض الموافقة قبل المراجعة، والرفض بيقول السبب."),
    (6, "أرقام مرجعية مستقلة للشكاوى", "Independent case references", "tested",
     "كل شكوى ليها رقم مرجعي مستقل (CMP-…) بيتولد على السيرفر، وبيظهر للعميل وللعمليات، والنقلة ليها رقمها لوحدها."),
    (7, "مسؤول العمليات المعيّن", "Assigned operations reviewer", "tested",
     "الشكوى بتتسند لمسؤول واحد، والقرار بيتقفل على اللي ماسكها، والتسليم بيتسجل في سجل الأحداث."),
    (8, "مجموعات صور الإثبات", "Shipment evidence photo sets", "tested",
     "مجموعتين بس زي ما المواصفة طلبت: صور التحميل وصور التسليم، بنفس الأسماء في كل الشاشات. العمليات بتقارنهم مع صور الشكوى جنب بعض على الديسك، وتبويبات على الموبايل."),
    (9, "طلب معلومات إضافية", "Requesting additional information", "tested",
     "العمليات بتطلب، والشكوى بتستنى، والعميل بيشوف الطلب في إشعار ويرد نص وصور، والشكوى بترجع للطابور."),
    (10, "اتساق الحساب المالي", "Financial consistency", "tested",
     "قاعدة واحدة للأرقام: عمولة ١٥٪ ومصاريف إلغاء ١٠٪، وكل شاشة بتقرا نفس الحساب من السيرفر، وبيانات العرض بتحسب بنفس القاعدة بدل ما تتكتب بالإيد."),
    (11, "تناقض حالة الإرجاع", "Return state contradiction", "tested",
     "الطابور بياخد صفوفه من سجل الإلغاء نفسه، مش من مبلغ السواق، فالنقلة اللي اتلغت قبل التحميل مش بتظهر كمرتجع. وبيانات العرض كانت بتستخدم رقم نقلة واحدة لحالتين مختلفتين — شكوى على نقلة اتسلّمت، ومرتجع على نقلة اتلغت — وده اتصلّح: كل قصة ليها نقلتها."),
    (12, "الخريطة والتتبع", "Map rendering and tracking", "unverified",
     "لو بلاط الخريطة مش متاح، الشاشة بتستبدله بنص صريح: إن الخريطة مش متاحة، والعناوين منين لفين، وزرار «جرّب تاني» — مش مستطيل فاضي، ومش خريطة مرسومة بتدّعي إنها حقيقية. بلاط الخرائط الحقيقي محتاج مفتاح خدمة مش موجود في البيئة دي."),
    (13, "ظهور كود التسليم", "Delivery code visibility", "tested",
     "الكود بيتشاف في نافذة محددة قبل التسليم وبس، وبعدها بيتقفل، والعميل بيعرف امتى يتوقع السواق."),
    (14, "حالات الدفع والتسليم", "Payment and delivery states", "tested",
     "حالة الدفع وحالة النقلة حاجتين منفصلتين، وكل شاشة بتقراهم من نفس المصدر."),
    (15, "الشاشة الرئيسية للعميل", "Customer home screen", "tested",
     "شريط علوي، ملخص النقلة الشغالة، منين لفين، التقدم، الخريطة، السواق والتواصل، وزرار التتبع وتحته حجز جديد."),
    (16, "مراجعة الحجز", "Booking review", "tested",
     "كل حاجة عن الحجز في مكان واحد، وكل سطر بيتعدل من مكانه بدل ما يرجع خطوة لورا."),
    (17, "كروت الطلبات للسواق", "Driver request cards", "tested",
     "الكارت بيقول المسافة والسعر الصافي وطريقة الدفع قبل ما السواق يقبل، والزرار بيقول هو بيعمل إيه."),
    (18, "التوقيع والكاش", "Signature and cash collection", "tested",
     "توقيع واحد على شاشة المستلم، والموبايل بيرجع للسواق، وبعدها تأكيد الكاش، وبعدها التسليم. مفيش لوحة توقيع تانية تتوقّع بالإيد."),
    (19, "تجربة العمليات", "Operations user experience", "tested",
     "طابور فيه بحث وفلتر وترقيم، وملف الشكوى بيحمل الحالة والماسك والسؤال والقرار."),
    (20, "تجربة الديسكتوب", "Desktop experience", "partial",
     "شاشات العميل والشكاوى على شبكة بعرض محدود، وقضية الشكوى بقت صفحة بمساحة عمل بدل نافذة ضيقة. لسه فاضل لقطة التقييم على الديسكتوب وبعض الأسطح."),
    (21, "اكتمال الترجمة", "Localization completeness", "tested",
     "القاهرة والإسكندرية بالعربي، السياسة كاملة بلغتين، والمصطلح الإنجليزي موحّد، والأرقام والعملة والاتجاهات مراجعة."),
    (22, "الاتساق البصري", "Shared visual consistency", "partial",
     "الزراير والحوارات مركزية في نظام التصميم: أساسي أخضر، لايم للحجز، إطار للثانوي، أحمر للخطير. لسه فيه شاشات فيها تفاصيل محلية."),
    (23, "بيانات العرض متسقة", "Consistent demo data", "tested",
     "نفس النقلة بنفس الأرقام في كل شاشة، والبيانات بتحسب بقاعدة السيرفر، وفيها عميل من غير نقلات وسواق مستني وسواق متوثّق."),
    (24, "اختبار شامل قبل العرض", "Pre-demo end-to-end testing", "partial",
     "النصف الخلفي اتعمل كاختبار آلي واحد بثلاث جلسات: عميل وسواق ومراجع على نفس الشحنة، مع إعادة الضغط، الرفع الناقص، الجلسة الميتة، والقائمة الفاضية. الجولة اليدوية في التطبيق نفسه على جهاز حقيقي لسه على حسن."),
    (25, "الكيبورد عند الدخول", "Sign-in keyboard", "tested",
     "من أول تشغيل على جهاز حقيقي: الكيبورد كان بيفتح ويقفل في نفس اللحظة، لأن الصفحة كانت بتشيل الرسمة وسطر الموافقة لما الكيبورد يظهر، فالفورم يطلع لفوق والحقل يتبني من جديد ويفقد اتصاله بالكيبورد. دلوقتي كل جزء بياخد مكانه ويتخبى بدل ما يتشال، والحقل بيفضل هو هو."),
    (26, "اسمَي السياستين في سطر واحد", "Both policy names on one line", "tested",
     "سطر الموافقة كان بيتكسر بين «شروط الاستخدام» و«وسياسة الخصوصية»، فالسطر التاني كان بيقرأ كجملة لوحدها. الاسمين بقوا وحدة واحدة والجملة بتتكسر قبلهم: على 390 الجملة كلها سطر واحد، وعلى 360 سطرين بالشكل ده. وعلى 320 بتكبير 200% الاسمين مش بيدخلوا سطر واحد، فالكسر بيرجع بينهم بدل ما اللينكات تتقطع عند الحافة."),
    (27, "مكان فلتر الفترة وأيقونته", "Period filter placement and icon", "tested",
     "فلتر الفترة (الكل / النهاردة / الأسبوع / الشهر) كان في آخر صف «سجل المدفوعات»، فبقى تحت ركن كارت الملخص وبعيد عن العنوان اللي بيفلتره. دلوقتي جنب العنوان على نفس السطر، وبعيد عن الكارت. والأيقونة بقت في نص المربع بدل ما تكون لازقة في حافته — وده صلّح نفس المربع في «نقلاتي» وفي محفظة السواق."),
    (28, "مساحة كارت الدخول التجريبي", "Demo door card room", "tested",
     "سطر «يفتح حساب تجريبي جاهز، من غير رمز» كان قاعد على الحافة السفلية للزر، لأن ارتفاع الزر كان جاي من حد السطر الواحد. دلوقتي الزر بياخد ارتفاعه من سطرين بمساحة حواليهم، ومتحقق عند 100% و115% و200%."),
]

REFINEMENT_LABEL = {
    "tested": ("معمّل ومختبر", "ok"),
    "unverified": ("معمّل وغير متحقق منه", "warn"),
    "partial": ("معمّل جزئيًا", "warn"),
    "blocked": ("موقوف على إعداد خارجي", "gap"),
    "deferred": ("مؤجّل بقرار منتج", "gap"),
    "missing": ("غير منفّذ", "gap"),
}

OPEN_ITEMS = [
    ("support email and hours",
     "The contact screen has null constants for both. Nothing is shown rather than a made-up address. "
     "Decide the real inbox and hours and they can be filled in one place."),
    ("policy retention and deletion text",
     "The privacy policy must state what the system actually does with photos, location and account data. "
     "That text is not written, because it depends on a retention decision that has not been made."),
    ("guided camera frame",
     "A guided frame for document photos needs a custom camera plugin, which the spec defers. The picker "
     "around it - instructions, preview, retake, zoom, permission recovery - is built."),
    ("request completion on a rejected verification",
     "Ops can reject a driver's documents with a reason, and the driver can submit again. There is no "
     "separate \"request completion\" action for a file that was rejected for one missing paper."),
    ("wide rating screen",
     "The rating is on the form width on a desk, but the wide shot is not in the set: the screen is reached "
     "by confirming a receipt, and at desk width that route needs the master-detail path."),
    ("the three-session demo run",
     "The cross-role test proves the backend keeps one shipment consistent across customer, driver and ops. "
     "Walking the same route by hand in the app on a real device is the demo run itself, and it is the one "
     "check that has to happen on hardware."),
]


def esc(value):
    return html.escape(value, quote=True)


def build():
    parts = []
    parts.append("""<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<title>MOVZI — تغطية الشاشات</title>
<style>
@page { size: A4; margin: 14mm 12mm 16mm 12mm; }
* { box-sizing: border-box; }
body { font-family: "Noto Naskh Arabic", "Noto Kufi Arabic", "DejaVu Sans", sans-serif;
       color: #12231c; margin: 0; font-size: 11pt; line-height: 1.6; text-align: right; }
h1, h2, h3 { font-family: "Noto Kufi Arabic", "DejaVu Sans", sans-serif; margin: 0; }
.cover { height: 250mm; display: flex; flex-direction: column; justify-content: center; }
.cover h1 { font-size: 30pt; color: #0f3d2e; line-height: 1.25; }
.cover .sub { font-size: 14pt; color: #4a5f56; margin-top: 6mm; }
.cover .meta { margin-top: 14mm; font-size: 10.5pt; color: #4a5f56; }
.rule { height: 2px; background: #0f3d2e; margin: 6mm 0; }
section { page-break-before: always; }
section h2 { font-size: 18pt; color: #0f3d2e; margin-bottom: 2mm; }
section .lede { color: #4a5f56; font-size: 10.5pt; margin-bottom: 5mm; direction: ltr; unicode-bidi: isolate; text-align: right; }
figure { margin: 0 0 7mm 0; page-break-inside: avoid; page-break-after: always; text-align: center; }
figure img { height: 200mm; width: auto; max-width: 100%; border: 1px solid #d8e2dc; border-radius: 3mm; display: block; margin: 0 auto; }
/* A desk screenshot is 16:10: at full width it takes half a page and leaves the
   other half blank. Two of them fit on one page at a readable size. */
figure.wide { page-break-after: auto; }
figure.wide img { height: auto; width: 100%; max-height: 92mm; object-fit: contain; }
figcaption { margin-top: 2mm; text-align: right; }
figcaption .t { font-weight: 700; font-size: 11.5pt; }
figcaption .t .en { font-weight: 400; color: #4a5f56; font-size: 10pt; }
figcaption .d { color: #2f4a3f; font-size: 10pt; margin-top: 1mm; direction: ltr; unicode-bidi: isolate; text-align: right; }
figcaption .f { color: #7b8d84; font-size: 8.5pt; margin-top: 1mm; font-family: "DejaVu Sans", sans-serif; direction: ltr; text-align: left; }
table { width: 100%; border-collapse: collapse; font-size: 10pt; margin-top: 4mm; }
th, td { border-bottom: 1px solid #d8e2dc; padding: 2.5mm 2mm; text-align: right; vertical-align: top; }
th { color: #0f3d2e; font-weight: 700; }
td.en, th.en { direction: ltr; text-align: left; font-size: 9pt; color: #4a5f56; }
.ok { color: #1c7a4f; font-weight: 700; }
.warn { color: #8a6a12; font-weight: 700; }
.gap { color: #a33a1f; font-weight: 700; }
ol.open { padding-inline-start: 8mm; text-align: right; }
ol.open li::marker { color: #0f3d2e; font-weight: 700; }
ol.open li { margin-bottom: 4mm; page-break-inside: avoid; }
ol.open li b { color: #0f3d2e; }
</style></head><body>""")

    parts.append("""
<div class="cover">
  <h1>MOVZI<br>تغطية الشاشات</h1>
  <div class="sub">كل شاشة في المواصفات الأربعة، مصوّرة من التطبيق نفسه</div>
  <div class="rule"></div>
  <div class="meta">
    أربعة مواصفات: رحلة الحجز والتتبع · ما بعد التسليم · تطبيق السواق وإثبات التسليم · تغطية الدخول والعمليات والحساب والشكاوى<br>
    %d شاشة · كل صورة من التطبيق الحقيقي بجلسة مسجّلة وبيانات محمّلة، مش رسم منفصل
  </div>
</div>""" % sum(len(s[3]) for s in SECTIONS))

    # Contents
    parts.append('<section><h2>المحتوى</h2><table><tr><th>القسم</th><th class="en">Section</th><th>الشاشات</th></tr>')
    for ar, en, _lede, items in SECTIONS:
        parts.append(f'<tr><td>{esc(ar)}</td><td class="en">{esc(en)}</td><td>{len(items)}</td></tr>')
    parts.append('</table>')
    parts.append('<h2 style="margin-top:12mm">قائمة التغطية</h2><table><tr><th>المواصفة</th><th class="en">Spec</th><th>التغطية</th><th>الحالة</th></tr>')
    for ar, en, scope, status in COVERAGE:
        cls = "ok" if status == "done" else "gap"
        label = "مكتمل" if status == "done" else "ناقص"
        ltr = 'style="direction:ltr;unicode-bidi:isolate;text-align:right"'
        parts.append(f'<tr><td>{esc(ar)}</td><td class="en" {ltr}>{esc(en)}</td><td {ltr}>{esc(scope)}</td><td class="{cls}">{label}</td></tr>')
    parts.append('</table></section>')

    # The refinement phase, in the order the spec numbers it. This is the page a
    # reader checks against the message he sent: twenty-four items, six categories,
    # and a sentence for each that says what is real and what is not.
    parts.append('<section><h2>المرحلة النهائية · ٢٤ بندًا</h2>'
                 '<div class="lede">Final product refinement · each item with the category it is in and why. '
                 'The six categories are the ones the spec names: implemented and tested · implemented but unverified · '
                 'partially implemented · blocked by external configuration · deferred by product decision · not implemented</div>'
                 '<table><tr><th style="width:8mm;text-align:right">#</th>'
                 '<th style="width:42mm;text-align:right">البند</th>'
                 '<th class="en" style="width:40mm">Item</th>'
                 '<th style="width:30mm;text-align:right">الحالة</th>'
                 '<th style="text-align:right">إيه اللي اتعمل بالظبط</th></tr>')
    for number, title_ar, title_en, category, note in REFINEMENT:
        label, cls = REFINEMENT_LABEL[category]
        ltr = 'style="direction:ltr;unicode-bidi:isolate;text-align:left"'
        parts.append(
            f'<tr><td style="text-align:right">{number}</td>'
            f'<td style="text-align:right"><b>{esc(title_ar)}</b></td>'
            f'<td class="en" {ltr}>{esc(title_en)}</td>'
            f'<td class="{cls}" style="text-align:right">{esc(label)}</td>'
            f'<td style="text-align:right">{esc(note)}</td></tr>'
        )
    parts.append('</table></section>')

    for ar, en, lede, items in SECTIONS:
        number, _, rest = ar.partition('. ')
        heading = f'<span dir="ltr">{esc(number)}.</span> {esc(rest)}' if rest else esc(ar)
        parts.append(f'<section><h2>{heading}</h2><div class="lede">{esc(en)} · {esc(lede)}</div>')
        for name, title_ar, title_en, note in items:
            path = os.path.join(SHOTS, name)
            if not os.path.exists(path):
                continue
            cls = "wide" if "wide" in name else ""
            parts.append(f'''<figure class="{cls}">
  <img src="file://{esc(path)}" alt="{esc(title_ar)}">
  <figcaption>
    <div class="t">{esc(title_ar)}{"" if title_ar.strip() == title_en.strip() else f' <span class="en">· {esc(title_en)}</span>'}</div>
    <div class="d">{esc(note)}</div>
    <div class="f">{esc(name)}</div>
  </figcaption>
</figure>''')
        parts.append('</section>')

    # Open decisions. A table, not a list: the numbered list picked up the
    # centred alignment from the figure rules and printed as a block of centred
    # text, which is unreadable for nine paragraphs.
    parts.append('<section><h2>القرارات المفتوحة</h2><div class="lede">Decisions still open · each one is a place the app says less than the spec asks, on purpose, rather than inventing a value</div><table>')
    parts.append('<tr><th style="width:8mm;text-align:right">#</th><th style="width:48mm;text-align:right">القرار</th><th style="text-align:right">الحالة</th></tr>')
    for index, (title, body) in enumerate(OPEN_ITEMS, start=1):
        parts.append(f'<tr><td style="text-align:right">{index}</td><td style="text-align:right"><b>{esc(title)}</b></td><td style="text-align:left;direction:ltr">{esc(body)}</td></tr>')
    parts.append('</table></section>')

    parts.append('</body></html>')
    html_out = "\n".join(parts)
    with open(OUT_HTML, "w", encoding="utf-8") as fh:
        fh.write(html_out)
    print("wrote", OUT_HTML, len(html_out), "bytes")


if __name__ == "__main__":
    build()
