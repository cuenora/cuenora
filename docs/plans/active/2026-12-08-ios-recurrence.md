# Execution plan: iOS recurrence and due payments

- **Status:** Verified locally; not published
- **Date:** 2026-12-08
- **Roadmap task ID:** P12.09
- **Tracking issue / PR:** Not created

## Goal and user-visible outcome

Manage recurring expense plans and record actual due payments from native iOS.
A planned, overdue, skipped, or postponed payment does not change balances.

## Existing state and evidence

P11.08 delivered the shared recurrence session and API contracts. iOS signed-in
features are retired by the authentication bridge; iOS has no recurrence route.
See the [work log](../../../odd/tasks/p12-09-ios-recurrence.md) and
[recurrence wireframes](../../product/recurrence-savings-insights-wireframes.md).

## Scope and constraints

Reuse the existing API, exact amounts, explicit business dates and rule zones.
Separate plan review from actual posting. Keep any uncertain keyed write in a
device-only journal for explicit original-request retry. No automatic replay.
No backend, Android, savings, reporting, or bank-payment execution changes.

## Steps and acceptance

- [x] Browse planned payments and recurring rules with bounded pages.
- [x] Review and apply rule creation, editing, pause and resume.
- [x] Review actual payment, skip or postpone; only confirmation posts.
- [x] Verify owner retirement, retry behavior and previous signed-in flows.

## Verification

Run the repository validator, shared Gradle Android-host/iOS-simulator tests,
and native Xcode tests on a disposable simulator. A loopback fixture must prove
the native flow without a live backend or real records.

| Check | Observed result |
| --- | --- |
| Repository validator, Xcode project syntax, Git whitespace | Passed. |
| Shared Android host and iOS simulator target, offline | 255 and 264 tests passed on corrected Kotlin sources; 19 recurrence tests per target. |
| Scoped iOS 26.5 scheme before the dismissal correction | 18 passed: six recurrence, two navigation, four recording and six session Keychain tests. |
| Independent verification | Identified two stale-state paths with a common editor-dismissal cause. Native tests reproduced both on the pre-correction candidate. |
| Correction recheck | Both dismissal regressions passed on the corrected candidate. The denial, byte-identical actual-payment retry and pause/resume passed together; the reload regression passed after accounting for a disabled control omitted by SwiftUI accessibility. The independent recheck confirmed the denial and both source fixes; the final local reload probe showed the refresh removed the stale occurrence without another write. |

Two reused simulator launches were denied as busy before any test executed.
Fresh disposable simulators avoided that launch issue. No physical device,
minimum-version iOS runtime, hosted API, or full accessibility certification
is claimed. Native RDD was globally off and left unchanged.

Risk: item 2 (owner-bound durable recovery) and item 4 (retirement and
asynchronous acknowledgement ordering).

## Completion notes

Implementation, tests, and usage/architecture docs are in `952911b`. This
unit exceeds the review-size heuristic because the native views, authenticated
bridge, durable recovery, and loopback tests verify the same workflow together.
There were no backend, Android app, dependency, or API contract changes.
