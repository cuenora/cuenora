# P12.11 — Native iOS dashboard and statistics
Branch: `feat/p12-11-ios-dashboard`; baseline: `da2e3e1`; delivery: ask-on-risk; forecast: 650–900 authored lines.
Verification: disposable local iOS simulator/loopback XCTest, offline shared tests, repository checks.

## Specs

- S1 — “Implement dashboard/statistics with per-account pending payments and labeled funding differences, separate from posted balances and grouped by currency.” Home shows posted account balances separately from planning; shows pending and projected amounts, unassigned commitments, completeness, and cutoff. No amount is converted or posted.
- S2 — “Implement dashboard/statistics with per-account pending payments and labeled funding differences, separate from posted balances and grouped by currency.” Insights shows realized flows, monthly breakdown, and expense categories by currency and inclusive reporting dates, independent of Home’s cutoff.

## Tasks

- [x] T1 — S1/S2 — inline; shared signed-in attachment and native presentation use the same shell and fixture, so the change is not split into parallel writers; verified; implementation commit `23d3b0d`.

## Log

- L1 — Comencemos con la tarea **P12.11 Implement dashboard/statistics with per-account pending payments and labeled funding differences, separate from posted balances and grouped by currency.** del [plan maestro](./docs/plans/master-plan.md)
- L2 — Android already ships both surfaces. iOS reuses the authenticated shared planning and reporting readers without modifying backend, Android, or money calculations. RDD is globally off.
- L3 — Insights XCTest on the baseline failed at the missing realized income/net flow and currency control. Baseline Home initially failed before its assertion (simulator runner exited, then returned Mach -308); no functional RED claimed for Home.
- L4 — Independent verification found that incomplete account subtotals lacked their own labels. The Home XCTest failed on both missing labels, then passed with explicit incomplete labels. The scoped recheck cleared the finding.
- L5 — Corrected native Home/Insights: 2 passed. Account and Keychain regressions: 4 + 6 passed before the presentation-only correction. Shared: 255 Android-host + 265 iOS-simulator passed. No hosted or physical-device checks.
