# Architecture decision record

Status: accepted, 2026-12-12. Brownfield: records the structure Halo already had, plus the
folder layout adopted with the design-pattern rules in `.bytedesk/design-patterns/`.

## Context
Halo is a single-user macOS menu bar app. It runs locally, has no server, and stores its data
in `~/Library/Application Support/Halo`. Outside effects: the pasteboard, the screenshot
folder, the Keychain, `screencapture`, extension HTTP calls and shell commands, local AI CLIs,
provider APIs, and a loopback HTTP API for scripts.

## Decision
- **One executable Swift package target** (`Halo`), tools 5.10 in Swift 5 mode, macOS 14+.
  Tests reach it with `@testable import Halo`.
- **Layout inside the target:** `App/` is the composition root; `src/features/<Area>/` holds
  state, services and adapters; `src/screens/` holds one SwiftUI screen per tab plus Settings;
  `src/components/{atoms,molecules,organisms,templates}/` holds reusable views that take inputs
  and never touch stores. Dependencies point screens → features + components, and components
  only downward.
- **State:** each area has one `ObservableObject` store reached through `shared`; SwiftUI
  screens observe it.

## Quick Actions and on-device processing

NotchState holds an ordered list of QuickAction values in local preferences and an in-memory focus deadline. Only explicit user gestures invoke the actions. The local API can select the Actions tab but cannot invoke a quick action or open the camera. The camera window owns one video-only capture session, serializes hardware operations and stops on shutter or close. Vision handles image text recognition. Ask uses a new Foundation Models session for each on-device prompt and never switches to a provider automatically.

## Alternatives considered
- Core library target plus a thin app target: a firmer boundary and tests without the app
  entry point, at the cost of `public` access control and more `Package.swift` work. Not worth
  it at about 3k lines; revisit if a second front end (CLI, widget extension) needs the core.
- Keeping `Views/` plus top-level feature folders: simpler, but conflicts with the component
  rule (DP011) and leaves the Ask code in a different layout from the rest.

## Constraints
- Liquid Glass only behind `#available(macOS 26, *)` with the material fallback.
- Secrets only in the Keychain; shell actions receive input through `HALO_*` env vars.
- Extensions installed over the API start disabled. The API accepts loopback only, needs the
  bearer token and refuses requests with an `Origin` header.
- Public repository: no personal data, captures only from `--demo`.

## Quality targets (not measured automatically yet)
- The panel opens within 150 ms of hovering the notch (hover timer: 120 ms).
- A copy appears in clipboard history within 1 s (the pasteboard is polled every 0.4 s).
- The local API answers within 200 ms for routes that don't run an extension action.

## Verification
`swift build`, `swift test`, `scripts/bundle.sh`, then
`build/Halo.app/Contents/MacOS/Halo --demo --open --tab <clipboard|shelf|ask|extensions|actions>`
for a visual check. `node .bytedesk/design-patterns/check.mjs check --root .` checks the
pattern registry and review records.

## Next slices
1. Unit tests for `HTTPRequest` parsing and clipboard dedupe.
2. Pass store actions into `ClipRow` and `ShelfTile` as closures so they can move into
   `components/` as organisms.
3. A timing probe for the three quality targets in demo mode.

## Ask attachments

AskSession owns one optional ScreenContext value. Hotkeys and AskView prepare it on demand through Accessibility, ScreenCaptureKit or the macOS area picker. The user reviews a selection or a JPEG before sending. The selected route determines whether Vision extracts text or Assistant sends image data. Keeping one attachment limits memory and avoids a persistent screen history. This also means users must recapture a changing game or page.

## Windows and Linux desktop decision · 0.4.0

The Swift app remains the native Mac implementation. The requested independent Windows and Linux apps share one Electron target under Desktop. This keeps the Swift system integrations intact and avoids two parallel UI rewrites. Costs include a larger runtime and two implementations of provider, extension and local API contracts. A remote client would depend on a running Mac. Replacing SwiftUI would lose native system integration.

The Electron main process owns the tray, file and clipboard access, permissions, AI calls and HTTP listener. A sandboxed local renderer uses a narrow preload bridge and text nodes for external content. The ports share Ribbon assets and extension manifests. OS integration and provider behavior differ as tracked in Desktop/README.md. Linux and Windows use OS-backed storage for encrypted keys. Local profile data and capture files require the normal protections of the signed-in user account.

The release workflow checks version consistency, packages each target on its host OS, runs startup checks and publishes archives with SHA-256 checksums only for matching version tags. Branch runs produce test artifacts.

## Today · 0.5.0

Today is a first-party tab. The Mac host keeps a shared EventKit store for week navigation and the optional next-meeting countdown. The media controller asks the selected running player for status while Today is open. Source selection is explicit. Calendar reads and media control are independent. LiveStatus owns the optional power timer and Downloads directory watcher. Conversion exports separate files from Shelf.

The Electron host owns OAuth and system media requests. The browser callback uses a short-lived loopback listener distinct from the local automation API. Calendar tokens and the Google desktop client secret go through OS-backed encryption. Only event display fields and validated meeting URLs cross the preload bridge. The renderer keeps the selected day and discards superseded responses. Hook updates enter the existing authenticated API and stay in memory on both targets. They never dispatch tool approvals or expose meeting details.

This favors existing macOS accounts over another sign-in. Desktop requires a provider application registration and work-tenant consent, but can run without a Mac. Neither calendar path requires Halo-operated servers. See the [setup and scope](today.md) for data handling and provider permissions.
