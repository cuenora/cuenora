# Execution plan: iOS account list and detail

- **Status:** Completed locally; not published
- **Date:** 2026-12-07
- **Roadmap task ID(s):** P12.05
- **Tracking issue / PR:** Not created
- **Owner:** Maintainer / local coding agent

## Goal and user-visible outcome

Browse accounts and their exact recorded balances in SwiftUI. Inspect a
selected account and return to the same list with native navigation.

## Existing state and evidence

Before P12.05, Accounts was an iOS placeholder. This slice reuses the shared
authenticated reader for owner-verified list pages. The [listing contract](../../product/account-listing.md)
has no dedicated detail endpoint. Existing references are the
[Accounts and detail wireframes](../../product/accounts-and-transactions-wireframes.md)
and [P11.04 implementation record](../completed/2026-11-08-android-account-browsing.md).

## In scope

Read-only paginated accounts, exact signed balances, per-currency sections,
metadata detail, and explicit loading/empty/failure/recovery states.

## Out of scope

Additional account creation, rename/archive, transactions, totals, backend
changes, live/hosted operations, and publication.

## Constraints and invariants

No binary floating-point money, invented owner, persisted financial
presentation, or account rows retained across sign-out. Tab/view lifetimes
must not own cancellable credential renewal. Reject cursor loops and retries
that mix generations.

## Steps and acceptance criteria

See the [canonical task log](../../../odd/tasks/ios-account-browsing.md).

## Verification

| Check | Expected | Status |
| --- | --- | --- |
| Native loopback simulator tests | Pagination, detail/Back, recovery, authorization, regressions pass | Passed: 11 UI and six app-hosted Keychain cases |
| Shared Android-host and iOS tests | No regression | Passed: 255 Android-host and 260 pinned iOS-simulator tests |
| Unsigned ARM64 build and repository checks | Pass | Passed; simulator test override absent from the device binary |
| Independent verification | No candidate-caused blocker | Passed: S1–S3 |

## Verification notes

Observed RED on the P12.04 application using the three new account UI cases,
then GREEN on the integrated SwiftUI browser. Native Back retains a loaded
second page without a new account request. First-account setup remains
reachable from Home and from the verified empty Accounts screen; acknowledging
creation invalidates the previously empty list. The captured iOS list and
detail were checked against the in-scope PDaOP/InPc2 Pen hierarchy with
native navigation controls. Tests used local fixtures and disposable simulators,
not a hosted backend or a physical iPhone.

The independent denied-page probe was added to the shared iOS test suite.
A denied append clears visible rows and the cursor; retry starts at page one.
