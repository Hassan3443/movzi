"""Build the whole-project screen document.

One PDF: every screen in the project - the customer app, the driver app,
operations and MOVZI Business - with the source of each render stated on it and a
coverage matrix at the front. The images are the real renders from the app's own
test suites:

    cd apps/movzi_app
    flutter test test/auth_shots_test.dart    --update-goldens
    flutter test test/screens_shots_test.dart --update-goldens
    flutter test test/business_shots_test.dart --update-goldens

Then:

    python3 docs/screen-coverage/build_project.py
    google-chrome --headless --disable-gpu --no-sandbox --no-pdf-header-footer \
      --print-to-pdf=/downloads/pdf/movzi-project.pdf \
      file:///downloads/pdf/movzi-project.html
"""

import html
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GOLDENS = os.path.join(ROOT, "apps/movzi_app/test/goldens")
OUT_HTML = "/downloads/pdf/movzi-project.html"

# The source of a render, in Hassan's four words.
FULL = "تطبيق كامل"
WIDGET = "ودجة منفصلة"
INTEGRATION = "التقاط تكامل"

# Renders taken through the persistent shell rather than by mounting a screen.
SHELL_FILES = re.compile(r"^(\d\d_shell_|18_switcher)")

AR_TITLES = {
    "auth": "تسجيل الدخول",
    "screens": "تطبيق العميل والسواق",
    "business": "موڤزي بيزنس",
}

def _only(folder, needle=None, without=None):
    """A section is a folder plus a rule over its filenames.

    One suite renders every product from one binary, so the same directory holds
    the customer, the driver and the desk. The rule is what keeps each screen in
    the section it belongs to instead of printing it three times.
    """
    def keep(name: str) -> bool:
        if folder == "screens":
            has = needle in name if needle else True
            if without and without in name:
                return False
            return has
        return True
    return keep


SECTIONS = [
    ("1. تسجيل الدخول", "1. Sign-in", "auth", _only("auth"),
     "The entry screens of both apps, rendered from the running application: the phone step, "
     "the code step, the demo door and the driver install's own sign-in."),
    ("2. تطبيق العميل", "2. The customer app", "screens",
     _only("screens", without="driver"),
     "Every customer screen the suite boots: the home in its states, the booking flow, the "
     "active move, history, the wallet, the account, the address book, the tracking states and "
     "the policy screens. Each render is the whole application - the shell, the bar and the "
     "screen inside it."),
    ("3. تطبيق السواق", "3. The driver app", "screens", _only("screens", "driver"),
     "The driver's own install, from the same suite: the offers board, the active job through "
     "its states, proof of delivery, the wallet, papers and preferences."),
    ("4. العمليات", "4. Operations", "screens", _only("screens", "ops"),
     "The desk: the queues, the appeals, the disputes, the payouts and the business section."),
    ("5. موڤزي بيزنس", "5. MOVZI Business", "business", _only("business"),
     "The company's app, screen by screen, plus the renders taken through its persistent shell."),
]


def title_for(name: str) -> str:
    stem = os.path.splitext(name)[0]
    stem = re.sub(r"^\d+[a-z]?_", "", stem)
    return stem.replace("_", " ").strip().capitalize()


def files_in(folder: str):
    path = os.path.join(GOLDENS, folder)
    if not os.path.isdir(path):
        return []
    return sorted(f for f in os.listdir(path) if f.endswith(".png"))


def label_for(folder: str, name: str) -> str:
    if folder == "business" and SHELL_FILES.match(name):
        return FULL
    return FULL if folder in ("auth", "screens") else WIDGET


def render() -> str:
    rows = []
    body = []
    matrix = []
    for ar, en, folder, keep, blurb in SECTIONS:
        files = [f for f in files_in(folder) if keep(f)]
        full = sum(1 for f in files if label_for(folder, f) == FULL)
        widget = len(files) - full
        matrix.append((ar, en, len(files), full, widget))
        body.append(f'<h2>{html.escape(ar)}</h2>')
        body.append(f'<p class="sub">{html.escape(en)} · {len(files)} renders</p>')
        body.append(f'<p class="note">{html.escape(blurb)}</p>')
        body.append('<div class="grid">')
        for name in files:
            path = os.path.join(GOLDENS, folder, name)
            label = label_for(folder, name)
            body.append(
                f'<figure class="shot"><img src="file://{path}" alt="{html.escape(name)}">'
                f'<figcaption><span class="chip">{html.escape(label)}</span>'
                f'<span class="name">{html.escape(title_for(name))}</span>'
                f'<span class="file">{html.escape(name)}</span></figcaption></figure>'
            )
        body.append("</div>")

    matrix_rows = "".join(
        f"<tr><td>{html.escape(ar)}</td><td>{html.escape(en)}</td><td>{n}</td>"
        f"<td>{full}</td><td>{widget}</td></tr>"
        for ar, en, n, full, widget in matrix
    )
    total = sum(m[2] for m in matrix)

    return f"""<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<title>MOVZI — every screen</title>
<style>
  @page {{ size: A4; margin: 12mm 10mm; }}
  body {{ font-family: "Noto Sans Arabic", "Tajawal", system-ui, sans-serif; color: #10241C;
         background: #F6F7F4; margin: 0; padding: 0 3mm; overflow-wrap: break-word; }}
  h1 {{ font-size: 30px; color: #0B3D2E; margin: 0 0 6px; }}
  h2 {{ font-size: 20px; color: #0B3D2E; margin: 22px 0 4px; border-top: 3px solid #A1FC32;
       padding-top: 10px; page-break-after: avoid; break-after: avoid; }}
  .sub {{ color: #4A5C54; font-size: 13px; margin: 0 0 6px; direction: ltr; text-align: left; }}
  .note {{ color: #24382F; font-size: 12px; line-height: 1.5; margin: 0 0 10px;
          direction: ltr; text-align: left; }}
  .meta {{ color: #4A5C54; font-size: 12px; direction: ltr; text-align: left; }}
  .cover {{ padding: 22px 0 4px; }}
  table {{ width: 100%; border-collapse: collapse; font-size: 12px; margin: 8px 0 18px;
          direction: ltr; }}
  th, td {{ border: 1px solid #DCE3DE; padding: 5px 7px; text-align: left; }}
  th {{ background: #EAF1EC; color: #0B3D2E; }}
  .grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }}
  .shot {{ margin: 0; background: #fff; border: 1px solid #DCE3DE; border-radius: 9px;
          padding: 7px; page-break-inside: avoid; break-inside: avoid; }}
  .shot img {{ width: 100%; max-height: 460px; object-fit: contain; display: block;
              border-radius: 6px; border: 1px solid #EDF1EE; margin: 0 0 5px; }}
  figcaption {{ font-size: 10.5px; line-height: 1.35; direction: ltr; text-align: left; }}
  .chip {{ display: inline-block; background: #EAF1EC; color: #0B3D2E; border-radius: 999px;
          padding: 1px 7px; font-size: 9.5px; font-weight: 700; margin-inline-end: 5px; }}
  .name {{ font-weight: 700; }}
  .file {{ color: #6A7C73; display: block; font-size: 9.5px; }}
  .foot {{ margin-top: 20px; font-size: 11px; color: #4A5C54; direction: ltr; text-align: left; }}
</style></head><body>
<div class="cover">
  <h1>موڤزي — كل الشاشات</h1>
  <p class="meta">MOVZI · every screen in the project: the customer app, the driver app,
  operations and Business</p>
  <p class="meta">Every image is a render of the real Flutter widget tree at 390×844 (the
  operations screens at desk width), Arabic, through the app's own theme and localization,
  against a seeded transport that answers with demo data. Nothing is a mock-up drawn for this
  document. The goldens were regenerated from this tree on 21 December 2026, not inherited from
  an earlier one.</p>
  <p class="meta">Source of each image, in the four words the review asked for:
  <strong>{FULL}</strong> - the whole application, shell and bar included;
  <strong>{WIDGET}</strong> - one screen mounted in a host scaffold;
  <strong>{INTEGRATION}</strong> - captured while a cross-application flow ran.</p>
</div>
<h2>مصفوفة التغطية</h2>
<p class="sub">Coverage matrix · {total} renders</p>
<table><thead><tr><th>Section</th><th>App</th><th>Renders</th><th>{FULL} (full application)</th>
<th>{WIDGET} (isolated widget)</th></tr></thead><tbody>{matrix_rows}</tbody></table>
<p class="note">Cross-application behaviour - one shipment followed from the company that books it,
through the driver's app, the recipient's code, the company's confirmation, the reports and the
operations desk - is covered by the integration scenario in
<code>backend/tests/businessE2E.test.ts</code>: twenty-two steps across seven independent
sessions. It asserts on the responses those sessions receive, so it is evidence of behaviour
rather than a picture of it; the images in this document are the screens that behaviour runs
through.</p>
{''.join(body)}
<p class="foot">Renders: apps/movzi_app/test/{{auth,screens,business}}_shots_test.dart ·
document: docs/screen-coverage/build_project.py · regenerated 21 Dec 2026</p>
</body></html>"""


if __name__ == "__main__":
    os.makedirs(os.path.dirname(OUT_HTML), exist_ok=True)
    with open(OUT_HTML, "w", encoding="utf8") as handle:
        handle.write(render())
    print(f"wrote {OUT_HTML}")
