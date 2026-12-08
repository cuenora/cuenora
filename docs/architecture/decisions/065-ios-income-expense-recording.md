# ADR-065: Reviewed iOS income and expense recording

- **Status:** Accepted
- **Roadmap:** P12.06

## Decision

Use the shared recording session and transaction repository from [ADR-060](060-android-income-expense-recording.md). SwiftUI presents the same reviewed operation from Home, Transactions, or an active account. It supplies exact decimal strings and a calendar day in the confirmed profile time zone. A session-owned facade returns only form data and status, never the owner's identity, credentials or operation key.

Keep unresolved operations in a separate Keychain service from credentials and first-account recovery. Store the immutable typed command and original key before posting, scoped to the signed-in owner and origin, with device-only, non-synchronizing protection. Do not automatically replay on launch or allow a different operation to replace the journal entry.

## Consequences

- iOS uses existing shared ownership, validation, and idempotency logic without a server or schema change.
- One scene owns the active form for the shared authenticated session. If its view disappears while a request is running, the sent command can resolve without exposing its draft in another scene.
- The standalone store follows the existing onboarding Keychain pattern rather than broadening or migrating existing credential or account storage.
- Retiring a session forgets its in-memory state, not the journal. An acknowledgement compares the exact persisted operation before deleting it, so a delayed cleanup cannot erase a newer command.
