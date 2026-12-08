# P12.07 — iOS transaction history
Branch: `feat/ios-transaction-history`; delivery: `ask-on-risk`; forecast: ~750 authored lines in one user-visible slice; final diff exceeds the forecast to keep native controls, lifetime tests, and documentation with the behavior.
Verification: isolated iOS XCTest and shared iOS/Android-host tests.

## Specs

- S1 — “P12.07 Implement transactions list and filters.” Show recorded operations in native Transactions, ordered by server business date, with exact currencies, one row per transfer, explicit paging and recovery, and preserved recording entry points.
- S2 — “P12.07 Implement transactions list and filters.” Follow Pen EBFeU/XtxVR using existing server filters for dates, currency, account including unassigned, type, and category. Draft edits do not affect the list until applied; cancel preserves and reset clears the restrictions. Distinguish no records, no matches, and failures.

## Tasks

- [x] T1 S1–S2 — inline; verified; work-unit commit is the commit introducing this checked entry. Risk: item 2 (signed-in history retirement); Risk: item 4 (obsolete read completion).

## Log

- L1: Comencemos con la tarea **P12.07 Implement transactions list and filters.** del [plan maestro](docs/plans/master-plan.md)
- L2: Android has the behavior reference. The current backend and KMP query already support all six Pen controls. No API, schema, Android UI, editing or transfer-form changes.
- L3: Native focused RED failed at the missing recorded transfer on the baseline. The first implementation run exposed Kotlin/Native renaming `description` when exporting to Swift; a distinct bridge property fixed the row, and focused XCTest passed on iOS 26.5. Full verification and independent checks follow. RDD is globally off; no review lifecycle started.
- L4: Shared 264 iOS + 255 Android-host and full native 20/20 passed with no skips. The first full Xcode launch found no Java because its shell lacked the export; the corrected run passed. Independent verifier checked staged tree `4f7c5700` against `2007880`: S1 and S2 met. No backend or Android UI changes; no publication.
