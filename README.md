# Halo

**A free, open-source notch utility for macOS.** Hover over the notch (or press a shortcut) and it opens
into a panel with your clipboard, recent captures, a file shelf, and Ask for Claude, Grok or Codex.
Extensions connect to Slack, Discord, Teams, Neon, GitHub
and any HTTP API or shell command you like.

A free alternative to paid notch apps such as NotchNook. No account, no subscription, no telemetry.
Halo stores history in `~/Library/Application Support/Halo`. AI clients and extensions can send data to their services.

![Ask in Halo](docs/screenshots/ask.png)

| Clipboard | Shelf | Extensions |
|---|---|---|
| ![Clipboard](docs/screenshots/clipboard.png) | ![Shelf](docs/screenshots/shelf.png) | ![Extensions](docs/screenshots/extensions.png) |

> Screenshots are taken with `Halo --demo`, which runs on sample data.

## Features

**Ask (⌃⌘J)**

Choose **Local CLI** to use an installed, signed-in Claude Code, Grok Build or Codex client.
Halo checks common installation folders and its PATH. Detection means it found an executable.
Sign in using Terminal first. A desktop app alone may not provide a command-line client.
Local clients can use cloud services, account quotas, and their own permissions.

Choose **API** for Anthropic, xAI or OpenAI. Save a key and model in **Settings → Ask**.
Keys live in Keychain separately from editable extensions. Provider billing applies.
Ask starts in Local CLI mode each launch and never changes routes on failure.

Type a question or append clipboard text explicitly. Right-click a text clip and choose
**Explain in Ask…** to prepare a draft. Review it, then press ⌘Return to send.
Closing the panel preserves the draft and reply in memory. A small progress indicator appears beside the notch until the answer is ready. Stop cancels an in-flight request,
and Clear removes the current draft and reply. Each send is independent.
See the [integration review](docs/solution-review.md) for coverage and limitations.

**Clipboard history**
- Text, links, images, files and colours, with search and filters (All, Pinned, Text, Links, Images, Files).
- Click, Return or ⌘1–9 pastes straight into the app you were using (needs Accessibility permission);
  ⇧Return pastes as plain text.
- Pin items, preview them, see which app they came from and how often you used them.
- Skips anything password managers mark as concealed or transient, and never records copies from
  Keychain Access, Passwords, 1Password, Bitwarden or Enpass. Add your own apps to the ignore list.
- Duplicates move to the top instead of piling up.

**Shelf, screenshots and recordings**
- Drag files onto the notch to park them, then drag them out to any app. The shelf survives restarts.
- New screenshots and screen recordings appear automatically, with a notch alert when one is saved.
- Capture an area or window, or open the system recorder, from the notch.
- Quick Look thumbnails, AirDrop, Share, Copy, Reveal and Move to Trash on every item.

**Extensions**
- An extension is one JSON file. Actions can call any HTTP API, run a shell command, open a URL,
  copy text or show a notch alert. Widgets refresh on a timer.
- Secrets (API keys, webhook URLs) live in the macOS Keychain, never in the files.
- Bundled: Claude (API, plus Claude Code headless), Codex CLI, Slack, Discord, Microsoft Teams,
  Neon and GitHub (`gh`). See [docs/extensions.md](docs/extensions.md) to write your own.

**Local API**
- An HTTP API on `127.0.0.1` lets scripts, Shortcuts, Claude Code hooks or Codex post notch alerts,
  read and set the clipboard, add files to the shelf, install extensions and run actions.
  See [docs/api.md](docs/api.md).
- Token protected, loopback only, and refuses browser requests.

**Design**
- Liquid Glass (`glassEffect`) on macOS 26 and later, frosted material on macOS 14–15.
- Grows out of the hardware notch; on Macs without a notch it sits as a small glass pill at the top.

## Install

Requires macOS 14 or later and Xcode 16+ (Swift 5.10+) to build.

```bash
git clone https://github.com/controlLogix/halo-notch.git
cd halo-notch
scripts/bundle.sh --install
```

This builds a release app, signs it ad hoc and installs it to `~/Applications/Halo.app`.
Turn on **Open at login** in Settings.

For pasting straight into apps, allow Halo in **System Settings › Privacy & Security › Accessibility**.

## Shortcuts

| Keys | Action |
|---|---|
| ⌃⌘V | Clipboard |
| ⌃⌘S | Shelf |
| ⌃⌘J | Ask |
| ⌃⌘E | Extensions |
| ↑ ↓ / Return / ⌘1–9 | Pick and paste a clipboard item |
| Esc | Close |

## Use it from Claude Code, Codex or a script

```bash
scripts/halo notify "Build finished" "All tests passed"
scripts/halo copy "text to put on the clipboard"
scripts/halo shelf ~/Downloads/report.pdf
scripts/halo open ask
# Existing extension action, uses the extension’s Anthropic API key
scripts/halo run claude ask "What is a Swift actor?"
```

For example, a Claude Code `Stop` hook that runs `halo notify "Claude Code" "Done"` shows an alert in
the notch whenever a session finishes.

## Build from source

```bash
swift build                  # debug build
scripts/bundle.sh            # release .app in build/
build/Halo.app/Contents/MacOS/Halo --demo --open --tab clipboard   # sample-data mode
```

Project layout:

```
Sources/Halo/
  App/                 entry point, menu bar item, demo mode (composition root)
  src/features/        app state, services and adapters, one folder per area:
    Notch/             the panel over the notch, hover and keyboard handling, shared state
    Clipboard/         clipboard capture, history, persistence
    Shelf/             dropped files, screenshot folder watcher, thumbnails
    Ask/               Claude, Grok and Codex through a local CLI or their APIs
    Extensions/        manifest format, loader, action runner (http, shell, open, copy, notify)
    API/               local HTTP API
    Support/           paths, preferences, hotkeys, Keychain, paste
  src/screens/         one SwiftUI screen per tab plus Settings; they talk to features
  src/components/      reusable views with no store access, by size:
    atoms/ molecules/ organisms/ templates/
Tests/HaloTests/       unit tests (`swift test`)
Extensions/    bundled extension manifests
```

## Contributing

Issues and pull requests are welcome. Good first areas: now-playing media controls, calendar and
battery widgets, more extensions, and an Xcode project for notarised releases.

## License

MIT. See [LICENSE](LICENSE).
