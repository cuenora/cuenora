# Execution plan: iOS app icon and startup

- **Status:** Active
- **Date:** 2026-12-09
- **Roadmap task ID(s):** None
- **Tracking issue / PR:** [#194](https://github.com/cuenora/cuenora/issues/194)
- **Owner:** Cuenora maintainers

## Goal and user-visible outcome

Install a layered iOS app icon and make cold launch feel like one continuous
transition from the system screen to the first SwiftUI route.

## Existing state and evidence

- Android's existing launcher mark supplies the symbol; its startup implementation is unchanged.
- The Xcode project had uncommitted Finance metadata and workspace changes.
- The app target supports iOS 15. Xcode 27.2 and an iOS 26.5 simulator runtime are available.

## In scope

- Editable Icon Composer icon, Xcode integration, and appearance checks.
- Shared system/SwiftUI launch artwork with the Android splash’s blue curves and no disc, and a reduced-motion-aware transition.
- Shared workspace descriptor and Finance metadata without a checked-in development team.

## Out of scope

Authentication changes, Android changes, changes to minimum iOS, and App Store submission.

## Constraints and invariants

The system launch screen does not run app code. Animation is decorative and
never delays a route, intercepts input, or changes session restoration. Use
only synthetic fixture data in simulator verification.

## Steps

- [x] Author the icon in Icon Composer and set it as the primary iOS app icon.
- [ ] Integrate and verify the startup transition and shareable Xcode changes.

## Acceptance criteria

- [ ] Default, dark, clear, tinted, and pre–Liquid Glass icon appearances are verified or documented as unavailable.
- [ ] Cold launch and foreground resume look correct in light and dark mode and with Reduce Motion.
- [ ] Existing simulator tests, packaged launch assets, unsigned build, and the Finance category are verified.

## Verification

| Command or scenario | Expected result | Observed result | Status |
| --- | --- | --- | --- |
| Repository validator and Xcode asset compiler | Valid repository, compiled launch artwork | Launch mark and light/dark colors compiled | Passed |
| Disposable iOS simulator scheme | Startup assets and existing tests pass | Initial artwork: 39 passed, zero failed or skipped; after the visual revision, focused packaged-assets test passed | Passed as scoped |
| Icon Composer and Xcode asset compiler | Editable icon and generated variants | Authored in Icon Composer; Dark and clear Mono visually inspected; compiled light, dark and tintable stacks plus a recognizable legacy bitmap | Passed as scoped |
| Device Home Screen appearances | Verify default, dark, clear and tinted rendering in SpringBoard | Not yet exercised; only iOS 26.5 runtime is installed | Pending |
| Signed-out cold launch (iOS 26.5, disposable iPhone 17 Pro simulator) | Continuous handoff in light and dark modes | Recorded and inspected the corrected blue mark without a disc, through to Sign in in both appearances; no blank frame observed | Passed |
| Unsigned simulator build | No signing team needed | Xcode Debug build succeeded with `CODE_SIGNING_ALLOWED=NO` | Passed |
| Foreground resume | No replay | Same-process return from Settings reached Sign in without showing the mark | Passed |
| Physical device, Reduce Motion and pre–Liquid Glass runtime | Verify separately | Reduce Motion enabled on a simulator, but the system transition and app fade cannot be isolated visually; other scenarios not exercised | Pending |

## Risks, assumptions, and decisions

The first SwiftUI frame must match the system artwork in placement and color.
Compilation alone does not establish that the handoff is visually seamless or
that the app icon looks correct in each Home Screen appearance.

## Completion notes

The [work log](../../../odd/tasks/ios-icon-and-startup.md) tracks checks for this issue.
