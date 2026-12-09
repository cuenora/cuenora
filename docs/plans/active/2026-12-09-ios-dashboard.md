# Execution plan: iOS dashboard and statistics

- **Status:** Verified locally; not published
- **Date:** 2026-12-09
- **Roadmap task ID:** P12.11
- **Tracking issue / PR:** Not created

## Goal and user-visible outcome

Home separates posted balances from the funding comparison. Insights shows
realized flows for a chosen date range. Neither mixes currencies.

## Existing state and evidence

The iOS shell has Home and Insights placeholders. Android already uses the
shared authenticated planning and reports readers. See the [product metrics
policy](../../product/dashboard-metrics.md) and [work log](../../../odd/tasks/p12-11-ios-dashboard.md).

## Scope and constraints

Reuse read-only contracts, shared date and amount validation, and the existing
signed-in lifecycle. Keep the two date selections independent. No backend,
Android, hosted service, device, or delivery changes.

## Steps and acceptance

- [x] Render posted balances and labeled planning numbers by account and currency.
- [x] Render period totals, monthly flows and category expenses by currency.
- [x] Verify incomplete planning, exact currency display, and signed-in retirement ordering.

## Verification

| Check | Observed result |
| --- | --- |
| Offline shared Gradle suites | 255 Android-host and 265 iOS-simulator tests passed, with no test skips. |
| Signed Debug XCTest on disposable iOS 26.5, loopback only | Two dashboard tests passed on the corrected candidate. Four account regressions and six Keychain tests also passed before the presentation-only correction. |
| Independent verification | Found and rechecked missing row-specific completeness labels. The regression failed before the correction and passed afterward. Date and exact display probes passed in two time zones. |
| Repository validation, Xcode project syntax, Git whitespace | Passed. |

The initial Home baseline attempt stopped before its assertions with a simulator
runner failure. The Insights baseline reached and failed its missing-content
assertions. Existing Kotlin/Native and Swift build warnings remain. No physical
device, hosted API, minimum-version runtime, full accessibility certification,
or native delayed-response dashboard sign-out test was exercised.

## Risks, assumptions, and decisions

Risk: items 2 and 4 (authenticated financial data visibility and retirement ordering).

## Completion notes

The shared readers remain unchanged. The native bridge clears both report states
when the authenticated presentation retires. One work unit keeps Home, Insights,
their shared shell attachment, and the fixture together.
