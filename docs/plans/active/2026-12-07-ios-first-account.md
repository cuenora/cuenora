# Execution plan: iOS first account

- **Status:** Completed locally; not published
- **Date:** 2026-12-07
- **Roadmap task ID(s):** P12.04
- **Tracking issue / PR:** Not created
- **Owner:** Maintainer / local coding agent

## Goal and user-visible outcome

Activate first-account setup in SwiftUI without duplicating Android layout or
shared financial rules. Existing owners go straight to the native tab bar.

## Existing state and evidence

The authenticated iOS shell exists. P11.03 supplies the shared profile,
verification, zone and account-creation adapters and coordinator. See
[ADR-058](../../architecture/decisions/058-first-account-onboarding.md).

## In scope

Native email verification, explicit profile zone when needed, reviewed account
creation, and safe recovery of the original request in the same owner/namespace.

## Out of scope

Account browsing, transaction entry, app links, password recovery, hosted
operations, backend changes, and publication.

## Constraints and invariants

No binary floating-point money, invented owner, automatic uncertain retry,
shared credential disclosure, or bypass of the server gates.

## Steps and acceptance criteria

See the [canonical task log](../../../odd/tasks/ios-first-account.md).

## Verification

| Check | Expected | Status |
| --- | --- | --- |
| Native tests using a disposable simulator and local fixture | Reviewed account creation and navigation regressions pass | Passed: 8 UI and 6 app-hosted Keychain |
| Shared Android-host and simulator tests | No regression | Passed: 255 Android-host, 256 iOS |
| Unsigned ARM64 build and repository checks | Pass | Passed |
| Independent verification | No candidate-caused blocker | Passed: owner/origin and write-order probes, signed decimal and zoned-date probes, ARM64 artifact boundary |


## Verification notes

The original focused tests failed before onboarding was connected. Both passed
after implementation, including the same-key/body retry after relaunch. The
first combined regression run could not launch the app in the reused
simulator. Separate UI and Keychain runs in a fresh disposable simulator
passed; the shared native runner was pinned to that simulator by device ID.
No hosted API, actual mailbox, or physical iPhone was involved.


The final scoped UI check selected and explicitly confirmed Europe/Stockholm,
reviewed a negative opening balance, then sent the exact signed decimal string.
The recovery test also passed after the final production adjustment, with the
original key and body preserved. Finance screens beyond first-account setup
remain pending.
