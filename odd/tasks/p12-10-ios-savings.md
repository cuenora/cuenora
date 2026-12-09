# P12.10 — iOS savings
Branch: `feat/ios-savings`; delivery: `ask-on-risk`; forecast: ~1,000 authored lines.
Runners: offline shared Gradle Android-host/iOS simulator targets and native XCTest on an isolated simulator.

## Specs

- S1 — “Implement savings terms, forecasts, and posted interest receipts.” Implement the existing product policy for effective-dated terms and independently versioned nominal rates in native iOS.
- S2 — “forecasts”: show the server estimate separately from the posted balance, using explicit dates and showing its assumptions. An estimate never posts interest.
- S3 — “posted interest receipts”: review the actual amount, date and receiving account before posting; retry unconfirmed writes only with the original command and key. Refresh posted data after confirmed receipt.
- S4 — Phase 12 exit: “Equivalent core use cases with genuinely native iOS UX.” Provide a savings overview and detail using the existing product wireframes as hierarchy guidance. No new backend, accounting policy, dependencies, or remote operations.

## Tasks

- [x] T1 — S1–S3: owner-scoped Keychain journal and iOS savings bridge; inline (single prerequisite), `a6826a8`; shared, native recovery, and independent verification passed. Risk: items 2/4.
- [x] T2 — S1–S4: native routes, forms, estimates, receipt and simulator proof; inline (depends on T1); `0d148e8`; native and targeted recheck passed. Risk: item 4 (native signed-in state and recovery ordering).

## Log

- L1 (2026-12-09): Comencemos con la tarea **P12.10 Implement savings terms, forecasts, and posted interest receipts.** del [Master Plan](docs/plans/master-plan.md)
- L2: Baseline `63306a4`. Existing shared savings use case already owns validation, history, forecast and transaction posting. iOS lacks a savings journal and route. RDD globally disabled, unchanged.
- L3: Baseline native access test failed as expected: `Missing Savings overview`. After implementation it passed, along with three existing Accounts and six session Keychain tests.
- L4: The shared iOS compile and both offline suites passed: 255 Android-host and 264 iOS simulator tests, including 13 savings tests on each target.
- L5: Scoped XCTest rerun passed the overview, reviewed terms/rates, Home forecast, and original receipt recovery. Earlier forecast check reached the correct payout and read-only assertions but attempted to query the posted-balance row while it was offscreen; the harness now scrolls back before asserting it.
- L6: Independent verification found that navigating during an authenticated savings read could cancel inline token rotation. The new iOS bridge probe failed on premature cancellation, then passed after selections were coalesced without cancelling the active read or write. The verifier rechecked the same blocker and found it resolved.
- L7: Final shared runs passed 255 Android-host and 265 iOS simulator tests. Final corrected bridge re-passed the native receipt recovery; repository validation, Xcode project syntax and Git whitespace checks passed. Marked only P12.10 complete, local branch only.
