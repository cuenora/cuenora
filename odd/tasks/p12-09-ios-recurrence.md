# P12.09 — iOS recurrence and due payments
Branch: `feat/ios-recurrence`; delivery: `ask-on-risk`; initial forecast: ~1,000 authored lines across native recurrence workflows and tests.
Runners: shared Gradle host/simulator suites and isolated iOS XCTest.

## Specs
- S1 — “P12.09 Implement recurrence and due-payment workflows.” Phase 12 is native iOS. Use the existing recurrence contracts and shared session. Provide native browsing of planned occurrences and rules, including paging and explicit failure/retry. Do not mix planned and posted activity.
- S2 — Rule workflows: create, edit, pause and resume with explicit review and established occurrence preservation. Use the existing exact amount, category, optional account, frequency, date and time-zone policy.
- S3 — Due-payment workflows: review planned occurrence, skip, postpone, or confirm actual amount, business date and optional account. Only explicit confirmation posts an expense. Reuse shared original-command/key recovery, with device-only iOS storage and no automatic replay.
- S4 — Bind presentation to the authenticated lifetime. Verify with synthetic local data; no backend, Android, savings, report, or remote delivery changes.

## Tasks
- T1 · S1/S4 · inline: signed-in native planning browser and read-only coverage · verified locally · `952911b`.
- T2 · S2/S4 · inline: reviewed rule actions and secure recovery · verified locally · `952911b`.
- T3 · S3/S4 · inline: reviewed occurrence actions and posted-data invalidation · verified locally · `952911b`.

## Log
- L1 — Comencemos con la tarea **P12.09 Implement recurrence and due-payment workflows.** del [Plan Maestro](docs/plans/master-plan.md)
- L2 — Baseline `f2a6b4b`; P11.08 already implemented shared recurrence and API contracts. Reuse them without changing common behavior; iOS still needs a native route and platform journal. RDD is globally off.
- L3 — Native RED reproduced the missing Home entry. The read-only flow passed on iOS 26.5 after the synthetic fixture supplied the ten-item category catalog required by the existing shared recurrence read. Pause and actual-payment entry then independently failed on the read-only candidate for their missing controls.
- L4 — 18 scoped iOS 26.5 tests passed (six recurrence, two navigation, four recording, six Keychain) and the original shared candidate passed 255 Android-host / 264 iOS-target tests. The independent verifier found one shared root cause with two manifestations: dismissing an iOS recurrence editor used a cancellation API that cleared operational notices, restoring stale rows after access denial or hiding failed reload after a successful post. Both cases reproduced RED with loopback fixtures. The bounded correction separates native editor dismissal from acknowledging access/storage/read status; correction GREEN and targeted independent readback are pending. The initial reviewer stopped after the findings due to its provider usage limit.
- L5 — One bounded correction preserved operational notices on dismissal and prevented new prepare calls on denied/retired iOS state. Corrected Kotlin matched the offline scratch snapshot and passed 255/264 tests; final native focused results included both dismissal regressions, original-key/body relaunch, and pause/resume. The independent verifier rechecked the two findings; the final retry probe removed the stale posted occurrence and confirmed that no second write was sent. Feature code, usage docs, ADR and tests ship together in `952911b`, above the advisory size due to their coupled verification. No publication.
