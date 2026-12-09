# ADR 068: Use the shared savings session and a separate iOS recovery record

- **Status:** Accepted for P12.10
- **Date:** 2026-12-09

## Decision

Bind native savings to the iOS authenticated lifetime. Reuse `SavingsSession`
for effective-dated versions, estimates, receipt review, and write recovery.
Persist only a reviewed write awaiting acknowledgement in a device-only
Keychain record isolated by backend origin and verified owner. Keep its service
separate from credentials, account creation, and other financial journals.

## Rationale

Version writes retain the original account, stream, and effective date. Receipts
retain the original transaction body and idempotency key. A replacement cannot
overwrite an unresolved command, and acknowledging an older command cannot
remove an unrelated one. Sign-out clears native presentation and retires its
operations; it does not delete unacknowledged writes. Opening savings exposes
recovery without sending a write.

## Consequences

The native UI renders exact decimal values and uses the existing currency-aware
arithmetic for grouped totals. Neither the iOS screen nor the shared bridge
calculates a forecast or changes posted balances. After acknowledged receipt
posting, invalidate the existing account and transaction readers; the receiving
account is the only one credited. Estimates and configuration acknowledgements
do not trigger that posted-data update.
