# Handover — Halo (notch app)

State as of 2026-12-12. Start a new Claude Code session with `~/GitHub/halo-notch` as the project folder;
`CLAUDE.md` there carries the working rules.

## Version 0.2.0 update

The current [README](README.md) covers all five tabs, Quick Actions, the camera, timer, on-device recognition and Ask. Use `--demo --action-settings` to inspect the editor. The earlier notes below describe the original build. Hardware camera capture and permissions still need an interactive check.

## What exists
- **Repo:** `~/GitHub/halo-notch` locally, public at `github.com/controlLogix/halo-notch` (MIT).
- **Installed:** `~/Applications/Halo.app` (ad-hoc signed, menu bar icon, no Dock icon). Data in
  `~/Library/Application Support/Halo/` (clipboard.json, ClipboardImages/, shelf.json, Extensions/,
  api-token).
- **Working and checked:**
  - Notch panel: hover to open (120 ms), click outside / Esc / mouse-leave to close, drag files onto
    the notch to open the shelf. Liquid Glass on macOS 26+.
  - Clipboard history: text, link, image, file, colour; search, filter chips, pin, delete, preview,
    ⌘1–9, arrows + Return, ⇧Return plain text, paste into the previous app (needs Accessibility).
    Concealed/transient pasteboard types and password-manager apps are skipped.
  - Shelf: dropped files persist; screenshot folder watched (reads `com.apple.screencapture location`,
    here `~/Pictures/Screenshots`), alert on new capture, Quick Look thumbnails, drag out, AirDrop,
    Share, Trash. Capture Area / Window via `screencapture`, Record opens Screenshot.app.
  - Extensions: JSON manifests (http, shell, open, copy, notify), widgets, Keychain secrets, folder
    watcher. Bundled: Claude, Codex, Slack, Discord, Teams, Neon, GitHub.
  - Local API on 127.0.0.1:48620, bearer token, browser-origin requests refused. `scripts/halo` CLI.
  - Settings window: general, clipboard, extensions (enable, secrets), API.
- **Tested this session:** API health/auth/notify/clipboard/extensions, Codex shell action, Origin
  refusal (403), CLI with quotes, demo-mode screenshots of all three tabs, filter-row layout fix.

## Not verified yet (do these first)
1. Paste-into-app path end to end (grant Accessibility to `~/Applications/Halo.app`, then click an
   item while TextEdit is frontmost). Ad-hoc re-signing on each rebuild can reset the Accessibility
   grant; a stable Developer ID signature fixes that.
2. Ask Claude / Explain clipboard with a real API key (request uses model `claude-opus-5-5`,
   `anthropic-version: 2026-10-21`, server-side fallbacks, effort low, result path
   `content[type=text].text`).
3. Slack, Discord, Teams webhooks and Neon with real secrets.
4. Open at login (`SMAppService.mainApp`) from `~/Applications`.
5. External display without a notch (glass pill fallback) and display changes while open.
6. Drag a file from Finder onto the closed notch (drag detection uses the drag pasteboard change count).

## Known gaps and ideas, in a sensible order
1. **Now playing** (track, artwork, play/pause). macOS restricted the private MediaRemote framework;
   options are AppleScript for Music/Spotify, or the `mediaremote-adapter` workaround. Pick one.
2. **Widgets in the closed notch** (live activities): battery/charging, timer, calendar next event
   with a Join button (EventKit), Focus state.
3. **Notarised releases**: Developer ID signing, notarisation, GitHub Releases, Sparkle updates,
   Homebrew cask. Needs an Apple Developer account.
4. **Inbound messaging** (unread Slack/Teams/Discord): needs OAuth apps per service; the current
   extensions only post through webhooks and open the apps.
5. Settings UI for shortcuts (currently fixed: ⌃⌘V / ⌃⌘S / ⌃⌘E) and a visual extension editor.
6. Clipboard: rich text and HTML preservation, OCR text from images (Vision), snippets.
7. Tests: unit tests for `ActionRunner.extract`, `HTTPRequest` parsing and clipboard dedupe.

## Gotchas
- `screencapture -R` takes points. The panel sits at x 474–1254, y 0–428 pt on the built-in display.
- Two instances can run (real + `--demo`); demo uses port 48621 and a temp folder.
- The panel ignores mouse events whenever it's closed and the pointer isn't on the notch, so it
  never blocks the menu bar.
- `Pref.registerDefaults()` holds the defaults; UserDefaults domain is `app.halo.notch`.
