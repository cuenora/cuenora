# ADR 067: Reuse the shared recurrence session on iOS

- **Status:** Accepted
- **Date:** 2026-12-08

## Decision

Use one `AuthenticatedRecurrenceSession` per signed-in iOS lifetime. SwiftUI
owns input fields and navigation; shared code owns validation, prepared
changes, authority checks, pagination and HTTP writes. iOS supplies a
device-only Keychain implementation of `RecurrenceJournal`.

## Why

Using a separate iOS writer would create a second implementation of review,
posting, and recovery rules. The shared session already preserves the original
keyed command and distinguishes a planning change from recording an actual
expense. It also distinguishes a keyed retry from a non-keyed change that
needs a fresh read before another attempt.

## Consequences

- Upcoming payments and rules are fetched through existing owner-scoped
  contracts. They remain separate from recorded transaction history.
- The journal is separate from authentication and ordinary recording. Its
  entries are isolated by backend origin and owner; an acknowledgement checks
  the exact pending record before removing it.
- Reopening the app surfaces the saved intent but never sends it. Sign-out
  retires the bridge and cancels its native operations.
- Only a confirmed actual payment refreshes history and any affected account.
  Skip, postpone, and rule changes do not change balances.

See the [recurrence lifecycle](../../product/recurrence-lifecycle.md) for the
financial policy and [ADR 065](065-ios-income-expense-recording.md) for the
ordinary recording boundary.
