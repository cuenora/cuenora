# iOS app icon and startup
Branch: `feat/ios-icon-and-startup`. Tracking: [#194](https://github.com/cuenora/cuenora/issues/194); no roadmap ID. Delivery: ask-on-risk, approximately 300 authored lines excluding Xcode normalization and generated artwork; Xcode 27.2 and disposable iOS simulator.

## Specs

- S1 — “creacion del icono de la app con el mecanismo moderno que es utilizando **Icon Composer** para crearlo correctamente y que se vea bien en liquid glas.” Ship editable Icon Composer artwork as the primary iOS icon, keeping iOS 15 compatibility and checking default, dark, clear, tinted, and legacy rendering per #194.
- S2 — “crear y añadir el splash screen animado”. Keep the system launch screen declarative and match the first SwiftUI frame. Run a brief transition without delaying a ready route; skip motion under Reduce Motion and avoid replay on foreground resume. Keep authentication behavior unchanged. Appearance correction: “El svg o sea la C del logo es la que tiene que ser de color azul, no el circulo”. Use Android’s blue foreground paths on a transparent canvas with no separate disc.
- S3 — “las modificaciones que ya hice en los dos documentos que no tienen commit.” Carry forward shared Xcode project/workspace changes, verify Finance metadata, preserve unsigned build and simulator tests, and keep personal signing values and Xcode user state out of version control.

## Tasks

- [ ] T1 — S1/S3 — inline; shared Xcode project integration, editable .icon authored and integrated; device Home Screen and legacy-runtime verification pending.
- [ ] T2 — S2/S3 — inline; launch artwork and Xcode integration implemented and checked; app-driven Reduce Motion behavior not isolated from system compositing.

## Log

- L1 — “$issue-creation Necesitamos planificar y crear un issue detallado que incluya la creacion del icono de la app con el mecanismo moderno que es utilizando **Icon Composer** para crearlo correctamente y que se vea bien en liquid glas. Y tambien crear y añadir el splash screen animado, que ya ios tambien lo soporta como android. ademas de las modificaciones que ya hice en los dos documentos que no tienen commit.”
- L2 — “Perfecto, ya aprové el issue, empecemos con su implementación”
- Baseline is `368ce6a`; this worktree already contains modified project metadata and an untracked shared workspace descriptor. Xcode 27.2 and iOS 26.5 simulator runtime are installed; legacy runtime evidence is pending. RDD is off. No publishing is authorized.
- T1: Prepared the existing brand mark as a layered-icon foreground SVG. Native Icon Composer access was denied by the runtime; no `.icon` has been produced and no Home Screen appearance checks have run. Continued T2 independently.
- T2: Plist launch contract probe failed on the missing named background before the change and passed after it. Xcode asset compilation and asset inspection confirmed the universal 96-point mark and both background appearances; repository validation and `git diff --check` passed. Native simulator checks are in progress.
- T2: Xcode's effective Swift flags match the baseline in Debug and Release. The app builds unsigned with its iOS 15 deployment target. The focused packaged-assets XCTest passed on iOS 26.5. Reviewed signed-out cold-start recordings on a separate disposable simulator in light and dark mode: the mark transitioned into Sign in without a blank frame. No physical device, legacy runtime, or system Reduce Motion verification.
- L3 — “Pero el logo debería de ser azúl y el fondo del mismo logo que todo el splash, fijate como lo tiene android, debe de ser parecido, para que no se vea el circulo que se ve ahora”
- T2 reopened for L3: Android's splash uses three blue paths on white with no disc; its white-on-blue launcher artwork is a separate resource. Keep the iOS launch mark transparent around the blue paths so both launch surfaces show the same background.
- T2 revision: the artwork probe rejected the previous blue disc and white paths. The current launch mark uses only three blue paths on transparent artwork in both appearances. Xcode compiled non-opaque images at 1×, 2× and 3× for both appearances. The system and SwiftUI still use the same named background and artwork.
- L4 — “El svg o sea la C del logo es la que tiene que ser de color azul, no el circulo”
- Confirmed L4: the branded foreground is three filled blue paths with a transparent canvas; the separate Icon Composer import SVG uses the same blue geometry.
- Final blue artwork: fresh native packaged-assets test and unsigned simulator build both succeeded. Inspected fresh light and dark cold-start recordings with the correctly signed simulator build: blue C, transparent surround, no disc or blank frame, then Sign in. Same-process resume on the initial artwork did not replay the mark. On a disposable simulator with the Reduce Motion preference enabled, startup reached Sign in; the system compositing fade does not by itself prove the app fade was skipped.
- Native regression: full scheme with initial artwork passed 39 tests (31 UI, 8 app-hosted; zero failures/skips). After the asset-only revision the focused app-hosted test, unsigned build, asset inspection, and light/dark visual checks passed. No source was committed or published; the feature remains open for the Icon Composer package and remaining evidence.
- L5 — “Creo que ya tienes permiso para usar Codex Computer Use y con ello usar Icon Composer”
- T1 resumed: created `Cuenora/AppIcon.icon` in Icon Composer, with the blue C as one editable foreground layer over system-light/system-dark fills, iOS only. Checked Dark and clear Mono previews, and the compiled default/legacy bitmap. Xcode compiled light, dark, and tintable variants; the unsigned app build sets `CFBundleIconName` to `AppIcon`. Native Home Screen variants and a pre–Liquid Glass runtime have not been verified.
- T1 verification: the focused startup packaged-assets XCTest passed again with the integrated app icon. Repository validation passed after adding the repository-required final newline to the Icon Composer JSON (contents otherwise unchanged). No commit or publication.
