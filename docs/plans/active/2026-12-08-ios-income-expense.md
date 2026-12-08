# Execution plan: iOS income and expense recording

- **Status:** Verified locally; not published
- **Date:** 2026-12-08
- **Roadmap task ID:** P12.06
- **Tracking issue / PR:** Not created
- **Owner:** Maintainer / local coding agent

## Goal and user-visible outcome

Record dated income or expenses in SwiftUI, optionally against an eligible account, after explicitly reviewing the details.

## Existing state and evidence

Android already uses the shared `RecordingSession` for F02. The iOS host has session-owned onboarding and account readers, but no recording form. See the [F02 flow](../../product/navigation-and-flows.md) and [Pen expense frame UZrhR](../../product/accounts-and-transactions-wireframes.md).

## In scope

Native Home, Transactions, and account detail entry; form and review; explicit retry of unresolved writes.

## Out of scope

History, editing or assigning an existing entry, transfers, backend changes, hosted/device work, and publication.

## Constraints and invariants

Reuse shared exact financial validation and authenticated posting. A missing account is not an error and does not change any balance. Enforce verified email, confirmed profile time zone, currency and ownership eligibility. Keep the original operation and key in a separate owner/origin-bound device-only Keychain record.

## Steps

- [x] Reuse the shared recording session and wire the native form.
- [x] Verify explicit review, optional account, and unresolved-operation recovery.

## Acceptance criteria

- [x] Accountless expense and linked income use the requested business dates and exact amounts.
- [x] No POST is made before confirmation or on cancellation.
- [x] An uncertain write is never silently replayed; explicit retry sends the original body and key.
- [x] Session retirement cannot publish stale results or discard the unresolved record.

## Verification

| Check | Expected | Status |
| --- | --- | --- |
| Isolated iOS XCTest | Native recording and recovery | 19 passed before the final journal and toolbar hardening; both recording UI tests passed again on the final candidate |
| Shared Gradle tests | Validation and authenticated posting regressions covered | 255 Android-host and 261 iOS-simulator tests passed |
| Repository, PBX lint, and whitespace checks | Documentation and project structure valid | Passed |
| Independent verification | Review both specs for ownership, journal lifetime, and exact dated input | Both met; no reproduced blocker |

## Risks, assumptions, and decisions

The simulator emitted a SwiftUI frame-size warning on recording sheet entry; neither UI journey failed. No source was confirmed. A runner launch was rejected as busy; a fresh simulator ran both tests successfully. An iOS 15 toolbar compiler availability warning was removed before the final run. See [ADR-065](../../architecture/decisions/065-ios-income-expense-recording.md).

The exact-record acknowledgement guard was checked structurally and the retry was exercised in the app. A forced two-lifetime stale Keychain acknowledgement, a physical device, the iOS 15 runtime, and a live backend were not tested.

## Completion notes

P12.07 still owns transaction history and filters. No backend route, schema, or Android UI changes were needed.
