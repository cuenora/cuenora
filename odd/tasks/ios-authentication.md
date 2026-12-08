# P12.03 — iOS authentication
Extend the existing SwiftUI app; branch `feat/ios-authentication`. Delivery: ask-on-risk, local only; forecast 550–700 authored lines.
Verification: isolated iOS Simulator XCTest, unsigned device build, shared auth regressions, independent security verification.

## Specs

- S1 — **"P12.03: login y registro con sesiones respaldadas por Keychain"**. Native sign-in and registration use the shared HTTP adapter and validation. Registration remains generic, does not create a session, and provides a path back to sign-in.
- S2 — **"sesiones respaldadas por Keychain"**. Reuse the shared auth lifecycle and the existing per-origin Keychain store. Restore and renew rotating pairs; signed-in UI requires successful persistence. Sign-out clears local access first and handles unconfirmed remote revocation without claiming success.
- S3 — **"Pasemos a la siguiente"**. Keep the existing iOS theme/navigation available after authentication. No P12.04 onboarding, financial authority, backend/schema change, remote smoke, or Android UI change.

## Tasks

- T1 | S1–S3 | inline | verified locally | RED on the ungated shell; final simulator 11/11, shared 255/256 by target, unsigned ARM64 build and independent checks passed | Risk: items 2 and 4 (session credentials and operation ordering).

## Log

- L1: Quedó genial. Pasemos a la siguiente **P12.03: login y registro con sesiones respaldadas por Keychain**
- L2: P12.01–P12.02 changes were already present and uncommitted on `main`; preserved them while creating the feature branch. Do not mix or commit that earlier work without explicit separation.
- L3: CodeGraph and read-only exploration confirmed that AuthSession, HttpAuthRepository, ApiClient and the iOS Keychain store already implement the domain and transport. Build a platform composition adapter, not another auth lifecycle.
- L4: Added three public-loopback XCUITest cases. Baseline RED observed for missing registration and sign-in controls before P12.03 production edits.
- L5: Focused UI checks confirmed registration without authentication, invalid login without shell access, login retry, and refresh after relaunch followed by sign-out. The iOS 26.5 SwiftUI new-password hint reproduced one retained character across a 25-character input; secure manual entry passed with the hint removed.
- L6: Full on-device-hosted simulator scheme 11/11; unsigned ARM64 app build passed, with the simulator override absent from the device executable. Shared suites and independent verification follow.
- L7: Shared Android-host 255/255 and iOS-simulator 256/256 passed. Post-contrast-adjustment scheme also passed 11/11; checked the light/dark forms visually and rebuilt ARM64. The parent repeated the artifact/unchanged-session spot check.
- L8: Independent verifier met S1–S3 with no blockers. Runtime checks used only the loopback fixture; negative logout confirmation was checked structurally and by existing shared tests, not in a separate UI test. Local verification complete; no commit to avoid mixing the prior uncommitted foundation.

- L9: Isolated P12.03 above P12.01 and P12.02. Corrected the loopback fixture parsing seam after an initial Swift compile failure. Xcode 27.2 on a fresh iOS 26.5 simulator passed 6 UI and 6 app-hosted Keychain cases. P12.04 and P12.05 are not part of this checkpoint.
