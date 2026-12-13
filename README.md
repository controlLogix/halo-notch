<p align="center">
  <img src="Resources/Brand/Ribbon.png" alt="Halo Ribbon icon" width="140">
</p>
<h1 align="center">Halo</h1>
<p align="center"><strong>Ask about your screen. Keep files close. Build your own shortcuts.</strong></p>
<p align="center">A free, open-source desktop panel for macOS, Windows and Linux.</p>
<p align="center">
  <a href="https://github.com/controlLogix/halo-notch/releases/latest"><img alt="Download the latest release" src="https://img.shields.io/github/v/release/controlLogix/halo-notch?label=Download&color=6957dd"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-48cfbb"></a>
  <a href="https://github.com/controlLogix/halo-notch/actions/workflows/release.yml"><img alt="Desktop release workflow" src="https://github.com/controlLogix/halo-notch/actions/workflows/release.yml/badge.svg?branch=main"></a>
</p>

**Halo is fully free.** Every Halo feature is included. No Halo account, subscription, paid tier, ads or telemetry. The [MIT license](LICENSE) lets you use it at work, change it, build products on it and redistribute your version. Optional AI providers and third-party services set their own prices.

[Download](#download) · [What's new](#whats-new) · [Build an extension](#build-your-own-extension) · [Design system](docs/design/README.md) · [Contribute](CONTRIBUTING.md) · [Security](SECURITY.md)

![Ask about a window in Halo. Preview a chart and ask what stands out.](docs/screenshots/screen-ask.png)

## Download

| Platform | Release | Open |
| --- | --- | --- |
| macOS 14+ · Apple silicon and Intel | [Universal ZIP](https://github.com/controlLogix/halo-notch/releases/latest/download/Halo-macOS-universal.zip) | Extract Halo.app and move it to Applications |
| Windows x64 · preview | [Setup EXE](https://github.com/controlLogix/halo-notch/releases/latest/download/Halo-Windows-x64-Setup.exe) · [Portable ZIP](https://github.com/controlLogix/halo-notch/releases/latest/download/Halo-Windows-x64.zip) | Run Setup for a per-user install, or extract the whole ZIP and launch Halo.exe |
| Linux x64 · preview | [Linux tar.gz](https://github.com/controlLogix/halo-notch/releases/latest/download/Halo-Linux-x64.tar.gz) | Extract and launch `./Halo-linux-x64/Halo` as a regular user |

[Release notes and checksums](https://github.com/controlLogix/halo-notch/releases/latest) · [Windows and Linux guide](Desktop/README.md) · [Build locally](#build-from-source)

The Mac build is ad-hoc signed and lacks Apple notarization. Windows builds are unsigned. Your OS or workplace policy may restrict installation. Linux needs a graphical session and a working Chromium sandbox.

## What's new

**0.5.0 · Today** brings your next meeting, current player, notes, tasks, focus rounds and agent updates into one tab. Press **⌃⌘T** on Mac or **Ctrl+Alt+T** on Windows and Linux. [Connect Spotify, Google Calendar and Microsoft 365](docs/today.md) · [Feature comparison and remaining gaps](docs/feature-review.md)

![Today with sample work and personal calendars](docs/screenshots/today.png)

- **0.4.1 · Privacy update.** Extension approvals follow the version of the file you reviewed. Halo limits the environment passed to local clients and shell commands. The Mac helper keeps its API token out of command arguments. [Read the review](docs/security-review.md).
- **0.4.0 · Three desktops.** Windows and Linux get standalone apps with all five tabs. Each release includes checksums and runs launch checks on all three systems.
- **Ribbon · Design system 2.0.** A glass H icon, a monochrome menu mark and an interactive guide. [See the original concepts](docs/design/identity-studies.png).
- **Screen context and quick actions.** Pick a window, crop a chart or game HUD, take a camera photo, and arrange your own buttons.

![Windows and Linux desktop panel with the Ask tab open](docs/screenshots/desktop.png)

## Why choose Halo?

**Go from a screen to a question in two steps.** On Mac, press **⌃⌘U** over a webpage, application or game. On Windows and Linux, press **Ctrl+Alt+U** and select a window. Review the preview, type a question, then send. Add Shift to choose an area. Keep the attachment for a second question without taking another screenshot.

**Use the tools you already have.** Connect a signed-in Claude, Grok or Codex CLI, supply a provider API key, or use Apple Intelligence on a supported Mac. Halo never switches to a paid route automatically. Installed clients may still use cloud services. [See the platform differences](docs/release.md).

**Make the panel yours.** A camera, file shelf, focused work timer, clipboard history and custom commands share the same surface. Add a webhook or a team workflow in JSON. Drive the panel from a build script through its authenticated local API.

### How Halo compares

| If you are considering | Where Halo has an advantage |
| --- | --- |
| [NotchNook Pro](https://lo.cafe/notchnook) for a notch workspace | Halo has no license fee or activation count. You can inspect the source, change the UI and ship your own build under MIT. |
| [Raycast Pro](https://www.raycast.com/pricing) for AI and productivity tools | Halo includes its screen-to-AI workflow and clipboard history without a Halo Pro plan. Connect your existing client or provider directly. |
| Manually saving screenshots and uploading them to chat | Capture, review, ask and reuse the same image in the panel. You choose when to send it. |

These comparisons focus on licensing and workflow. Halo has no measured speed or battery-life ranking. Choose based on the features you use.

## Build your own extension

Try [Meeting note](examples/meeting-note.json). It turns a decision into a follow-up template on your clipboard, entirely locally. No server or API key is required.

```json
{
  "id": "meeting-note",
  "name": "Meeting note",
  "actions": [{
    "id": "copy",
    "title": "Copy follow-up",
    "input": "What did you decide?",
    "run": { "type": "copy", "text": "Decision — {{input}}\nOwner — \nNext step — " }
  }]
}
```

1. Save the example as `meeting-note.json`. On macOS, use **Settings → Extensions → Open extensions folder** and drop it there. On Windows and Linux, choose **Extensions → Install JSON**.
2. Review and enable it. Choose **Copy follow-up**, enter a decision, run the action, then paste the result into your notes.
3. Change the template or add an action. Re-enable the changed manifest after reviewing it.

Explore [seven bundled integrations](Extensions), [the extension format](docs/extensions.md), [the local API](docs/api.md) and [the contribution guide](CONTRIBUTING.md). Extensions can run commands, send data or refresh widgets in the background. Only enable code you trust.

## Design system

![Ribbon live design guide showing the H logo, tab colors, type and control states](docs/design/guide.png)

[Design decisions and tokens](docs/design/README.md) · [Transparent app icon](Resources/Brand/Ribbon.png) · [Vector logo](Resources/Brand/Halo.svg) · [Shared SwiftUI definitions](Sources/Halo/src/components/atoms/HaloDesign/HaloDesign.swift)

On a Mac, run `build/Halo.app/Contents/MacOS/Halo --design` to inspect live components and try different accents and states with sample data.

## Native macOS tour

Hover over the notch to open the panel. Macs without a notch get a small pill at the top of the display.

| Clipboard | Shelf | Extensions |
|---|---|---|
| ![Clipboard](docs/screenshots/clipboard.png) | ![Shelf](docs/screenshots/shelf.png) | ![Extensions](docs/screenshots/extensions.png) |

**Quick Actions (⌃⌘K)**

![Actions in Halo](docs/screenshots/actions.png)

Open **Settings → Actions → Add action**. Pick an action, choose its title and symbol, then save.
Use the arrows to move your two favorites into the toolbar. [See the editor](docs/screenshots/editor.png).

- **Camera** opens a live preview after permission. Use Space or Take Photo, then Retake or Save Photo. Closing the window discards any unsaved image. Halo never requests microphone access.
- Open an app, file, folder, website or registered app link. Only add trusted links. Action definitions live in local preferences, so keep credentials out of them.
- **Run shortcut** lists saved Apple Shortcuts. To use a system or app action exposed through Shortcuts, create a shortcut there and select it in Halo.
- **App menu command** uses Accessibility to browse a running app’s menus. Choose a unique command and keep that app running. Dynamic, hidden or ambiguous items may be unavailable. Clicking the button executes the saved command in that app’s current window.
- The toolbar’s pin keeps the panel open until you unpin it or press Escape. Focus starts a 5, 15, 25 or 50 minute countdown. Pause or end it from the same menu. Closing the panel keeps time visible by the notch.

**Ask about your screen**

Press **⌃⌘U** in a browser, app or game. Halo uses selected text when the app shares it through Accessibility. Otherwise it previews a single screenshot of the front window. To focus on a chart or game HUD, press **⌃⇧⌘U** and drag over it. Esc cancels area selection. Ask also has a menu for text only, window or area.

![Ask with a sample window](docs/screenshots/screen-ask.png)

Click the preview to zoom. Edit the summary prompt or type your question, then press **⌘Return**. The attachment stays available for more questions until you remove, replace or clear it. Each question stands alone. Halo captures a single frame on demand and does not scroll the page or record gameplay.

Claude Code and Codex receive the image. Grok CLI and Apple Intelligence get only text recognized on this Mac. For API use choose a model with image support. Screen captures require Screen & System Audio Recording access in System Settings → Privacy & Security. Check the preview for sensitive material, especially when selecting an area across windows.

**Ask (⌃⌘J)**

Choose **Local** to use an installed, signed-in Claude Code, Grok Build or Codex client.
Halo checks common installation folders and its PATH. Detection means it found an executable.
Sign in using Terminal first. A desktop app alone may not provide a command-line client.
Local clients can use cloud services, account quotas, and their own permissions.

Choose **On device** on macOS 26 or later to use the [Apple Intelligence text model](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) when available.
Summarize, Explain and Rewrite prepare editable drafts without submitting them.

Choose **API** for Anthropic, xAI or OpenAI. Save a key and model in **Settings → Ask**.
Keys live in Keychain separately from editable extensions. Provider billing applies.
Ask starts in Local mode each launch and never changes routes on failure.

Type a question or append clipboard text explicitly. Right-click a text clip and choose
**Explain in Ask…** to prepare a draft. Review it, then press ⌘Return to send.
Closing the panel preserves the draft and reply in memory. A small progress indicator appears beside the notch until the answer is ready. Stop cancels an in-flight request,
and Clear removes the current draft and reply. Each send is independent.
See the [integration review](docs/solution-review.md) for coverage and limitations.

**Clipboard history**
- Copy text from an image using on-device recognition or send a text draft to Ask for review.
- Text, links, images, files and colours, with search and filters (All, Pinned, Text, Links, Images, Files).
- Click, Return or ⌘1–9 pastes straight into the app you were using (needs Accessibility permission);
  ⇧Return pastes as plain text.
- Pin items, preview them, see which app they came from and how often you used them.
- Checks for known concealed and transient markers and excludes recognized copies from
  Keychain Access, Passwords, 1Password, Bitwarden or Enpass. Add your own apps to the ignore list.
- Duplicates move to the top instead of piling up.

**Shelf, screenshots and recordings**
- Click Add Files to browse. Right-click a capture to keep it on the shelf or copy text from an image.
- Drag files onto the notch to park them, then drag them out to any app. The shelf survives restarts.
- New screenshots and screen recordings appear automatically, with a notch alert when one is saved.
- Capture an area or window, or open the system recorder, from the notch.
- Quick Look thumbnails, AirDrop, Share, Copy, Reveal and Move to Trash on every item.

**Extensions**
- Search with ⌘F, switch using ↑ and ↓, and retry failed actions. Review the active action before using ⌘Return with a draft.
- An extension is one JSON file. Actions can call any HTTPS API, run a shell command, open a URL,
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

## Install from source on macOS

Requires macOS 14 or later and Xcode 26 or later to build.

```bash
git clone https://github.com/controlLogix/halo-notch.git
cd halo-notch
scripts/bundle.sh --install
```

This builds a release app, signs it ad hoc and installs it to `~/Applications/Halo.app`.
Turn on **Open at login** in Settings.

For pasting straight into apps, allow Halo in **System Settings › Privacy & Security › Accessibility**.

## macOS shortcuts

| Keys | Action |
|---|---|
| ⌃⌘T | Today |
| ⌃⌘V | Clipboard |
| ⌃⌘S | Shelf |
| ⌃⌘J | Ask |
| ⌃⌘U | Ask about selection or window |
| ⌃⇧⌘U | Ask about an area |
| ⌃⌘E | Extensions |
| ⌃⌘K | Quick Actions |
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

For Windows and Linux, install Node 24 and run the following from a clone.

```sh
cd Desktop
npm ci --ignore-scripts
npm test
npm run package
```

For macOS, use Xcode 26 or later.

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
    Actions/           camera, menu commands, Shortcuts and launch targets
    Ask/               on-device model, signed-in AI clients and provider APIs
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

[Start here](CONTRIBUTING.md) for local development, tests, release checks and ways to extend Halo. Bring an extension, a design improvement or a reproducible issue. Use [private reporting](SECURITY.md) for sensitive findings.

## License

[MIT](LICENSE) · Free for personal and commercial use. Retain the copyright and license notice when redistributing Halo.
