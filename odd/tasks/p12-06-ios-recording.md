# P12.06 — iOS income and expense recording
Branch: `feat/ios-income-expense`; delivery: `ask-on-risk`; forecast: ~700 authored lines; implementation is one end-to-end behavior, not separate technical-layer commits.
Verification: shared Gradle tests, isolated Xcode XCTest, repository checks.

## Specs

- S1 — **P12.06 Implement dated income/expense forms with optional account.** Apply existing F02 acceptance, using Pen UZrhR as the native form reference: Home/Transactions/account context, exact amounts, profile business date, optional category and account, and explicit review.
- S2 — Existing F02 financial safeguards apply: verify ownership, email, and zone; accountless entries change no balances; ordinary income cannot target savings. Unknown outcomes retry the immutable original using a device-only owner/origin journal, never automatically.

## Tasks

- [x] T1 S1–S2 — Inline, one integrated native recording behavior. Risk: item 2 (authenticated and secure journal boundary), item 4 (session retirement and asynchronous retries). Commit: `feat(ios): record dated income and expenses` (the change introducing this logbook).

## Log

- L1: Comencemos con la siguiente tarea **P12.06 Implement dated income/expense forms with optional account.**
- Existing shared RecordingSession and backend already implement review, posting and idempotent retry; use the existing iOS onboarding storage pattern with a separate transaction namespace. Keep P12.07, transfers, backend/schema, and publication out of scope.
- RED: both new native recording journeys failed on the baseline at the missing entry point. GREEN: both passed with the recording flow wired, including original body/key on relaunch.
- RED: invalidating the browser only fetched page one, losing the linked account on page two. GREEN: it reloads enough previously visited pages to recover the linked account without reusing stale credentials or data.
- Final shared check: 255 Android-host and 261 iOS-simulator tests passed. Repository validation and staged whitespace checks passed. The full native run had 19 passes before the final journal and toolbar hardening.
- Bound the Keychain acknowledgement to the exact observed command/key in the same serialized storage operation as deletion. Kept the service separate from account onboarding and did not add support for transfers.
- Final recording UI tests 2/2 on a fresh iOS 26.5 simulator. The first launch was denied as busy; the already built candidate ran successfully on a fresh simulator. An iOS 15 Optional ToolbarContent compiler warning was resolved by making the toolbar item unconditional and guarding its inner view instead.
- Independent verification found no reproduced blocker for S1 or S2. SwiftUI emitted a frame-size warning on presenting the sheet; its source is unconfirmed and both journeys passed. Direct forced cross-lifetime Keychain scheduling was not tested.
