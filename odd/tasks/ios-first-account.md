# P12.04 — iOS first-account onboarding
Branch: `feat/ios-first-account`. Delivery: ask-on-risk, local only; forecast 650–950 authored lines.
Verification: disposable iOS simulator/loopback XCTest, shared Android-host and iOS suites, unsigned ARM64 build, and independent verification.

## Specs

- S1 — **"P12.04, alta de la primera cuenta"**. Identify the signed-in owner by the shared profile read. An unverified user can request or confirm verification and recheck status; never infer verification from mail acceptance. Existing owners bypass first-use setup and a failed read is not an empty list.
- S2 — **"alta de la primera cuenta"**. Provide native SwiftUI entry, form and explicit review for normal/savings, SEK/EUR/USD, and optional exact dated opening balance. Suggest the device zone without writing it; separately confirm an IANA zone before an opening date when none is saved. Retain the Cuenora identity already approved for iOS.
- S3 — **"alta de la primera cuenta"**. Use the existing owner-bound/reviewed shared write operation. Save its original command and key in a separate, device-only per-origin/owner Keychain journal before posting. Uncertain writes remain retriable under the same key across process restart; never clear another owner's data or automatically replay a write.
- S4 — **"Pasemos a la siguiente"**. Preserve P12.01–P12.03, including the native tab bar and auth lifecycle. P12.05 account browsing, Android changes, backend changes, hosted smoke and publishing are out of scope.

## Tasks

- T1 | S1–S4 | inline | verified locally | final focused signed opening/recovery, eight UI plus six Keychain, shared 255/256, unsigned ARM64, and independent verification | Risk: items 2 and 4 (financial authority and operation ordering).

## Log

- L1: Pasemos a la siguiente: **P12.04, alta de la primera cuenta**
- L2: Preserved the uncommitted P12.01–P12.03 work on a new feature branch; do not mix it into an onboarding commit without explicit separation.
- L3: Read-only map confirmed shared OnboardingSession, authenticated backend and journal codec are reusable. Native Keychain helper functions can be reused with a separate service, without changing token storage.
- L4: Observed RED for the missing verification gate and first-account entry. The final candidate passed both new public UI journeys (reviewed exact opening with explicit zone and same-key/body recovery after relaunch), the full eight UI cases, and six hosted Keychain cases. A reused simulator had refused application launch before the final two targeted suites ran in a new disposable simulator.
- L5: Shared Android-host 255/255 and isolated iOS-simulator 256/256; unsigned ARM64 app, repository checker and whitespace checks passed. Independent verification pending.
- L6: Compared the form to the signed opening-balance and profile-zone contract. The native keyboard includes a minus key, an unsupported device zone gives no automatic substitute, and the final UI test explicitly confirms Europe/Stockholm and submits `"-12.34"`. The first selection assertion was ambiguous between the form and modal, then passed when scoped to the modal list.
- L7: Independent S1–S4 verification found no blocker; source/order checks and an extracted Swift form/date probe passed. Parent repeated the final ARM64 artifact boundary check. No real device, hosted backend, or external mail was exercised; no commit to avoid mixing earlier iOS changes.

- L8: Resume and local delivery were authorized; subsequent user direction, verbatim: Pero crea commits de todos, desde P12.01
- L9: Stacking requirement, verbatim: En secuencia uno arriba del otro
- L10: Reconstructed the first-account candidate on the three tested prerequisite commits, in order: 9b49dea 4de40ee 40a723d. Removed only the later Accounts browser integration from the isolated copy. The original P12.05 worktree remains untouched.

- L11: The isolated P12.04 candidate passed the complete scheme on a fresh iOS 26.5 simulator (8 UI and 6 app-hosted Keychain cases), including the exact signed opening and the original key/body recovery after relaunch. The unsigned ARM64 build succeeded and did not contain the simulator authentication-port override.
