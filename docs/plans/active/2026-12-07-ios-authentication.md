# Execution plan: iOS authentication

- **Status:** Completed locally; not published
- **Date:** 2026-12-07
- **Roadmap task ID(s):** P12.03
- **Tracking issue / PR:** Not created
- **Owner:** Maintainer / local coding agent

## Goal and user-visible outcome

Sign in or request registration in SwiftUI. Reopen an existing secure session
when possible and sign out explicitly. The existing navigation remains a
placeholder, not a financial client.

## Existing state and evidence

The iOS shell and Keychain implementation exist. The shared repository and
serialized session coordinator already implement validation, rotation and
logout. See [the auth lifecycle decision](../../architecture/decisions/057-native-authentication-lifecycle.md).

## In scope

- Native forms and session gate around the existing shell.
- One shared coordinator backed by the existing per-origin Keychain store.
- Isolated simulator tests for forms, restoration, and sign-out.

## Out of scope

First-account onboarding, financial requests, email verification or recovery
screens, production backend testing, and deployment.

## Constraints and invariants

No credential logging or insecure storage. Registration is generic and never
signs the user in. Local sign-out must not wait for remote confirmation to
hide private content. Reuse shared session ordering and failure semantics.

## Steps and acceptance criteria

See the [canonical task log](../../../odd/tasks/ios-authentication.md).

## Verification

| Check | Expected | Status |
| --- | --- | --- |
| SwiftUI tests on a disposable iOS 26.5 simulator | Auth journeys and navigation pass | Passed: 5 UI tests |
| Keychain host tests and shared suites | No regression | Passed: 6 Keychain, 255 Android-host, 256 iOS-simulator |
| Unsigned ARM64 build and repository checks | Pass | Passed; the simulator endpoint flag is absent from the device executable |
| Independent security check | No candidate-caused blocker | Passed: source-order probes, unchanged shared storage/lifecycle, and device artifact boundary |


## Completion notes

The original navigation regressions still pass after sign-in. Registration input
works through the secure native field without the new-password hint that dropped
typed characters on the verified iOS 26.5 runtime. The app retained native
sign-in AutoFill semantics. Native UI and Keychain tests ran against a disposable
simulator. Network failure handling outside the covered UI journeys relies on
the existing shared evidence and source-order checks.

No physical iPhone, minimum-OS runtime, hosted API, actual email delivery,
release signing, or financial flow was exercised. This execution record covers local verification only.
