# Halo — agent instructions

Native macOS notch utility. Swift Package (no Xcode project), SwiftUI views inside an AppKit
`NSPanel`. Public repo: `controlLogix/halo-notch` (MIT). Read `HANDOVER.md` for state and next steps.

## Build and run
- `swift build` — debug build (fast compile check).
- `scripts/bundle.sh` — release `build/Halo.app`, ad-hoc signed. `--install` copies it to
  `~/Applications` and relaunches.
- `build/Halo.app/Contents/MacOS/Halo --demo --open --tab clipboard|shelf|ask|extensions|actions` — sample data in a
  temp folder, neutral backdrop, API on port 48621. Use it for screenshots and UI checks; it never
  touches the real history.
- Toolchain on the dev Mac: Swift 6.4 / Xcode 27.2, macOS 27. Package uses tools 5.10 (Swift 5 mode)
  to avoid strict-concurrency churn; keep it that way unless migrating deliberately.

## Verifying UI changes
- Screenshot the notch area: `screencapture -x -R 454,0,820,440 out.png` (points, not pixels; the
  panel is 780x428 pt centred at the top of a 1728-pt-wide screen).
- Drive the app through the local API (`scripts/halo open shelf`) instead of clicking.
- Never put captures of the real screen in the repo — they include personal windows. Only `--demo`
  captures go in `docs/screenshots/`.

## Rules
- Public repo: no personal data, client names, tokens or local paths in code, docs or screenshots.
  Commits use the GitHub no-reply email (set in this repo's git config).
- Secrets go in the Keychain via `Keychain` (service `app.halo.secrets`), never in manifests or defaults.
- Shell actions get input through env vars (`HALO_INPUT`…), never by string-templating into commands.
- Extensions installed over the API start disabled. Keep that.
- Liquid Glass only behind `#available(macOS 26, *)`, with the material fallback (`haloGlass` helper).
- SourceKit shows "Cannot find X in scope" across files in this package; ignore it, trust `swift build`.

<!-- design-patterns-context:start -->
## Enterprise design pattern rules

Follow `.claude/rules/design-patterns.md`. Read `.context/design-patterns.md` and `.context/design-patterns-diagrams.md` before pattern or architecture work. Update the registry and diagrams in the same change as affected code or documentation.
<!-- design-patterns-context:end -->
