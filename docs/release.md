## Halo 0.4.0 · Ribbon

Halo now ships for three desktop platforms. Windows and Linux are first-release previews. All five tabs run locally without a Mac.

| Download | Installation |
| --- | --- |
| Halo-macOS-universal.zip | macOS 14+ on Apple silicon or Intel. Extract and move Halo.app to Applications. Ad-hoc signed, without Apple notarization. |
| Halo-Windows-x64.zip | Extract the complete folder on Windows x64 and open Halo.exe. The executable is unsigned. |
| Halo-Linux-x64.tar.gz | Extract on a modern x64 Linux desktop with GTK 3 and start ./Halo-linux-x64/Halo as a regular user. A working Chromium sandbox is required. |

Check each archive against SHA256SUMS. On macOS and Windows, operating system policies may block unverified apps. A managed device may need administrator approval.

### First run

- On Windows and Linux use Ctrl+Alt+J to open Ask or Ctrl+Alt+U to choose a window. Add Shift to select an area. Esc collapses the panel. Hover or click the pill to reopen.
- On macOS use Control+Command+J and Control+Command+U. Accessibility and Screen Recording access may be required.
- Review each capture before sending. Installed AI clients can use cloud services. Provider API calls require your own key.
- Desktop clipboard history and the local HTTP API are opt-in on Windows and Linux. Enable only trusted extensions, which can execute commands and send information externally.

### Platform notes

Windows and Linux use a window picker, standard clipboard copy and native file managers. They do not include Apple Intelligence, AirDrop, Apple Shortcuts, automatic selection extraction or the macOS Vision OCR route. Grok CLI accepts text on these ports. Use Claude, Codex or an image-capable API model for visual questions. Desktop screen recordings are video-only and limited to two minutes. Wayland permissions, keyring availability, app shortcuts and hardware access depend on the desktop session. CI checks startup and routing. Camera, screen sharing, external providers and real hardware still need device testing.
