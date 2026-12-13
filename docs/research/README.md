# The research behind MOVZI

These are the source documents the product was built from, kept here so the reasoning is
traceable rather than remembered. They were produced in November 2026, before the brand and
before the pivot to light freight, and two things about them matter when reading:

**They describe heavy trucking, not what MOVZI now is.** The first six reports scope the
business as an "Uber for trailers": Trella, Naqla, port container chassis, 40-foot trailers,
reefer units, LTRA carrier licensing for heavy vehicles. The business plan and the canvas that
followed — both dated December 2026 and both branded MOVZI — moved the same thesis down to
light freight: a fridge, an appliance, cartons, a small commercial load, carried by a ربع نقل,
a نص نقل or a جامبو. The market logic survived the move; the vehicle economics did not, which
is why the numbers in the light-freight plan are the ones this build uses.

**Almost every number in them is a planning assumption, not a measurement.** They say so
themselves, repeatedly, and they are right to. The documents carry explicit verification notes:
commission rates are illustrative, market sizes are top-down estimates passed through a
secondary source, competitor funding figures are historical, and the cost tables are built on
supplier quotes that have not been collected. Treat them as a hypothesis set, not as facts.
The business plan's own "what to verify before submission" section is the honest version of
this.

| File | What it is | Still true? |
|---|---|---|
| `01-competitors.pdf` | The Egyptian freight market and who is already in it: Trella, Naqla, inDrive Freight, Tawsila, and the informal broker network | The competitive picture holds. The heavy-freight framing does not. |
| `02-customer-and-business-model.pdf` | Target segments, market sizing, the initial business model | Segments and sizing method hold; the numbers are assumptions |
| `03-initial-architecture.pdf` | The first technical architecture: Flutter, modular monolith, PostGIS, offline GPS, payments, KYC, PDPL hosting | The patterns all survive into `docs/ARCHITECTURE.md`. The heavy-vehicle specifics do not. |
| `04-idea-stage-additions.pdf` | The differentiators and how to validate them before spending | This is the most valuable document in the set, and it is why `docs/FEATURES.md` exists |
| `05-grants-and-competitions.pdf` | Funding programmes and their dates | Dates go stale fast; check each programme's own page before applying |
| `06-cost-mvp-and-full.pdf` | Cost to MVP, to launch, to national scale | Supplier quotes were never collected; treat as an order of magnitude |
| `MOVZI-business-plan-v4.pdf` | The current business plan: light freight, unit economics, funding ask, milestones | This is the current direction |
| `MOVZI-business-model-canvas-v2.pdf` | The one-page canvas: partners, activities, value, segments, costs, revenue | Current |
| `concept-conversation.md` | The founder's own description of the product, in his words, and the vehicle categories he wants | This is where the customer and driver screens came from |

## What the build took from them

- **From 03:** the modular monolith, Flutter for both apps, the offline-first driver client, the
  KYC workflow, the proof-of-delivery design, the payments reality (cash first, licensed
  aggregator second, no stored-value wallet), and hosting in Egypt for PDPL.
- **From 04:** the four differentiators — return-leg matching, fast payout, proof of delivery,
  and specialisation — plus the discipline of validating before building.
- **From the concept conversation:** the category structure (light and medium at launch, cold
  and heavy later), the Egyptian vehicle names, and the principle that the customer describes
  the load rather than choosing a truck.
- **From the business plan:** the 15% commission as the illustrative take rate, the unit
  economics, and the pilot-corridor discipline.

## Where the source PDFs are

The nine source documents — the six research reports, the business plan and the canvas — are
not in this repository. They are the founder's own files, held outside it, because they contain
third-party research that has not been cleared for distribution. This README, and the summary
in it, is what the repository keeps. If you are reading this as a team member, ask Hassan for
the originals.

The one exception kept here is `concept-conversation.md`, which is the founder's own description
of the product and is what the customer and driver screens were built from.
