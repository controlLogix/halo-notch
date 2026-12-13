# Halo for Windows and Linux

![Halo desktop Ask panel](../docs/screenshots/desktop.png)

Run from Desktop with Node 24 and npm. Use `npm ci --ignore-scripts`, `npm test`, then `npm start`. The Electron runtime is downloaded on first launch. Use `npm run package` on the target OS to build under build/desktop. The release workflow runs each packaged executable with `--smoke` and a temporary profile. Smoke mode skips the tray, global shortcuts, API, clipboard polling, credentials and captures.

## Shortcuts and controls

See [Today](../docs/today.md) for media controls, multi-account calendars and hook setup.

Use Ctrl+Alt with T for Today, V for Clipboard, S for Shelf, J for Ask, K for Actions and E for Extensions. U picks a window. Shift+U picks a display for cropping. Ctrl+Enter submits a draft. Shortcuts already taken by another app are listed in Settings. Esc collapses the window. Click the tray icon or hover over the pill to expand. Settings → Quit Halo stops the app.

- Enable Clipboard history only when wanted. The app polls text and images, checks common concealed formats and stores up to 100 items or 24 million characters including pinned entries. App-specific exclusion is unavailable. History is ordinary local data. Remove sensitive entries individually. Clear keeps pinned entries.
- Drop files on the panel to keep references in Shelf. Watch captures adds new media from a chosen folder. Move files using the native file manager. Stopping the watcher leaves existing references in place.
- In Ask choose a signed-in CLI on PATH or configure an API key and model under Settings. Each send is independent. Inspect the attached image before sending. The current attachment remains until cleared. Native clients may contact their services. Grok CLI accepts text only.
- Edit Actions to add applications, folders, files, links and built-ins. Camera opens only on request. Captures and recordings prompt for a save destination.
- Extensions use the shared manifests and start disabled. Review commands, HTTP destinations and automatic widgets before enabling. Windows uses PowerShell and Linux uses /bin/sh. Some bundled shell commands assume POSIX tools or require additional clients. Use platform-specific manifests where necessary.
- Settings → Data folder opens the local profile. API keys are encrypted using Electron safeStorage. Linux requires a usable system keyring. Files and links added as actions remain readable in workspace.json. The optional [API](../docs/api.md) binds to 127.0.0.1 on port 48620. Its api-token file lives in the profile. Desktop returns shelf paths, redacts image content from API history and does not expose capture or camera commands.

See the [release notes](../docs/release.md) for platform differences and prerequisites. Use a supported desktop session with screen-sharing portals on Wayland. Linux policies that prevent sandboxed applications from starting need distribution-specific packaging or administrator support.

## Windows installer

Choose [Halo-Windows-x64-Setup.exe](https://github.com/controlLogix/halo-notch/releases/latest/download/Halo-Windows-x64-Setup.exe) for a single download. The installer includes the Electron runtime. It installs for your account under `%LOCALAPPDATA%\Programs\Halo` and adds a Start menu entry. Quit Halo before updating. Uninstall through Windows Settings → Apps. Your user profile is kept separately. The installer is unsigned.

To build on Windows x64, install Inno Setup 6, run `npm run package` from Desktop, then run `./scripts/windows-installer.ps1` in PowerShell from the repository root. CI tests a silent install, checks all packaged files by SHA-256, launches the installed app in smoke mode and uninstalls it.
