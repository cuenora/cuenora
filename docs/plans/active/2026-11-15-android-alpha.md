# Execution plan: Android alpha actions and design fidelity

- **Status:** Scoped fidelity work through #174 merged; remaining Pen fidelity and physical feedback are open
- **Date:** 2026-11-15
- **Roadmap task ID(s):** P11.04, P11.05, P11.06, P11.07, P11.08 and P11.10 follow-up gaps; no phase completion claim
- **Tracking issue / PR:** [#147–#160](https://github.com/cuenora/cuenora/pull/147) merged on 2026-11-15; maintainer approved publication without an issue and the 490-line controls exception
- **Owner:** Maintainer / local coding agent

## Goal and user-visible outcome

Expose safe transaction voiding and zero-balance account archiving, and align the
Android financial experience with the existing editable Pen references. Let the
maintainer inspect incremental APK updates on the connected physical Android.

## Merge reconciliation — 2026-11-15

GitHub readback confirms every PR in the [#147](https://github.com/cuenora/cuenora/pull/147)
through [#160](https://github.com/cuenora/cuenora/pull/160) chain is merged.
Local `main` matches the fetched `origin/main` at `cfa6815`. Earlier sections and
log entries describing local-only work or blocked publication are historical;
this reconciliation supersedes their delivery status, not their test evidence.

The merge does not close full S3 Pen fidelity or physical keyboard/layout
feedback, nor does it imply a new full-suite run. Keep this plan active.
No implementation, device actions or tests were performed for this documentation update.

## Initial state and evidence

Android currently reads transaction rows and account details without their
existing server mutation actions. The API already supports keyed transaction
voiding and account archive/reactivation. See [transaction corrections](../../product/transaction-corrections.md)
and [account management](../../product/account-management.md).

## In scope

The canonical specification, task routes, delivery boundaries and current proof
are maintained in [the feature logbook](../../../odd/tasks/android-alpha.md).
It contains S1–S17 and T1–T14. Keep this execution entry as a locator, not a second
competing task list.

## Out of scope

Backend ledger/schema changes, destructive deletion, automatic financial actions
on the maintainer's device, real credentials in tests, new releases and iOS.

## Constraints and invariants

Preserve history, exact money, authenticated ownership and immutable retry keys.
No plaintext retry journals, automatic uncertain-operation replacement, device
uninstall, data clearing, or weakened screenshot/security controls. Use isolated
emulators for automated tests. Native review remains globally disabled.

## Steps

Follow T1–T14 in the canonical logbook; update its proof after each observed result.

## Acceptance criteria

S1–S17 in the canonical logbook define the requested outcomes. Physical feedback
is separate from synthetic emulator proof; neither substitutes for the other.

## Verification

| Command or scenario | Expected result | Observed result | Status |
| --- | --- | --- | --- |
| Shared Android-host mutation tests | Safe authenticated actions and retry behavior | 243 passed, zero failures/errors/skips | Passed |
| Isolated Android instrumentation | Existing journeys plus action/UI regressions | Initial app122/125 plus corrected archive4/4; shared native9/9; no full125 rerun | Passed (bounded) |
| APK build and Android lint | Installable checked development build | APKs built; lint XML0 issues | Passed |
| Repository checks | Documentation and policy consistency | Validation and whitespace checks passed | Passed |
| Targeted physical APK installation | Authorized profile, no uninstall/clear/signing workaround | User0 initially absent; verified APK installed successfully and package presence confirmed | Passed (installation only) |

## Risks, assumptions, and decisions

Feature-branch chain keeps main untouched until integrated validation. Exact Pen
screen hierarchy is the reference; justify native deviations in the logbook.
Account removal means policy-compliant archival, not deletion of ledger history.

## Completion notes

The verified initial preview is preserved in six local child branches above the
tracker, ending at `194aab7`; nothing is published. The verified APK is now
installed in the explicitly authorized personal profile on the Samsung. Corrected archive
assertions pass4/4 and secure-store native tests pass9/9. Home's synthetic capture
shows no clipping, but it is not full app-chrome or full Pen-fidelity proof.

The initial unscoped package lookup was denied access to secondary user150.
After explicit maintainer authorization, user0 lookup found no installed package;
the verified APK was installed there and its presence confirmed. No app launch,
credentials or financial operations were performed. See L15–L19 in the logbook.

## Follow-up UX and device incident

S5–S8 add drawer-free settings/logout, locale/profile-zone snapshot formatting and
prefilled explicit recurring-payment review. Native136 yielded135 passes and one
field/Back test failure reproduced on the baseline. All11 new cases pass. After
the observable-locale correction, focused timestamp/planning8/8 and lint0 pass.
Source slices52b30e9/6282f40/c810f25 are local; nothing is published.

The next physical update did not reach installation: the same Samsung's personal
profile no longer lists Cuenora, although prior installation/presence was confirmed.
Cause and local data integrity are unknown. Emulator-only result names do not prove
Gradle discovery/cleanup stayed isolated, and retained logs lack complete tracing.
No direct uninstall/clear command was found; no cause is asserted. All device
mutations are stopped while asking about any manual installation/profile changes.
See L26–L30 for exact scope, proof limitations and retained evidence.

### Resolved installation incident and current follow-up

The maintainer confirmed manual uninstallation after backend sign-in failed.
Operator-only diagnostics identified stale exact proxy trust; a later anonymous
malformed-login check returned the expected400 instead of503. The verified APK
was reinstalled and launched in explicitly authorized Samsung user0, and the
maintainer confirmed sign-in works. The preceding incident section is historical,
not an active installation blocker.

S9–S12 now cover Pen's plus-before-settings action order, timestamp without a
visible zone suffix, reduced redundant prose, semantic keyboards, calendar date
selection and exact comma/dot decimal normalization at the Android input boundary.
Existing financial validation, business-date policy and explicit submission remain
unchanged. T8/T9 scoped checks passed; see the final verification record below. No automated
tests may run on the physical phone or use Gradle connected-device discovery
while it is attached.

## Native inputs and latest physical preview

S9–S12 are integrated through merged PRs #147–#160, originating in slices `ef6213b`, `edc83a2`, and `a7582f9`.
The reusable-control slice is490 authored lines; code and its native/security
regressions were kept together rather than minified or split by file type. The
maintainer approved the size exception and publication without an issue;
[PR #157](https://github.com/cuenora/cuenora/pull/157) was merged with `size:exception`.

- Shared Android-host:243 passed; shared/backend280 source files unchanged.
- Native affected paths:29/29 passed; final test-only LocalActivity correction
  retained production bytes and privacy1/1 passed. Final lint XML:0 issues.
- Historical full146 was124 passed/22 date failures before correction. It was
  **not rerun**; targeted checks cover all22 original failures plus7 native
  regressions. This is bounded proof, not a full-suite PASS claim.
- Normal-signing APK built with unchanged certificate and196 source hashes
  matching the independent snapshot. Samsung user0 install-r and launch succeeded.

IME-driven viewport movement was reproduced in synthetic tests; general date
setup now uses the public calendar action, while an independent real-body-touch
case explicitly waits for a visible IME/stable viewport. No keyboard hiding or
arbitrary sleeps hide the condition. Native dialog callbacks use current form
handlers, and both windows explicitly inherit the parent secure policy before
showing. No backend/domain/dependency change was required.

Physical keyboard/layout feedback and full S3 Pen fidelity remain pending.
No phone tests, private screenshots, credential entry or financial submission
were performed.

## Home-only aesthetic follow-up — 2026-11-16

The maintainer confirms functionality works and requests one screen at a time, starting Home. Low-fidelity Pen screens exclusively define structure; the design system defines typography/colors. The three high-fidelity examples are not structural references. See S13/T10/L47–L48 in the canonical logbook. No functional, backend or shared-chrome changes are in scope. Physical acceptance of the animated startup is recorded separately in its completed plan.

Home follow-up checks: app/test APK assembly passed, but isolated ADB transport disappeared before installation, so no native test or visual proof was produced. Production Home remains unchanged. The new synthetic regression tests are preserved; no repeated emulator recovery or phone operation is authorized by this status. See L49–L50 for evidence and the pending decision.

The maintainer updated Android Studio/SDK and opened emulator-5554. Explicit virtual-device checks and both APK installs succeeded; the two new tests then produced expected baseline RED. The parent implemented Home-private composition only; GREEN and full-suite results are pending. The earlier unavailable-runtime note is historical, not a new request for permission.

Home composition verification: expected baseline RED2/2, final focused11/11, build/test APKs and lint0 passed. Full candidate155had7native calendar failures; exact baseline153reproduced the same7failures. No failures were suppressed or repaired outside scope, and no second candidate full-suite run is claimed. Synthetic390x844light and320x844dark/large-text captures were inspected. The open balance row, planning card/shortfall cue, compact no-pending rows and upcoming region now use the low-fidelity hierarchy with existing theme tokens. Existing recurrence routing remains; individual occurrence rows, a dedicated Savings destination shortcut and redundant recording shortcuts were not invented by adding new flows to this aesthetic-only unit. Full S3 and maintainer acceptance remain open.

## Home physical update — 2026-11-16

The maintainer authorized installation on the Samsung and conditional removal only for a signing conflict. Normal-signing build passed; explicit personal-user0 update returned Success without uninstalling or clearing data, and package presence was confirmed. The normal debug signer is unchanged. No app launch, sign-in, financial action or phone test was performed. See L58–L59 for artifact/proof details. Maintainer visual acceptance and full S3 remain open.

## Accounts overview aesthetic iteration — 2026-11-16

The maintainer accepted the Home iteration and authorized Accounts overview next. Use low-fidelity PDaOP for structure and existing design-system styling. Only the list/private row presentation is in scope; preserve account detail, creation, archived visibility, exact/partial totals, pagination and existing callbacks. No new data or financial flows. See S14/T11/L60–L61 in the canonical logbook. Full S3 remains open.

Accounts baseline APKs compiled, but the explicit emulator update was refused for a signing mismatch before instrumentation. Production Accounts is unchanged; no RED/GREEN claim. New synthetic tests and external snapshot are preserved. Removing emulator app/test packages requires explicit consent; no phone operation or emulator uninstall was performed.

The maintainer explicitly authorized removing both Cuenora app/test packages only on emulator-5554. Parent confirmed the virtual target and both uninstalls returned Success; Samsung was untouched. Resume baseline tests with the stable normal debug signer. This supersedes the earlier consent blocker, not its evidence.

Accounts overview proof: expected RED2/2; app/test builds and lint0 passed. Initial focused18had17passes and one duplicate-balance selector failure; the row-scoped exact-balance assertion then passed its single-method recheck. Full157had149passes/8failures:7previously reproduced baseline DatePicker failures and that corrected assertion; no full-suite rerun is claimed. Parent verified source-byte agreement, unchanged selected-account detail branch and3synthetic light/dark/large-text previews. The list now uses open rows/dividers/chevrons, per-currency totals, existing exact amount formatting and design-system fonts/colors. Native add/archive/refresh controls and pagination are preserved. No new pending-data read or Savings flow was introduced. Samsung was not updated during this iteration. Maintainer Accounts visual acceptance and full S3 remain open.

## Accounts physical update — 2026-11-16

The maintainer requested Samsung update with reinstall fallback if necessary. Normal-signing build passed6s, signature verified, and the explicit personal-user0 update returned Success; post-install package presence was confirmed. No uninstall/data clear was needed, and no app launch, login, financial operation or phone test was performed. The prior “Samsung not updated” note is historical. Source hashes still match verified Accounts code. See L70–L71 for artifact/proof details; maintainer Accounts visual acceptance remains open.

## Account-detail aesthetic iteration — 2026-11-16

The maintainer responded positively after the Accounts update and authorized account detail next. Low-fidelity InPc2 defines structure; existing design-system styling and functional behavior remain authoritative. Scope is detail-only name/balance/information/actions. Do not add missing illustrative history/planning data or new recording flows. Preserve list, creation, existing callbacks and archive/reactivate safety. See S15/T12/L72–L73 in the canonical logbook.

Account-detail iteration is partial: its two new fidelity tests pass, but the bounded compatibility recheck still has one legacy type-label assertion mismatch in AccountsLowFidelityTest. The full native suite was not run; lint predates the last metadata adjustment. Parent compile/list-byte-preservation checks passed. No installation/publication/completion claim. A further presentation-only test correction in that specific file requires maintainer approval; see L74–L75.

The maintainer approved the specific presentation-assertion correction in AccountsLowFidelityTest.kt and pending verification. Preserve data/callback coverage and production bytes; no additional functionality or automatic new-finding correction. This supersedes the earlier decision blocker, not its test evidence.

Authorized account-detail final proof: original-blocker4/4, app/test builds and final lint0 passed. First full159had152passes and exactly7previously reproduced baseline DatePicker failures; no new failure or suppressed case. Parent build/source-byte/list-preservation checks passed. This supersedes earlier partial compatibility notes, not their history. Detail now emphasizes the account name and open balance before existing actions, with compact metadata; no new history/planning/financial flow. Samsung has not been updated for this detail iteration; maintainer visual acceptance/full S3 remain open.

## Account-detail physical update — 2026-11-16

The maintainer explicitly requested Samsung update. Normal-signing build passed4s, signature verified, and the personal-user0 update returned Success with package presence confirmed. No uninstall/data clear, app launch, sign-in, financial action or phone test. The verified four source/test hashes are unchanged. This supersedes the earlier no-Samsung-update status for this iteration. See L81–L82; maintainer detail visual acceptance/fullS3 remain open.

The maintainer reported the detail Back control differs from low-fidelity Pen. Parent verified jiJIC has a leading arrow-left plus Accounts, while the delivered control has only Back to accounts text. T13/S16 correct that specific discrepancy and preserve native accessibility/Back behavior; no new functional scope.

Back control now follows jiJIC: leading arrow and Accounts label,20dp icon/8dp gap, native48dp minimum after focus-ring padding. Baseline RED observed; final Back geometry/callback/no-reload recheck1/1 and build/lint0 passed. Initial full160had7known DatePicker failures and the minimum-target assertion subsequently corrected/rechecked; no full rerun claim. Parent inspected final synthetic Back PNG and verified all other detail/list content unchanged. Samsung update/maintainer acceptance remain pending for this correction.

Corrected Back preview was updated on Samsung after explicit maintainer approval. Normal build4s/signature verification passed; personal-user0 update returned Success and package presence was confirmed, without uninstall or clearing data. Source/test hashes remain verified. No phone launch/login/financial operation/test; visual acceptance remains pending. See L89–L90 for artifact proof.

### Account-form fidelity (T14)

Low-fidelity `a6mwI` now guides the creation form: Accounts Back row, Add account
heading, stacked type/currency selectors, optional opening fields and existing
review/cancel flow. Native theme and first-account compatibility are retained.

Final account-form/onboarding/additional tests passed 10/10; shared host tests
passed 243/243. Final APK builds and lint passed (zero lint issues), as did
independent compatibility verification and parent build/source readback.
The initial full candidate run had 8 failures in 162 tests. Seven DatePicker
failures reproduce on the exact baseline; one manual-date failure did not
reproduce in the independent baseline full run or final candidate focused run.
The later authorized investigation passed the exact manual-date test both isolated
and in a full 162-test run (155 passed, the same seven baseline calendar failures).
Its original one-off cause remains unknown; no date fix or globally green suite
is claimed. The Samsung update succeeded and the maintainer accepted the form.
Current-session gh publication is authorized without linked issues; merge is not.
See T14/L93–L101 for proof, acceptance and delivery boundaries.

### Published fidelity chain

[Draft tracker #163](https://github.com/cuenora/cuenora/pull/163) targets `main`.
Review children in order: [Home #164](https://github.com/cuenora/cuenora/pull/164),
[Accounts #165](https://github.com/cuenora/cuenora/pull/165),
[detail/Back #166](https://github.com/cuenora/cuenora/pull/166), then
[creation form #167](https://github.com/cuenora/cuenora/pull/167). Each child
targets its immediate predecessor; all review slices are below 400 changed lines.
The maintainer approved publication without linked issues. No merge or aggregate
tracker size exception is authorized; reassess before eventual integration.

### Transactions overview fidelity — 2026-11-16

The maintainer authorized Transactions next after accepting the account form.
The scoped P11.06/S3 follow-up uses low-fidelity `EBFeU`: leading Record activity,
full-width outlined Filters, visible applied scope, localized business-date headings,
description-first open rows, exact signed income/expense amounts and dividers.
Transfers remain one event with both actual amounts. Existing account/category
labels, void/recovery controls, refresh, pagination and filter behavior are retained.
No currency/type filters, detail navigation or recurrence shortcut were invented;
those require capabilities absent from the current screen contract.

The new structural test failed on the unchanged overview before implementation.
Four focused presentation/compatibility tests passed after the change. Initial
focused24 had22passes, one corrected divider-tag assertion and the existing native
calendar failure. Full native165 had158passes and the seven documented calendar
failures; no globally green suite or calendar repair is claimed. The full run
predates a test-only Surface wrapper correction for accurate dark screenshots;
final focused proof and visual readback cover that wrapper separately.
APK/test APK builds and lint passed with zero issues; shared Android-host tests
were Gradle-up-to-date with243passing results. Repository validation passed.
Dates use API24-compatible formatting anchored to UTC, without changing business
dates or relying on the device zone. No dependency or financial-policy change.
Native assessment: medium/under_budget, review_due=false; no review started.
Risk: none — overview-private presentation only; shared browser, filter controls,
void host, helpers used by other screens and backend contracts remain unchanged.
Local branch `feat/android-transactions-low-fidelity`; no commit, publication,
Samsung installation, maintainer visual acceptance or full S3 closure is claimed.


### Expense-form fidelity — 2026-11-18

The maintainer accepted the next scoped P11.05/S3 iteration: align Record expense
with low-fidelity `UZrhR`, retaining the existing theme and financial behavior.
The expense-only layout has a Transactions Back row, Record expense heading,
stacked amount/currency/business date/description/category/account fields,
account-effect notice, Review expense and outlined Cancel. Existing record-type
switching remains available; no assign-later or new financial capability is implied.
Income/transfer forms, shared validation, review/save, retry keys and discard/busy
semantics are preserved. No device-zone date conversion or automatic posting.

Observed structural RED: the original form lacks the Record expense heading.
Final four focused emulator tests pass: field order/explicit accountless save,
selectors/discard, dark narrow large-text reachability/type switching, and
account/currency/category validation with exact saved values. The initial focused
run had one test-only popup selector mismatch, corrected before the four-test pass.
Synthetic light/dark/large-text captures were inspected. App/test APK builds pass;
lint reports zero issues. Shared Android-host tests are Gradle-up-to-date with 243
prior passing results. Repository and whitespace checks pass. Independent source
verification passed 16 bounded checks; parent confirmed unchanged transfer helpers.
Full native 169 had 161 passes and 8 failures: the seven documented DatePicker
failures plus `ComponentsTest.backClosesSettingsAndDestinationPickerBeforeNavigation`
with a window-focus exception. That additional failure also occurred in an initial
isolated candidate rerun, but did not reproduce on pristine HEAD `21562a5` or the
final candidate compatibility run (5/5, including all four expense tests). Its
root cause remains unclassified; do not label it pre-existing or claim a green
full suite. The full run predates the final expense-private selector shape/label
and accessibility-description alignment; final build, lint and focused 5 cover
those exact bytes. Independent targeted source recheck found no blocker.
Native risk assessment was high with explicit item 3 escalation. The maintainer
selected Skip this time. Its exact provider-issued decline invocation returned
`rdd_disabled` / `not_started`: global review mode was already OFF by then. No
review transaction or receipt was created; mode was not changed or re-enabled. The workspace candidate also includes the preceding
uncommitted Transactions fidelity changes; none were overwritten.

Risk: item 3 — the expense presentation branch lives in the shared recording shell;
income/transfer and lifecycle compatibility require explicit verification.
No commit, publication or physical visual acceptance claimed.

The maintainer explicitly requested the Samsung update on 2026-11-18. Normal
assembleDebug passed (3s; package task up-to-date). Installed and candidate APKs
both passed v2 signature verification with the same certificate. Explicit
Samsung SM-S908B personal-user 0 `install --user 0 -r` returned Success; package
presence was confirmed afterward. APK SHA-256:
`29108e22bb0e28a5f98f1bf304fc91516361bc757b438a99687d93a221233ace`.
No uninstall, data clear, app launch, login, financial operation or phone test.
This supersedes the earlier no-Samsung-installation status for this iteration;
physical visual acceptance remains pending.


### Transfer-form fidelity — 2026-11-18

The maintainer authorized the next screen after accepting the expense form.
The scoped P11.07/S3 follow-up uses low-fidelity `bD37z`: Transactions Back,
Record transfer heading, outside-Cuenora explanation, stacked source/destination
selectors, sent/received actual amounts, optional directional reference rate,
business date, two movement previews, Review transfer and outlined Cancel.
Existing description, record-type switching, active-account eligibility and
review/save/discard/retry semantics remain available. No automatic conversion,
bank execution, new financial policy or backend change is introduced.

Draft previews reuse the exact shared money serializer, positive-minor-unit
check and native amount formatter. Invalid, missing or out-of-range inputs show
instructions, never fabricated zero movements. Preview account metadata must
match the selected currency and active status, with a distinct destination.
Entered actual amounts remain independent of the optional quote. Existing
review-time validation and discrepancy explanation remain authoritative.

Structural RED was observed on the previous form (missing Record transfer).
Final app/test APK builds and lint (zero issues) pass. The seven new transfer
checks and four expense compatibility checks pass together (11/11): field order,
exact explicit-save values, no posting during preview/review, optional quote and
mismatch behavior, same-currency rejection, duplicate/archived account selectors,
unavailable/invalid amounts, discard and narrow large-text reachability.
Synthetic light/dark and 1.5x text captures were inspected; financial preview
amounts retain IBM Plex Mono. Shared host tests are Gradle-up-to-date with 243
prior passes. Repository/whitespace checks and previous Transactions source/test
hashes pass. Independent source verification passed 21 assertions, including
normalized Income equivalence, unchanged expense selector/lifecycle behavior,
exact parsing and no quote inference. Parent spot checks confirmed the accepted
expense fields/selector and TransferReview preservation.

Full native suite: 176 tests, 167 passes and 9 failures. Seven remain the known
DatePicker matcher failures. The other two are the previously observed Back
window-focus exception and manual-date unchanged-value assertion
(`0001-01-01` expected, `2026-11-08` retained). A bounded two-test recheck passed
the manual-date case but retained the Back focus failure. Native date source,
its helper and test are unchanged from HEAD. No root cause, globally green suite
or calendar/focus repair is claimed; historical investigation remains in the
expense/account-form evidence. The new transfer tests passed in the full run.
No new transfer/expense-specific failure was observed.

Risk: item 3 — shared recording-shell routing and reused selectors require
income/expense compatibility verification. Global RDD is OFF; no native review,
consent prompt or mode change. No commit, publication or Samsung update claimed.


### Income-form fidelity — 2026-11-18

The maintainer explicitly requested the remaining Income presentation update
(P11.05/S3). Current Pen inspection found no independent Income form reference;
the approved `UZrhR` expense structure is adapted for Income without claiming a
new Pen design. The form now has Transactions Back, Record income, stacked
currency/category/account selectors, category before account, income-specific
report/balance guidance, Review income and outlined Cancel. Existing type
switching, exact amounts, explicit business dates and confirmation remain.

Income and expense reuse one presentation function instead of retaining two
parallel implementations. The income account menu still permits only active,
normal, same-currency accounts or explicit no-account assignment; savings remains
available for expenses only. An incompatible selected account is preserved and
rejected at review until explicitly changed, never silently removed. Category
kind filtering, optional metadata failure recovery, unchanged session validation
and secure posting/retry flow remain authoritative.

Structural RED was observed before implementation (missing Record income).
Final app/test APK builds and lint (zero issues) pass. Six new Income tests and
all eleven Expense/Transfer presentation checks pass together (17/17), including
exact accountless/assigned save values, normal-only choices, savings rejection,
currency-change selection preservation, category filtering, unavailable metadata,
discard and narrow large-text type switching. Light/dark/1.5x text synthetic
captures were inspected. Shared host tests are Gradle-up-to-date with 243 prior
passes. Repository/whitespace and preserved Transactions source/test hashes pass.
Independent source verification passed 21 assertions, including 16 account-policy
combinations and exact specialization to the prior Expense implementation.
Full native suite: 182 tests, 174 passes and 8 failures, matching the seven known
DatePicker matcher cases and the previously observed Back window-focus failure.
All 17 Income/Expense/Transfer presentation checks pass in that run; no new form
failure was observed. The earlier manual-date assertion did not recur in this
run; its historical root cause remains unclassified. Parent source spot checks
confirmed unchanged selector, transfer helpers, lifecycle and discard/busy code.
No globally green suite, calendar/focus repair or physical acceptance is claimed.

Risk: item 3 — shared income/expense fields and recording shell; compatibility
with accepted Expense/Transfer behavior requires verification. Global RDD is OFF;
no review, consent prompt or mode change. No commit/publication.

The maintainer explicitly requested the Samsung update after the Income changes.
Normal assembleDebug passed (4s; package task up-to-date). Both installed and
candidate APKs passed v2 signature verification with the unchanged certificate.
Explicit Samsung SM-S908B personal-user 0 `install --user 0 -r` returned Success.
The post-install APK SHA-256 exactly matches the built candidate:
`d3aec7730c68231678880be7a789f2adb217c6c00ebcfc4ff66461a8a9188b50`.
This installs both Income and transfer-form updates and supersedes their earlier
no-Samsung-installation notes. No uninstall/data clear, app launch, sign-in,
financial operation or phone UI test. Physical visual acceptance remains pending.


### Transaction-filter fidelity — 2026-11-18

The maintainer accepted the scoped P11.06/S3 presentation follow-up for `XtxVR`:
full-screen Filter transactions with Transactions Back, stacked optional From
and Through dates, Account and Category selectors, explicit accountless action,
business-date meaning, and full-width Apply/Reset/Cancel. Currency and transaction
type controls remain out of scope because the current browser contract does not offer
those filter capabilities. Existing account/category identity and archived
choices, pagination, retry, loading and validation messages are preserved.

The browser still owns in-memory drafts and server queries: Apply validates and
refreshes; Reset changes draft only; Back/Cancel restores applied selections
without reading history. No browser, recording form, financial, backend or
persistence implementation changed. The new modal explicitly inherits the
activity screenshot-protection policy; its popup does too.

Structural RED was observed on the old dialog (missing Filter transactions).
Initial focused 15 had 14 passes and a popup-Back blocker. Removing the redundant
screen BackHandler alone did not resolve it. The final modal guards parent Back
and dismissal through each popup's actual composition lifetime, including exit
animation, rather than expanded state alone. The same hardware Back regression
now proves popup-first closure, retained draft, then filter closure on next Back;
busy guards remain authoritative. A test-only `isPlatformPopup` matcher did not
match Compose's window despite its secure flag; the corrected window-type/focus
matcher retains the actual security assertion. Final targeted Back/security
recheck passed 2/2, including secure Dialog and popup window flags.

Final app/test APK builds and lint (zero issues) pass. Shared host tests are
Gradle-up-to-date with 243 prior passes. Light/dark/1.5x synthetic captures were
inspected without changing production screenshot protection. Independent source
verification passed 27 assertions; parent confirmed unchanged overview/amounts,
void host/helpers, recording form and complete browser implementation. Existing
UI tests were adapted only for selectors, selected semantics and scrolling;
the historical native calendar helper is unchanged.

Full native suite: 190 tests, 183 passes and seven known DatePicker matcher
failures. All eight new filter cases, five browser cases and both scoped UI
compatibility cases pass in that run, as do all 17 recording-form fidelity
cases. The earlier unrelated Back-focus/manual-date symptoms did not recur;
no incidental repair or globally green suite is claimed. Final synthetic
captures use the corrected source. The maintained legacy date-picker test was
not replaced or suppressed; manual-date filter query/validation is covered by
an additional public-interface test.

Risk: items 2/3/4 — secure modal inheritance, shared history presentation and
popup/dialog Back ordering. Global RDD remains OFF; no review or mode change.
No commit or publication; physical visual acceptance pending.

After the explicit Samsung update request, normal assembleDebug passed (4s;
package task up-to-date). The installed and candidate APKs verified with v2 and
the same existing signing certificate. Explicit Samsung SM-S908B personal-user 0
`install --user 0 -r` returned Success. The post-install APK hash exactly matches
the candidate SHA-256:
`a5995204ce93a91b69c4e1c59fa897431cbe9ddd8687100600d08beda6fb65cc`.
The new filters are now installed alongside prior form updates. No uninstall,
data clear, app launch, login, financial operation or phone UI test. This
supersedes the earlier no-Samsung-installation note for the filter iteration.


### Recording/filter fidelity publication — 2026-11-18

The maintainer explicitly authorized chained PR publication through the current
`gh` session, no linked issue, and size exceptions for cohesive review units.
The previous feature-branch-chain strategy is retained; no merge is authorized.
All original source/test bytes were preserved. Fresh isolated builds of every
source slice pass app/test APK assembly and lint with zero issues. Historical
native limitations remain as documented above; publication does not rerun or
claim a globally green native suite.

| Position | PR | Unit | Initial source review budget |
| --- | --- | --- | --- |
| Tracker (draft) | [#169](https://github.com/cuenora/cuenora/pull/169) | tracker | 21 — approved exception |
| 1 | [#170](https://github.com/cuenora/cuenora/pull/170) | overview | 222 |
| 2 | [#171](https://github.com/cuenora/cuenora/pull/171) | expense | 333 |
| 3 | [#172](https://github.com/cuenora/cuenora/pull/172) | transfer | 467 — approved exception |
| 4 | [#173](https://github.com/cuenora/cuenora/pull/173) | income | 359 |
| 5 | [#174](https://github.com/cuenora/cuenora/pull/174) | filters | 579 — approved exception |

Each child targets its immediate predecessor. Transfer and filter exceptions keep
their behavior, tests and documentation together; the aggregate tracker exception
is also approved. Passive publication bookkeeping belongs to the final child.
The tracker stays draft/no-merge until its children are reviewed and integrated.

CI Backend/Audit reports denied unmaintained warnings for the unchanged chrono
and chrono-tz dependencies, including on the documentation-only tracker. Other
checks are still running; no audit gate or dependency was changed. These PRs are
published, not merged, and earlier no-publication notes are historical.
See `odd/tasks/android-recording-fidelity-publication.md` for delivery evidence.

The recording/filter publication chain (#169–#174) is now integrated in main, ending at `21b77fb`. The chain inherited the dependency audit fix from #176. This closes the publication work, not full Pen fidelity or physical keyboard/layout acceptance.

### Transaction type and currency filters

Android exposes optional Type and Currency selectors in transaction history.
They combine with the existing filters and are sent to the server on each page.
Transfers match either sent or received currency according to the backend
contract; the app does not filter a partial page locally.

### Transaction detail and overview

The Android overview uses the Pen low-fidelity frame `EBFeU` for date grouping,
compact amounts, and selectable rows. The detail follows the hierarchy of
`v3Azl` for recorded type, amount, business date, and account/category context.
Voiding a posted transaction starts only from its detail; existing confirmation
and pending-void recovery are unchanged. Editing and change history were not added.

### Edit a posted expense

The approved first scope is amount, business date, category, and description.
Currency and account stay fixed; other transaction kinds and history are out of
scope. Pen `v3Azl` defines the Edit record entry point but not an edit form.
The shared patch preparation now omits unchanged fields and distinguishes
clearing an optional value from keeping it. Android opens the prefilled form from the posted expense detail and requires
review before sending a correction. An encrypted, owner- and backend-bound
journal retains the original patch and idempotency key for recovery after
an uncertain result. An acknowledged correction refreshes the financial views.

### Upcoming payments fidelity (P11.08)

The Recurrence overview follows low-fidelity Pen frame `kTAYW`: add a recurring
expense first, open rule management separately, and group upcoming payments by
due date. Each planned payment offers a review entry point; opening it does
not prepare or submit a write. Existing payment, skip, postpone, filtering,
pagination, and retry behavior remain available. The overview does not add
a forecast cutoff or calculate a planning difference from paginated payments.

The isolated API 37 emulator reproduced both new tests failing before the
implementation; all 13 recurrence tests then passed. The full Android run
passed 190 of 194 tests. The four failures (one Accounts and three Transactions
assertions) also reproduced on unchanged `105eb83` on the same emulator.

### Planned payment detail fidelity (P11.08)

The planned occurrence detail follows low-fidelity Pen frame `TX2kv`: it
distinguishes the due date from payment, shows the source and its recorded
balance when available, and separates recording an actual payment from changing
the due date or skipping the occurrence. Not paid yet returns to the overview
without a write. Existing review and recovery flows are unchanged. The detail
does not derive a horizon-wide planning difference or add a dedicated rule drill-in.
Both new detail tests failed before the change. All 15 focused recurrence tests
and all 196 Android instrumented tests passed afterward on isolated API 37.

### Confirm payment fidelity (P11.08)

The Android payment form and review use the wording and accounting hierarchy
of low-fidelity Pen frame `RvSNe` without collapsing the existing validation
and explicit submission steps. For an available, active source account in the
same currency, the review subtracts the validated actual expense from the
recorded balance using exact decimal arithmetic and labels the result an
estimate. Accountless payments show no balance effect, and uncertain retries
do not show a new estimate. Cancel leaves the payment unrecorded; Keep editing
preserves the draft. No session, retry, or backend contract changes.

The new balance estimate and cancellation assertions failed before the change.
All 17 focused recurrence tests and all 198 Android instrumented tests passed
on isolated API 37. APK builds, lint, and repository validation passed.

### Add recurring expense fidelity (P11.08)

The Android creation form follows low-fidelity Pen frame `oELfw`: expense
details and the optional source account come before the recurrence schedule.
Review schedule uses the existing review step; Cancel still asks before
discarding changes. The existing native date inputs and explicit IANA time-zone
input remain. Rule editing, schedule generation, and payment recording are
unchanged.

The new creation-form test failed before the change, while the edit regression
case already passed. Afterward, all 19 recurrence tests and all 200 Android
instrumented tests passed on isolated API 37. APK builds and lint passed.


### Savings overview fidelity (P11.09)

From Home, open **View savings**. The overview follows Pen frame `Z1CwQy`:
recorded savings are a subset of Accounts, grouped by currency, with partial
totals labeled until the last account page. Interest terms are optional;
forecast and credited amounts do not become a second balance. The account list
does not infer per-account interest configuration.

**Add savings account** and **Record transfer** open their existing forms with
the relevant type selected. An account row opens the existing Savings detail;
**Record credited interest** opens its actual receipt form after selecting the
savings account if needed, then requires an independent receiving account
selection in the form. No new backend, balance, or posting behavior is
introduced. Savings detail, terms, and receipt screen fidelity remain separate.

Final focused instrumentation: 15/15 on an isolated API 37 emulator.
Android-host shared tests: 253/253, including independent recovery probes;
all 24 selected legacy outcomes matched the baseline. APK builds, lint and
repository validation passed. The full pre-copy-correction instrumentation
run was 199/204; all five failing tests also reproduced on baseline
`ef114f1`. No physical-device or live-backend verification was performed.

### Savings account detail fidelity (P11.09)

Pen frame `xxExF` guides the account header, recorded balance, activity
actions, and separate estimated and credited interest sections. The displayed
balance comes from the existing account read; a missing balance is not zero.
The detail reuses the transfer, terms, estimate and receipt forms without
changing posting or recovery.

Activity opens Transactions filtered by the selected account. The credited
interest link adds the interest type filter and shows credits **to** the
account, not interest attributed to it when another account received the
money. A denied read keeps the detail open instead of navigating to unfiltered
history. The detail does not claim that receipt history is empty or infer an
estimate from the posted balance.

Final focused instrumentation on isolated API 37: 19/21, including all new
detail, navigation and denied-scope checks. Both failing date-picker tests also
failed on the previous Savings overview APK. Before the final scoped navigation
correction, the complete suite was 202/210: seven failures also reproduced on
the previous APK, and the remaining native input case passed on targeted
candidate recheck. Final APK builds, lint and repository validation passed.
No physical-device or live-backend verification was performed.

### Native date and navigation-inset regression follow-up

Rechecked the eight previously reported failures; seven reproduced in this
follow-up's baseline runs. Native date interactions now target the dialog window explicitly; the
manual-date test settles the IME before tapping the actual dialog buttons.
For the inset check, the disposable AVD was cold-booted with software
navigation (`hw.mainKeys=no`), so the test still verifies a real nonzero inset.
The unchanged baseline inset test passed after that AVD correction.

Final isolated API 37 evidence: original failures 8/8, manual-date repeat
3/3, and complete Android instrumentation 211/211. App/test APK builds, lint
and repository validation passed. The production APK SHA-256 was unchanged by
this follow-up. No physical device or live backend was used.

### Interest terms fidelity (P11.09)

Pen frame `ARmOG` guides the dedicated interest terms form. It shows the
nominal annual rate, effective date, payout frequency and explicit
capitalization before review. The calculation policies are read-only; the
draft does not infer a bank's interest terms. Terms and rates keep separate
review/confirm actions and immutable version histories. History is available
on demand and cancel returns to the savings account detail, confirming
discard if the draft has changed. Confirming one version and reloading
does not mark an unconfirmed version or another form's draft as saved.
No saving or projection rules changed.

Final isolated API 37 evidence: 19 focused tests and all 215 Android
instrumentation tests passed. APK builds, lint and repository validation
passed. The settings Back test now uses a real system Back key directed at the
focused window; it retains all previous navigation assertions. No physical
device or live backend was used.

### Credited interest receipt fidelity (P11.09)

Pen frame `SyJ8M` guides the form and explicit confirmation. The savings
account shown for context does not select the receiving account. The receipt
uses the actual amount, date and currency of the account that received it.
The review previews only the receiving account's estimated balance change
when a matching recorded balance is available; selecting a different
receiver does not change the savings balance. An unresolved retry never
shows another balance change. Cancelling asks before discarding an edited
receipt and never posts money. Backend posting and recovery are unchanged.

Final isolated API 37 evidence: 22 focused tests and all 219 Android
instrumentation tests passed. APK builds, lint and repository validation
passed. The review tests cover a different-currency receiver, a mismatched
owner, an unrepresentable result, and uncertain retry without a new
projection. No physical device or live backend was used.

### Insights period overview fidelity (P11.10)

Pen frame `dmBaV` groups inclusive business-date and currency controls,
realized income/spending, net flow, category shares, and current recorded
balances. Category amounts and percentages remain readable without the bars.
The balance section uses the existing Home snapshot for the selected currency;
savings is a subset, not an additional amount, and changing the report period
does not redefine current balances. The report still includes accountless
activity, but its API does not expose a separate accountless subtotal.

The existing monthly trends and broader period transaction-history links remain
available. Category links now open the dedicated detail described below.

Verification: both new behavior tests failed on the previous screen. All five
focused Insights tests and the full 221-test Android instrumentation suite
passed on an isolated API 37 emulator. APK builds, lint, and repository
validation passed. No physical device or live backend was used.

### Insights category detail fidelity (P11.10)

Pen frame `SI8Ki` opens from Spending by category and keeps the selected
business-date period, currency, recorded category spending, and percentage.
The contributor list reuses owner-scoped transaction history, restricted to
posted expenses for the exact selection. Accountless expenses are included.
Uncategorized scans the date/currency expense pages for null-category rows;
an empty filtered page can still have more results. Report totals and history
pages are separate reads, not a single snapshot.

Selecting a contributor opens the existing read-only record presentation and
Back returns to the category. **Change report filters** returns to Insights
without changing the main Transactions tab's filter or adding an API option.

Verification: two new behavior tests failed on the previous screen. All eight
focused Insights tests and the full 224-test Android instrumentation suite
passed on an isolated API 37 emulator. APK builds, lint, repository validation,
and independent transaction-detail compatibility and offline build checks
passed. No physical device or live backend was used.

### Home upcoming-payment rows (P11.10)

The `BF49A` Home overview now shows generated planned occurrences through the
selected planning date, inclusive, including overdue and accountless payments.
Rows keep their recorded amount/currency and identify the source account when
available. Explicit pagination uses the existing due-date-ordered endpoint;
projected payments remain in the planning summary, not in the occurrence list.

Review opens the existing occurrence detail after an authenticated, fresh lookup
of the exact occurrence. Opening or leaving a row never records payment. Back
and **Not paid yet** return to Home. **View recurrence** still opens the broader
flow without replacing its filters. An occurrence that is no longer planned
does not offer payment actions. Pending-operation recovery and posting continue
to use the original recurrence workflow. If one screen resolves a pending
operation, returning to the other screen does not resurrect its old review.

Verification: two new UI tests failed on the previous screen, and a shared
test reproduced a stale review after cross-screen recovery before the fix.
All 13 focused tests, the full 226-test Android instrumentation run on an
isolated API 37 emulator, and an additional toolbar Back regression passed.
Shared suites passed on Android host (254) and iOS simulator (255). APK builds,
standalone lint, repository validation, and independent verification passed.
No physical device or live backend was used. If a postponed occurrence
invalidates a pagination cursor, **Refresh planning** restarts the list.

Accounts with complete coverage and neither pending nor projected payments use
a compact outlined planning card. The account heading, metadata, balance and
date-scoped status align with the other account cards without adding a warning,
zero payment rows or a redundant estimate. Cards with commitments or incomplete
coverage retain their existing presentation.

Verification: the inset regression failed on the old flat row, then passed.
All six focused tests and all 228 Android instrumentation tests passed on an
isolated API 37 emulator. The 320 dp dark capture at 150% font scale was
visually checked. APK builds, lint, and repository validation passed.

### Session settings (P11.01)

The Settings gear opens a full-screen session view over the current tab.
Back returns to that tab without discarding its state. Sign-out uses the
existing guarded session action; no new preferences or permissions are added.

Verification: Settings navigation and chrome checks passed in the focused
Android instrumentation run on an isolated API 37 emulator.

### Home first-use (P11.10)

Home uses Pen frame `j0THl` only when owner-scoped account and unfiltered
activity reads both confirm an empty list. Add account leads; direct income
and expense actions reuse the existing recording workflow without selecting an
account. An unavailable or inconclusive check leaves the ordinary Home available.
Returning after a financial change rechecks the empty state. A read that can
renew the session runs in the application scope; leaving Home discards any
late result without interrupting an in-flight renewal.

Verification: 15 focused and 232 full Android instrumentation tests passed
on an isolated API 37 emulator, along with 255 shared Android host tests.
Independent review then found the renewal-cancellation edge. The new
regression failed before the scope correction, and all four first-use tests,
APK builds, lint and the independent targeted recheck passed afterward.
The full suite was not rerun after that bounded correction.
