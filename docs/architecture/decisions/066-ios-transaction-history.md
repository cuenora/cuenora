# ADR 066: Keep iOS transaction history in the signed-in lifetime

- **Status:** Accepted
- **Date:** 2026-12-08

## Decision

Use the existing shared authenticated history reader and `TransactionQuery` for
native iOS transaction browsing. Keep the opaque cursor and parsed filters in
one in-memory browser per signed-in lifetime; expose only display data and
filter choices to SwiftUI. The native filter sheet owns an editable draft and
does not replace the browser query until Apply.

## Why

Filtering downloaded pages would miss matching rows and could misrepresent
cross-currency transfers. The server already owns filtering, ordering, and
exclusive cursor semantics. A browser tied to an individual tab or scene would
discard useful pages on navigation and could accept results after sign-out.

## Consequences

- Refresh, filter replacement, and acknowledged recording start at the first
  page. An obsolete request cannot publish after it is canceled.
- An ordinary append failure keeps the visible results and the retry boundary.
  Access denial discards all history and choices; retry starts at page one.
- Transfer rows show both exact amounts in one event. No balances, exchange
  conversions, or aggregate totals are computed.
- The app makes separate requests for reference choices. Their temporary
  unavailability is stated explicitly and does not fabricate a name or an
  empty history. Nothing is cached on disk.
