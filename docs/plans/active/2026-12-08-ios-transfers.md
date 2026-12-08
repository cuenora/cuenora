# Execution plan: iOS transfer form and confirmation

- **Status:** Verified locally; not published
- **Date:** 2026-12-08
- **Roadmap task ID:** P12.08
- **Tracking issue / PR:** Not created

## Goal and scope

Record already-completed transfers from the existing native recording
entry points. Follow [Pen bD37z](../../product/accounts-and-transactions-wireframes.md)
and the [transfer policy](../../product/currencies-and-transfers.md). No backend
or Android changes, fetched rates, automatic conversion, editing, or voiding.

## Acceptance

- Select two distinct active owned accounts, including savings. Keep actual
  sent and received amounts exact, with equal amounts for the same currency.
- Show both movements and business date in review. Treat a directional quote
  discrepancy as informational. Send no write on review or cancellation.
- Recover an uncertain submission with an explicit original-body and
  original-key retry. Preserve the existing journal and recording entry points.
- After acknowledgement, refresh history and any loaded affected account
  pages with one balance reload for both transfer legs.

## Verification

| Check | Observed result |
| --- | --- |
| Baseline iOS simulator | RED: the recording flow did not expose a transfer entry. |
| Final iOS 26.5 recording tests | 4 passed: cross-currency review, canonical quote and original-body/key recovery after relaunch; same-currency validation and cancellation; both legacy recording flows. |
| Earlier full simulator scheme | 20 of 22 passed. One new case needed a scroll to reveal the review button; the other fixture omitted the required null category in the transfer response. Both passed in the final focused run. The whole scheme was not rerun. |
| Shared Android host / iOS simulator | 255 / 264 passed. |
| Independent verification | Checked journal compatibility and transfer flow. The follow-up verified canonical quote display without rewriting the original request. |
| Repository, PBX structure, whitespace | Passed. |

The iOS journal now defers supported operation kinds to the shared v1/v2
codec. The device-only namespace, signed-in owner check and exact-record
acknowledgement are unchanged. Both affected accounts refresh through one
bounded page chain; the existing behavior for overlapping independent
account reads is unchanged.

Existing simulator frame-size and Kotlin/Native cache warnings remain.
No physical device, iOS 15 runtime, or live backend was used. Native review
was disabled by the global setting.
