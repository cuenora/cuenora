# Execution plan: iOS savings

- **Status:** Verified locally; not published
- **Date:** 2026-12-09
- **Roadmap task ID:** P12.10
- **Tracking issue / PR:** Not created

## Goal and user-visible outcome

Manage effective-dated savings terms and rates, request a forecast, and explicitly
record actual interest from native iOS. Forecasts never change posted balances.

## Existing state and evidence

The shared savings session implements these use cases for Android, while the
iOS platform has no savings journal, bridge, or native route. See the [work
log](../../../odd/tasks/p12-10-ios-savings.md) and [savings policy](../../product/savings.md).

## Scope and constraints

Reuse the shared session, exact values, authenticated account reads, and original
write recovery. Keep projections separate from recorded money. Actual receipts
may be paid into another owned account. No backend, Android, dependency, delivery,
or live environment changes.

## Steps and acceptance

- [x] Verify device-only, owner/origin-scoped recovery and signed-in retirement.
- [x] Browse recorded savings and their effective-dated terms and rate history.
- [x] Show forecast dates and assumptions without providing a posting shortcut.
- [x] Explicitly review and confirm the actual interest receipt and receiving account.
- [x] Exercise the workflows and original-request retry against local fixtures.

## Verification

| Check | Observed result |
| --- | --- |
| `python3 scripts/check_repository.py`, Xcode project syntax, Git whitespace | Passed. |
| Offline `:shared:testAndroidHostTest :shared:iosSimulatorArm64Test` | 255 Android-host tests and 265 iOS simulator tests passed on the corrected candidate; no failures or skips. |
| Native XCTest with loopback fixtures, iOS 26.5 | Four scoped tests passed: Savings overview, terms/rates, Home forecast, and receipt recovery after relaunch. The receipt test passed again on the final corrected bridge, with unchanged savings balance and byte-identical body and key. |
| Existing native regressions | Three account-browsing and six session Keychain tests passed in the initial scoped run. |
| Independent verification | Found and rechecked the navigation cancellation defect. The gated profile-read regression failed before the fix and passed afterward; this was not a live token-renewal test. |

The initial forecast test reached the correct payout and no-write assertions but
queried an offscreen balance row; it passed after the test scrolled back to the
balance. Nonfatal Kotlin/Native archive and cast warnings remain. No physical
device, minimum-version iOS runtime, hosted API, or full accessibility
certification was exercised.

## Risks, assumptions, and decisions

Risk: items 2 and 4 (owner-bound durable recovery and authenticated lifetime ordering).


## Completion notes

`a6826a8` adds the authenticated bridge and Keychain journal; `0d148e8` adds the
native experience, simulator tests, and selection-order correction. The UI
slice exceeds the advisory size heuristic because its loopback fixtures and
tests exercise the same workflow together. See
[ADR 068](../../architecture/decisions/068-ios-savings-and-recovery.md).
