# Screen coverage document

`build.py` renders the single PDF that walks every screen of the four specs
(booking and tracking, after delivery, the driver's proof of delivery, and
coverage: auth, operations, settings, customer complaints).

The images it reads come from the review set the shot suite writes
(`apps/movzi_app/test/screens_shots_test.dart`, goldens copied to
`/downloads/screens-driver-ops`). Run the suite first, then:

    python3 build.py
    google-chrome --headless --disable-gpu --no-sandbox \
      --no-pdf-header-footer \
      --print-to-pdf=/downloads/pdf/movzi-screens.pdf \
      file:///downloads/pdf/movzi-screens.html

The document carries the coverage table (spec section, what it covers, done or
not) and the decisions still open. Both live at the bottom of `build.py`, so a
wording or ordering change is one edit and a re-render.
