## Halo 0.4.1 · Ribbon

This privacy update follows the Ribbon desktop launch. All five tabs run independently on Windows and Linux in preview. Halo is free and MIT licensed. External AI providers may charge for use.

- CLI and shell processes receive a filtered environment. The Mac API token copy control marks clipboard data concealed.
- **Upgrade note** — Review and re-enable custom extensions and Windows or Linux integrations. Changes to manifests require fresh approval. HTTP actions require HTTPS and reject redirects. Shell actions should use HALO_SECRET_ variables.
- Build your own [extension](https://github.com/controlLogix/halo-notch/blob/main/docs/extensions.md) or explore the [Ribbon design system](https://github.com/controlLogix/halo-notch/blob/main/docs/design/README.md).

| Download | Installation |
| --- | --- |
| Halo-macOS-universal.zip | macOS 14+ on Apple silicon or Intel. Extract and move Halo.app to Applications. Ad-hoc signed, without Apple notarization. |
| Halo-Windows-x64-Setup.exe | Run the unsigned per-user installer on Windows x64. Launch Halo from Start. Use Windows Settings → Apps to uninstall. |
| Halo-Windows-x64.zip | Extract the complete folder on Windows x64 and open Halo.exe. The executable is unsigned. |
| Halo-Linux-x64.tar.gz | Extract on a modern x64 Linux desktop with GTK 3 and start ./Halo-linux-x64/Halo as a regular user. A working Chromium sandbox is required. |

Check each download against SHA256SUMS or the separate .sha256 file beside the installer. On macOS and Windows, operating system policies may block unverified apps. A managed device may need administrator approval.

### First run

- On Windows and Linux use Ctrl+Alt+J to open Ask or Ctrl+Alt+U to choose a window. Add Shift to select an area. Esc collapses the panel. Hover or click the pill to reopen.
- On macOS use Control+Command+J and Control+Command+U. Accessibility and Screen Recording access may be required.
- Review each capture before sending. Installed AI clients can use cloud services. Provider API calls require your own key.
- Desktop clipboard history and the local HTTP API are opt-in on Windows and Linux. Enable only trusted extensions, which can execute commands and send information externally.

### Platform notes

Windows and Linux use a window picker, standard clipboard copy and native file managers. They do not include Apple Intelligence, AirDrop, Apple Shortcuts, automatic selection extraction or the macOS Vision OCR route. Grok CLI accepts text on these ports. Use Claude, Codex or an image-capable API model for visual questions. Desktop screen recordings are video-only and limited to two minutes. Wayland permissions, keyring availability, app shortcuts and hardware access depend on the desktop session. CI checks startup and routing. Camera, screen sharing, external providers and real hardware still need device testing.
