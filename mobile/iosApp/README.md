# Cuenora for iOS

The SwiftUI app has native navigation, Keychain-backed authentication,
first-account setup, account browsing, dated income/expense recording,
transaction history, and transfer confirmation (P12.01–P12.08). Insights is not connected yet.

- Standard text sizes use system tabs. At accessibility text sizes, a full-width
  list keeps all four destinations reachable with native Back.
- The [design tokens](../../DESIGN.md) supply light and dark colors and the base
  heading and notice styles. Bundled Bodoni Moda and IBM Plex Mono scale with
  Dynamic Type; their existing SIL OFL licenses ship in `Cuenora/Fonts`.
- The development bundle ID `org.cuenora.ios` and iOS 15 minimum are provisional,
  not App Store reservations or a release support promise. Only ARM64 device and
  simulator builds are configured.

## Authentication

Sign-in and registration use the [official Cuenora wordmark](../../docs/product/visual-identity/logo/README.md),
Bodoni Moda headings, and IBM Plex Mono field labels. The asset catalog selects
the approved light and dark treatments. Text entry, buttons, and the tab bar
remain native SwiftUI controls; the form does not imitate the navigation
material.

- Sign in or request an account from the first screen. Registration has a generic
  response and does not sign in or establish financial authority.
- On launch the app restores and rotates a saved pair. Returning to the
  foreground checks whether it is due for renewal. The shared coordinator does
  not retry an uncertain rotation with the same credential.
- **Sign out** removes the local Keychain pair before asking the server to
  revoke it. An unconfirmed remote sign-out is shown separately.
- Authentication uses the shared build-time origin. The iOS app does not cache
  passwords or use an insecure storage fallback. Sign-in marks the password for
  system AutoFill; registration uses secure manual entry. Password recovery and
  email app-link integration are not implemented.

## First account

After sign-in, verified owners with accounts go to the tab bar. An unverified
owner can request a verification email, confirm a token, or recheck after
browser verification. Mail acceptance does not verify the email.

A verified new owner can add a normal or savings account in SEK, EUR, or USD,
or defer setup. For an optional opening balance, confirm a profile time zone
if none is saved, select the date, then review the exact amount before saving.

If the save result is unknown, the app offers to retry the original request.
The immutable command and key remain in a device-only Keychain journal bound
to the backend origin and signed-in owner. Relaunching does not retry the
write automatically. Additional-account creation remains separate work.

## Browse accounts

Accounts uses the [low-fidelity Pen overview and detail](../../docs/product/accounts-and-transactions-wireframes.md)
(PDaOP and InPc2): currency sections; one open row per account with its name,
type, status, and recorded balance; and identity before the primary balance
in detail. iOS provides native navigation, Back, and pull-to-refresh.

- Select a row to inspect its latest loaded record. Details do not make a
  separate request; returning keeps the list and its loaded pages.
- A failed first read is not an empty list. **Try again** retries a failed
  page, and **Load more** requests the next page. A refresh starts from page one.
- The display uses the shared exact money serialization, adapting the decimal
  separator without converting the amount to floating point. There are no
  partial totals, activity, or planning values in this slice.
- The browser is owned by the authenticated session, not a tab. Sign-out
  retires it. Acknowledging a first account invalidates an earlier empty list.

## Record income or expenses

Start from Home, Transactions, or an active account. Enter the exact amount,
currency, business date, and optional description and category. Select an
eligible account or leave the entry unassigned. Unassigned activity belongs
in reports but does not change any balance; ordinary income cannot go into
savings. The form follows the [Pen expense frame UZrhR](../../docs/product/accounts-and-transactions-wireframes.md)
with native controls and an explicit review before saving.

If the response is uncertain, reopen either recording action and choose
**Retry original request**. The app preserves the original details and key
in a device-only Keychain record, never replaying on sign-in or launch.

## Record a transfer

Choose **Record transfer** from Home, Transactions, or an active account.
From account details, that account is proposed as the source. Pick two distinct
active accounts, enter the actual amounts sent and received, and choose the
business date. The accounts determine the currencies; amounts in the same
currency must match.

Review both movements before confirming. An optional reference rate is quoted
in destination units per source unit. A discrepancy is informational: the app
records the two confirmed amounts, not the rate-implied amount. Cuenora does
not execute bank payments or count transfers as income or spending.

If confirmation is uncertain, any recording action can reopen the original
transfer. **Retry original request** resends the original amounts, details, and
key; neither relaunching nor reopening the form posts automatically.

## Browse transaction history

Transactions shows recorded operations by business date. Transfers appear
once with both exact amounts; accountless and voided entries are explicitly
labeled. Planned entries do not appear in this list.

Open **Filters** to choose inclusive dates, currency, account (including
unassigned entries), type, or category. **Apply** replaces the active query;
**Reset filters** clears the draft and **Cancel** leaves the list unchanged.
An empty filtered result offers **Clear filters**. **Load more** requests
the next page using the same filters; retry resumes a failed page unless
access was denied. Pull to refresh returns to page one.

## Manage recurring expenses and due payments

From Home, open **Upcoming payments**. These entries are plans, not recorded
expenses. A missed due date does not change a balance, and an unassigned
payment does not belong to an account.

- **Manage recurring rules** opens rule details. Create or edit the amount,
  schedule, explicit rule time zone, optional account, and category. Review
  before applying. Pausing stops generation, not existing planned payments;
  resuming does not recreate missed slots from the pause.
- On a planned payment, choose **Record actual payment** and enter the actual
  business date. Review the amount, date, and optional account before
  confirming. Skip and postpone are planning changes only; neither posts an
  expense. Postponement changes the due date but keeps the original scheduled
  date.
- If a keyed request is uncertain, choose **Review original request** and then
  **Retry original request**. The device-only Keychain journal keeps the
  original request and key. Opening the app or the screen never replays it.

See the [recurrence lifecycle](../../docs/product/recurrence-lifecycle.md) for
the distinction between a rule, an occurrence, and a recorded expense.

## Manage savings and record credited interest

From Home or Accounts, open **Savings** for the recorded savings subset, grouped by
currency. Open a savings account to view its recorded balance and history.

- Add an effective-dated terms version or an independent nominal annual rate
  version. Review each before saving; neither changes posted money.
- Enter explicit forecast dates to request an estimate. Review its assumptions
  and payouts separately from the recorded balance.
- Choose **Record credited interest** for a real bank credit. Select the account
  actually credited, then review the amount and business date before confirming.
  A payment into a different account does not also credit savings.
- If the result is uncertain, reopen Savings to review and retry the original
  request. The device-only Keychain record is not an automatic retry queue.

See the [savings policy](../../docs/product/savings.md) for calculation and
accounting rules.

## Dashboard and statistics

**Home** groups posted balances by currency, including balances retained in
archived accounts. Savings are already included in those totals. Payment
planning shows each account’s pending and projected payments through the
selected civil date, including overdue items. The **funding difference** is
an estimate, not a balance or permission to spend. Unassigned commitments do
not reduce any account’s estimate, and incomplete coverage never displays
a funding difference for the affected account.

**Insights** groups realized income, spending, net flow, monthly flows and
category spending by currency. Choose an inclusive reporting period separately
from Home’s planning cutoff. The report starts with the current month in the
confirmed profile time zone. The component reports are separate reads rather
than an atomic snapshot. Refresh either surface to fetch current figures;
sign-out discards both.

## Startup assets

The system launch screen uses the `LaunchBackground` and `LaunchMark` assets
declared in `Cuenora/Info.plist`. SwiftUI uses the same assets for a brief
crossfade over the first view. The three blue curves sit on a transparent
canvas, so there is no separate badge behind the mark. The transition does not
gate session restoration or intercept interaction, and Reduce Motion skips the
fade. Keep the system and SwiftUI assets in sync when changing the launch
appearance.

## App icon

Open [AppIcon.icon](Cuenora/AppIcon.icon) in
[Icon Composer](https://developer.apple.com/documentation/Xcode/creating-your-app-icon-using-icon-composer)
to edit the iOS app icon. It uses separate system light/dark fills and a blue
foreground layer from `IconArtwork/CuenoraMark.svg`. Keep `AppIcon` as the
primary app icon in the Xcode target; Xcode also emits the legacy bitmap.
Preview Default, Dark, and Mono after artwork edits. The app icon is separate
from the launch-screen image.

## Build without signing

First configure Java and the Android SDK as described in the
[mobile setup](../README.md). From `mobile/`, use an external DerivedData directory:

```bash
scratch=$(mktemp -d)
xcodebuild -project iosApp/Cuenora.xcodeproj -scheme Cuenora \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$scratch/simulator" CODE_SIGNING_ALLOWED=NO build
xcodebuild -project iosApp/Cuenora.xcodeproj -scheme Cuenora \
  -configuration Debug -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$scratch/device" CODE_SIGNING_ALLOWED=NO build
```

For Xcode IDE builds, open `Cuenora.xcodeproj` with a valid Java environment;
an already-running Xcode may not inherit shell changes. No development team or
provisioning profile is checked in. For device signing, supply your own
`DEVELOPMENT_TEAM` Xcode build-setting override without committing it; choose
a bundle identifier and provisioning profile available to that team.

## Shared framework integration

The pre-Sources build phase invokes `:shared:embedAndSignAppleFrameworkForXcode`
using Xcode's SDK/configuration. Following Kotlin's
[direct integration](https://kotlinlang.org/docs/multiplatform/multiplatform-direct-integration.html),
dependency analysis and **this target's** user-script sandbox are disabled so
Gradle can access the sibling shared build and tool caches. No global sandbox
setting changes. The static framework is linked, not copied as an app resource.

Both unsigned Debug builds passed locally on 2026-11-06 with Xcode 27.2 and JBR 25.
This does not establish official Kotlin compatibility or prove UI execution:
no simulator/device was launched, no signing performed and no backend contacted.
Shared tests were subsequently added in P10.03; later iOS work extends this
project, not a competing host.

## Simulator tests

The shared scheme covers navigation, authentication, onboarding, and account
browsing, recording, transaction history, recurrence, savings, and the dashboard in UI tests, plus the
app-hosted Keychain tests. Always use a new disposable simulator.
Authentication and onboarding tests use a loopback-only fixture with synthetic
credentials and the real simulator Keychain; the endpoint override is compiled
only in Debug simulator builds.
The full command below runs both native test targets. Use
`-only-testing:CuenoraUITests` for UI tests or
`-only-testing:CuenoraSessionTests` for Keychain tests.

The authentication UI suite checks that a rejected refresh returns to sign-in
and that relaunching does not retry the discarded session.

### App-hosted Keychain tests

`CuenoraSessionTests` calls the shared public SessionStore API to cover pair
replacement and clear, namespace isolation, concurrent writers, rejected input,
and device-only/non-sync attributes. Tests also verify that corruption returns a
redacted error and that clearing a corrupt entry allows a fresh write without
affecting another namespace. These tests make no backend requests.

With the documented Java/SDK environment, from `mobile/`, create a disposable
simulator for the installed runtime and keep build/results outside the worktree:

```bash
scratch=$(mktemp -d)
device=$(xcrun simctl create CuenoraSessionTests \
  com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro \
  com.apple.CoreSimulator.SimRuntime.iOS-26-5)
trap 'xcrun simctl shutdown "$device" >/dev/null 2>&1 || true; xcrun simctl delete "$device"' EXIT
xcodebuild -project iosApp/Cuenora.xcodeproj -scheme Cuenora \
  -configuration Debug -destination "platform=iOS Simulator,id=$device" \
  -parallel-testing-enabled NO \
  -derivedDataPath "$scratch/DerivedData" -resultBundlePath "$scratch/NativeTests.xcresult" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES \
  CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= test
```

Adjust runtime/device identifiers to an installed compatible simulator. Signing
is local ad-hoc, with no Apple account, team or custom entitlement. Never run on a
personal device or change real Keychain items. Each test uses a unique synthetic
namespace and tears it down. The trap removes only the simulator created above;
retain the external result bundle until inspection, then remove the scratch.

The bundle loads shared Kotlin symbols from the app, not a second linked static
framework. Debug disables the app's debug dylib to provide this test host;
Release behavior is unchanged. The test target requires iOS17 for SDK XCTest;
the provisional app/shared minimum remains15.

On 2026-11-07 all six app-hosted cases passed on iOS26.5. The Native CLI runner
could not access Keychain; its six service cases were migrated here, not skipped.
Gradle `:shared:iosSimulatorArm64Test` runs 32 common tests plus the CFBoolean
bridge regression. Run both suites: `:shared:allTests` alone does not prove
Keychain behavior. Xcode/Kotlin compatibility and native debug-cache warnings
remain as documented in the mobile setup guide.
