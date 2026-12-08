# Execution plan: iOS transaction history and filters

- **Status:** Verified locally; not published
- **Date:** 2026-12-08
- **Roadmap task ID:** P12.07
- **Tracking issue / PR:** Not created

## Goal and user-visible outcome

Browse and narrow recorded operations in the native Transactions destination.

## Existing state and scope

P12.06 provided recording without history. This slice reuses the [recorded-history endpoint](../../product/transaction-listing.md)
and shared authenticated reader. Follow [Pen EBFeU and XtxVR](../../product/accounts-and-transactions-wireframes.md)
with native navigation and filter controls. Editing, voiding, planned payments,
transfer creation, and API or Android UI changes are out of scope.

## Constraints and acceptance

- [x] Keep server order and cursor semantics; preserve exact amounts and show
  both sides of a transfer in one row. Distinguish accountless and voided records.
- [x] Apply, cancel and clear complete filter drafts. Filter changes restart
  at page one; failures are not empty results.
- [x] Refresh after recording and discard all results when their signed-in
  lifetime ends; an obsolete response cannot replace newer data.

## Verification

| Check | Observed result |
| --- | --- |
| Focused loopback iOS journey | RED on the baseline: recorded row missing. GREEN on iOS 26.5: exact dual amounts, pagination, draft cancel/apply and unassigned filter reset. |
| Full disposable simulator scheme | 20 passed, none failed or skipped; the initial harness launch failed before tests because Java was not exported in the Xcode shell. The corrected run passed. |
| Shared Gradle suites | 264 iOS-simulator and 255 Android-host tests passed, including replaced and retired reads. |
| Independent verification | S1 and S2 met; no blocker in the staged source tree. |
| Repository, PBX structure, whitespace | Passed. |

Two recording tests emitted a SwiftUI frame-size warning without a failure.
The compiler also reported non-fatal Kotlin/Native cache warnings. No physical
device, iOS 15 runtime, or live backend was used. The screenshots use synthetic
loopback records and show both history and the filter sheet.

See [ADR 066](../../architecture/decisions/066-ios-transaction-history.md) for lifetime and filter state ownership.
