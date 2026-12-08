# P12.05 — iOS account list and detail
Branch: `feat/ios-account-browsing-delivery`. Delivery: ask-on-risk, local only; forecast 520–720 authored lines.
Verification: disposable iOS simulator/loopback XCTest, pinned shared suites, unsigned ARM64 app, and independent verification.

## Specs

- S1 — **"P12.05, lista y detalle de cuentas"**. Read only the authenticated, verified owner's paginated accounts through the existing shared adapter. Show recorded balances as exact signed decimals, with currency, type, and active/archived status. Native iOS list grouped by currency; no mixed or partial totals.
- S2 — **"lista y detalle de cuentas"**. Open the selected record with native Back, preserving the list state. Details show the current in-memory list record, not another endpoint, activity, an estimate, or a write. Use the low-fidelity Pen frames PDaOP and InPc2 as the layout source: open account rows, stacked name/type/recorded balance, currency groups, and identity before the primary balance. Retain the Cuenora identity and existing native tab bar.
- S3 — **"sigamos con la siguiente"**. Explicit loading, empty, retry and pagination states. No fabricated zero, duplicate rows, stale completion after sign-out, or cancellation of a credential renewal when leaving a tab. First-account creation still works and invalidates a previously empty browse snapshot. Keep Android, backend, edit/archive/movements, hosted testing and publication out of scope.

## Tasks

- T1 | S1–S3 | inline | verified locally | native 17, Android-host 255, shared iOS 260, unsigned ARM64; independent S1–S3 met | Risk: items 2 and 4 (financial read authorization and in-flight results).

## Log

- L1: Pues sigamos con la siguiente **P12.05, lista y detalle de cuentas**
- L2: Preserved uncommitted P12.01–P12.04 state on a new feature branch. Shared reader already verifies email and pins the owner under AuthSession serialization; detail reuses list records.
- L3: 2026-12-07 user direction, verbatim: Recuerda siempre seguir los diseños de baja fidelidad de pen, que en android primero nos alejamos mucho de los diseños de baja fidelidad y hubo que corregirlo todo después
- L4: Read the editable PDaOP and InPc2 frames and checked both published PNG exports. In-scope hierarchy follows both boards; unavailable totals, planning/activity, and additional-account actions are not faked. Existing first-account entry is available in Accounts when setup was deferred.

- L5: Resume and local commit authorization, verbatim: Sigamos con lo que le falta a **P12.05 sigue intacta en el árbol original** y luego creemos el comit de esta
- L6: Resume on 06e5eb8 (P12.04) in the separate delivery worktree. The original workspace remains unchanged.

- L7: Observed RED on the P12.04 application using the three P12.05 account UI tests: the first page, expired-session setup list, and retryable read state were missing. The first-account and authenticated browser changes were then transplanted from the original worktree. The regression test also checks that Home can still resume onboarding and that native Back preserves an appended page without another request.

- L8: GREEN on Xcode 27.2/iOS 26.5: 11 UI and six app-hosted Keychain cases. Offline shared tests passed 255 Android-host and 259 on the pinned simulator, including in-flight invalidation, retired generation, and cursor-loop retry. The first combined verification stopped after shared proof due to a Bash 3.2 empty-array issue in the temporary runner; a corrected native-only run passed both XCTest and the unsigned ARM64 device build, with the simulator auth override absent. Visually compared the successful list/detail XCTest captures against the PDaOP/InPc2 exports.

- L9: Independent verification met S1–S3. Added the denied-append probe as an iOS Kotlin regression: visible rows and the cursor are cleared, and explicit retry starts at page one. The complete pinned iOS suite passed again with 260 tests; no production sources changed after the native suite and independent probes. No physical device or hosted backend was used.
