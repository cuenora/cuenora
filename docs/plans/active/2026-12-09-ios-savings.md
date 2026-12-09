# Execution plan: iOS savings

- **Status:** Active
- **Date:** 2026-12-09
- **Roadmap task ID:** P12.10
- **Tracking issue / PR:** Not created

## Goal and user-visible outcome

Manage effective-dated savings terms and rates, request a forecast, and explicitly
record actual interest from native iOS. Forecasts never change posted balances.

## Existing state and evidence

The shared savings session implements these use cases for Android, while the
iOS platform has no savings journal, bridge, or native route. See the [work
log](../../../odd/tasks/p12-10-ios-savings.md) and [savings policy](../../product/savings.md).

## Scope and constraints

Reuse the shared session, exact values, authenticated account reads, and original
write recovery. Keep projections separate from recorded money. Actual receipts
may be paid into another owned account. No backend, Android, dependency, delivery,
or live environment changes.

## Steps and acceptance

- [ ] Verify device-only, owner/origin-scoped recovery and signed-in retirement.
- [ ] Browse recorded savings and their effective-dated terms and rate history.
- [ ] Show forecast dates and assumptions without providing a posting shortcut.
- [ ] Explicitly review and confirm the actual interest receipt and receiving account.
- [ ] Exercise the workflows and original-request retry against local fixtures.

## Verification

Run the repository validator, shared Gradle host/iOS simulator tests, and scoped
native tests on a disposable simulator.

## Risks, assumptions, and decisions

Risk: items 2 and 4 (owner-bound durable recovery and authenticated lifetime ordering).
