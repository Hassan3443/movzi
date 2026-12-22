"""Build the MOVZI Business screen document.

One PDF: every Business screen Hassan asked for, in the order the spec walks them
(sections 4, 5, 7, 8, 9, 11-19), plus the separated driver application and the
wrong-app guard. The images are the real renders from
`apps/movzi_app/test/business_shots_test.dart`:

    cd apps/movzi_app
    flutter test test/business_shots_test.dart --update-goldens

Then:

    python3 docs/screen-coverage/build_business.py
    google-chrome --headless --disable-gpu --no-sandbox \
      --no-pdf-header-footer \
      --print-to-pdf=/downloads/pdf/movzi-business.pdf \
      file:///downloads/pdf/movzi-business.html
"""

import html
import os

SHOTS = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "apps/movzi_app/test/goldens/business",
)
OUT_HTML = "/downloads/pdf/movzi-business.html"

# (arabic section, english section, spec reference, [(file, arabic title, english, what it shows)])
SECTIONS = [
    (
        "1. أول ما يفتح الحساب",
        "1. The first thing a new account sees",
        "spec 4 · personal or business",
        [
            ("01_choice.png", "هتستخدم موڤزي في إيه؟", "Personal or business?",
             "The question a new account is asked once. Two tappable cards, a selected state, "
             "one primary action. There is no driver link here because the driver app is a "
             "separate install and a store link to nothing would be a fake button."),
        ],
    ),
    (
        "2. تسجيل البيزنس",
        "2. Business onboarding",
        "spec 5 · three steps, one transaction",
        [
            ("02_onboarding.png", "عرّفنا على شغلك", "Tell us about your business",
             "Step two of three: name, category, governorate, area and the main branch address. "
             "The company, the owner membership and the main branch are created in one "
             "transaction, and a retried request returns the same company instead of a second one."),
        ],
    ),
    (
        "3. الرئيسية",
        "3. The business home",
        "spec 7 · dashboard",
        [
            ("03_dashboard.png", "الرئيسية", "Home",
             "The company header with the branch filter, the role and the workspace switcher; the "
             "lime booking action; today's four metrics; quick actions; what needs attention; and "
             "the live shipments. Every number is counted by the server from this company's own "
             "rows at the moment of the request."),
            ("17_dashboard_manager.png", "الرئيسية بدور المدير", "The home as a manager",
             "The same screen, same company, same day, signed in as a manager: the spending "
             "tile carries the company's completed cost and the role line says مدير. The "
             "difference between this render and the dispatcher's below is the API's answer, "
             "not a widget hidden in the client."),
            ("17_dashboard_dispatcher.png", "الرئيسية بدور منظّم النقلات", "The home as a dispatcher",
             "Signed in as a dispatcher: the role line says منظّم نقلات, the spending tile shows "
             "a dash instead of an amount, and every shipment card says the cost is hidden for "
             "this role. The server sent no cost field at all on these responses."),
            ("17_dashboard_accountant.png", "الرئيسية بدور المحاسب", "The home as an accountant",
             "Signed in as an accountant: the money is visible and the booking action is not "
             "part of this role's capabilities. An accountant reads the cost of the company's "
             "moves and cannot create or cancel one."),
            ("18_switcher.png", "تبديل مساحة العمل", "The workspace switcher",
             "The personal account and every company this person belongs to, each row carrying "
             "the role they hold there. Switching company or role remounts the business shell, "
             "so no screen keeps the previous role's numbers."),
            ("20_dashboard_error.png", "الرئيسية لما السيرفر مش متاح", "The home when the server is unreachable",
             "The error state: what the person can do about it, not the exception the "
             "stack produced. The technical detail stays in the log; the retry is one tap."),
            ("04_dashboard_empty.png", "جاهز لأول نقلة؟", "Before the first move",
             "The empty state a newly created company sees: no fabricated metrics, no zeroed "
             "charts, one clear action."),
        ],
    ),
    (
        "4. حجز نقلة",
        "4. Quick booking",
        "spec 9 · reuse the quote engine",
        [
            ("21_booking_denied.png", "طلب جديد لدور المحاسب", "New shipment, as an accountant",
             "A role that cannot book is told so in words, with the role it holds. The "
             "button is absent, not disabled, and the server refuses the call as well."),
            ("06_booking_step1.png", "نقلة جديدة", "New shipment",
             "Pickup from a saved branch, a saved customer or a new recipient, the company's own "
             "order number, driver instructions and internal notes kept apart. The price is "
             "produced by the same quote endpoint the customer app uses; this screen never "
             "computes money."),
        ],
    ),
    (
        "5. النقلات والتقارير",
        "5. Shipments and reports",
        "spec 15, 16 · history, filters, stated denominators",
        [
            ("05_shipments.png", "نقلات الشركة", "Company shipments",
             "Search, status filters and server-side paging over the company's own history: "
             "reference, the company's order number, recipient, branch, destination, driver, "
             "cost and status, with cancel where the role allows it."),
            ("14_shipments_no_cost.png", "نفس القائمة لدور منظّم النقلات", "The same list for a dispatcher",
             "A dispatcher books and tracks moves but does not see what the company pays for "
             "them: the cost column says the cost is hidden for this role rather than printing "
             "a zero. This is a server decision, not a hidden button."),
            ("19_reports_empty.png", "التقارير قبل أول نقلة", "Reports before the first shipment",
             "The empty state: a company that has not shipped yet gets an explanation, not a "
             "screen of zeroes that reads as a failure."),
            ("07_reports.png", "التقارير", "Reports",
             "Completed cost, shipment count, completed, live and cancelled, average per "
             "shipment, spending by branch and a daily series, with the completion rate carrying "
             "its denominator on the card. The line under the tiles states the arithmetic: the "
             "total equals completed plus live plus cancelled plus the states none of those three "
             "names (a move still waiting for a driver, an expired one), so the four numbers "
             "always add up to the total the page opened with. There is no delay metric because "
             "the product has no promised delivery time to measure against."),
        ],
    ),
    (
        "6. مين المسؤول عن النقلة",
        "6. Who is responsible for the move",
        "spec 3 · Hassan's ownership model of 21 Dec",
        [
            ("22_dashboard_reassign.png", "الرئيسية وفيها نقلة محتاجة مسؤول جديد",
             "The home with a shipment that needs a new owner",
             "The owner is told on the home, before anything else: one line with the count, the "
             "reason and the way in. The alert appears only for the roles that hold "
             "shipments.reassign, and it leads to the shipment itself rather than to a list."),
            ("23_shipment_responsibility.png", "تفاصيل النقلة والمسؤول عنها",
             "One shipment, and who answers for it",
             "The sheet a shipment opens carries the facts the company works from: the recipient, "
             "the scheduled time, the cost where the role may see money, who is responsible now, "
             "the route and the driver, and who pays. «تغيير المسؤول عن النقلة» moves that "
             "responsibility to another active employee; the creator stays in the record and the "
             "move is audited."),
            ("24_shipment_code.png", "كود التسليم وتأكيد الاستلام",
             "The delivery code, and the company's confirmation",
             "On a delivered shipment the same sheet shows the code the receiver owns, readable "
             "only inside its window and only by the roles the server allows, with the rule "
             "written under it: the receiver is its owner and the employee is an operational "
             "stand-in. Under it the company confirms receipt on its own behalf, which the server "
             "refuses until the proof of delivery, the code and the cash collection are in place."),
        ],
    ),
    (
        "7. الشركة والفروع والعملاء والقوالب والفريق",
        "7. Company, branches, customers, templates, team",
        "spec 11-14, 18",
        [
            ("08_company.png", "الشركة", "The company",
             "Who the company is, this person's role in it, its verification state, and the doors "
             "to everything it manages. Rows the role cannot use are absent, not disabled."),
            ("09_branches.png", "الفروع والمخازن", "Branches and warehouses",
             "Three branches with their kind, address, the contact person who answers for the "
             "branch and the preferred one. The action on each row is the word «تعديل», not an "
             "icon: a dots control hides the one thing a person came to do. A branch is "
             "archived, never deleted, so every shipment keeps the address it actually left from."),
            ("10_customers.png", "العملاء", "Customers",
             "The company's private address book, with a search field that queries the server "
             "rather than filtering the page, and «إضافة عميل» opening the add form. These are "
             "recipient contacts, not MOVZI accounts, and no other company can see them."),
            ("11_templates.png", "قوالب النقل", "Templates",
             "Reusable cargo lists, with «إضافة قالب» and a word action on each row. A template "
             "stores no price: the quote is priced fresh every time it is used."),
            ("12_team.png", "فريق العمل", "The team",
             "Owner, manager, dispatcher and accountant, with the role each holds and the "
             "invitations still open. The last owner cannot be removed or demoted."),
        ],
    ),
    (
        "8. العمليات",
        "8. Operations",
        "spec 19 · the Business section",
        [
            ("13_ops_business.png", "الشركات", "Businesses",
             "The desk's view of the companies: owner, category, branches, members, shipments and "
             "account status, with suspend and restore as the only writes. The company's private "
             "customer directory is not here."),
        ],
    ),
    (
        "9. تطبيق السواق المنفصل",
        "9. The separated driver application",
        "spec 1, 2 · two installs from one codebase",
        [
            ("16_driver_app.png", "MOVZI Driver", "The driver install",
             "The driver application's own entry screen. It is built from the same codebase with "
             "its own applicationId, name, icon and build flavor, so both apps install side by "
             "side on one phone."),
            ("15_wrong_app.png", "التطبيق الغلط", "Opening the wrong app",
             "A customer account signed into the driver install (or the reverse) is told which "
             "app to open and offered a sign-out. The app never shows a screen the account is not "
             "entitled to, and the server refuses the calls either way."),
        ],
    ),
]


def render() -> str:
    parts = [
        """<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<title>MOVZI Business — screens</title>
<style>
  @page { size: A4; margin: 14mm 12mm; }
  body { font-family: "Noto Sans Arabic", "Tajawal", system-ui, sans-serif; color: #10241C;
         background: #F6F7F4; margin: 0; padding: 0 4mm; overflow-wrap: break-word; }
  p { max-width: 100%; }
  h1 { font-size: 30px; color: #0B3D2E; margin: 0 0 6px; }
  h2 { font-size: 20px; color: #0B3D2E; margin: 26px 0 4px; border-top: 3px solid #A1FC32;
       padding-top: 10px; page-break-after: avoid; break-after: avoid; }
  .sub { color: #4A5C54; font-size: 13px; margin: 0 0 10px; direction: ltr;
         text-align: left; page-break-after: avoid; break-after: avoid; }
  .cover { padding: 26px 0 6px; }
  .meta { color: #4A5C54; font-size: 12px; }
  .shot { background: #fff; border: 1px solid #DCE3DE; border-radius: 10px; padding: 12px;
          margin: 10px 0 18px; page-break-inside: avoid; }
  /* A render is 728x1577: at full width it is taller than the space a shot has on
     an A4 page, so the block is pushed to the next page and leaves a blank one.
     Capping the height keeps the image and its caption together. */
  .shot img { width: auto; max-width: 330px; max-height: 720px; display: block;
              margin: 0 auto 10px; border-radius: 8px; border: 1px solid #DCE3DE; }
  .title { font-size: 15px; font-weight: 700; margin: 0 0 2px; }
  .en { font-size: 12px; color: #4A5C54; margin: 0 0 6px; direction: ltr; text-align: left; }
  .what { font-size: 12.5px; line-height: 1.55; margin: 0; direction: ltr; text-align: left; }
  .foot { margin-top: 24px; font-size: 11px; color: #4A5C54; }
</style></head><body>
<div class="cover">
  <h1>موڤزي بيزنس — الشاشات</h1>
  <p class="sub">MOVZI Business · the screens that were built, rendered from the app itself</p>
  <p class="meta">Every image below is a render of the real Flutter widget tree at 390×844, Arabic,
  through the app's own theme and localization, against a seeded transport that answers with the
  demo company's data. Nothing is a mock-up drawn for the document.</p>
</div>
"""
    ]
    for ar, en, ref, shots in SECTIONS:
        parts.append(f'<h2>{html.escape(ar)}</h2>')
        parts.append(f'<p class="sub">{html.escape(en)} · {html.escape(ref)}</p>')
        for file, title, title_en, what in shots:
            path = os.path.join(SHOTS, file)
            if not os.path.exists(path):
                parts.append(
                    f'<div class="shot"><p class="title">{html.escape(title)}</p>'
                    f'<p class="what">MISSING RENDER: {html.escape(file)}</p></div>'
                )
                continue
            parts.append(
                f'<div class="shot"><img src="file://{path}" alt="{html.escape(file)}">'
                f'<p class="title">{html.escape(title)}</p>'
                f'<p class="en">{html.escape(title_en)}</p>'
                f'<p class="what">{html.escape(what)}</p></div>'
            )
    parts.append(
        '<p class="foot">Renders: apps/movzi_app/test/business_shots_test.dart · '
        'document: docs/screen-coverage/build_business.py</p></body></html>'
    )
    return "\n".join(parts)


if __name__ == "__main__":
    os.makedirs(os.path.dirname(OUT_HTML), exist_ok=True)
    with open(OUT_HTML, "w", encoding="utf8") as f:
        f.write(render())
    print(f"wrote {OUT_HTML}")
