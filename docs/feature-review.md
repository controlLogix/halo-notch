# Notch utility comparison · 13 December 2026

Compared the [NotchNook product page](https://lo.cafe/notchnook/), [Pro changelog](https://lo.cafe/changelog/) and [Windows overview](https://lo.cafe/notchnook/windows/) with Halo 0.4.1 and the 0.5.0 implementation. This is a comparison of advertised workflows, not a hands-on certification of another app. The reference combines Classic, Pro and Windows features. Halo uses its own Ribbon design and platform APIs.

The table groups related capabilities. “Partial” means an important interaction, provider or platform remains missing. See [Today setup](today.md) for limits and permissions.

| Workflow | 0.4.1 | 0.5.0 coverage and gaps |
| --- | --- | --- |
| Music transport and source choice | Missing | System and Spotify on all three platforms, plus direct Apple Music on Mac. Requires an active compatible player. |
| Track details, artwork and lyrics | Missing | Partial. Track details for supported players, optional Spotify artwork and user-supplied timed LRC on Mac. No lyrics catalog or audio spectrum. |
| Combined calendars and day navigation | Missing | Mac system calendars with a week selector. Desktop browser authorization for Google and Microsoft, one day at a time. |
| Meet, Teams, Zoom, Webex join | Missing | User-clicked recognized HTTPS links. Corporate wrapper URLs may need the original invite. |
| Notes and tasks | Missing | Local editor and checklist across platforms. No cloud task sync. |
| Prompter | Missing | Partial. Manual scrolling speed on Mac. No voice following. |
| Timers and Pomodoro | Timer only | Focus and break rounds, pause and resume. |
| Agent progress and approval | Ask and notification hooks | Partial. Local per-session activity, progress and waiting status via hooks. Approval and replies stay with the client. No automatic account-limit collection. |
| Clipboard history | Present | Search, pins and local history. Desktop copy and paste behavior differs from Mac. |
| File tray, drag and AirDrop | Present | Shelf and drag on all platforms. AirDrop and Share on Mac. |
| Pocket and shake targets | Missing | Partial. Hover or drag to Shelf. No shake-open pocket. |
| File conversion | Missing | Partial. Mac images to PDF, JPEG or PNG and selectable PDF text to TXT. No MP4 conversion or video downloader. |
| Camera and shortcuts | Present | Camera preview and photos. Mac app menu commands and Shortcuts. |
| Live status | Ask, timers and captures | Partial. Meeting countdown, power and new Downloads files on Mac, plus agent notifications. No browser progress percentage or headset cards. |
| Displays, appearance and gestures | Automatic placement | Partial. Mac display selector, hover timing, pinning and glass. No simultaneous panels, full-screen rules, gesture editor or alternate lock-screen layouts. |
| Messaging and quick replies | Outbound extensions | Partial. Existing Slack, Discord and Teams actions. No WhatsApp inbox, voice messages or inline replies. |
| System controls | Custom actions | Partial. User-defined launchers. No per-app audio mixer, brightness overlay, Caps Lock indicator or AirPods switching. |
| Updates and localization | GitHub releases | No in-app updater, license manager or expanded translations. Halo does not require a product license key. |
