# Today in Halo

Open Today with **Control + Command + T** on Mac or **Ctrl + Alt + T** on Windows and Linux. The screenshots use fixtures. Halo never connects calendar accounts from an AI client's saved credentials.

![Today on macOS](screenshots/today.png)

## Calendars on Mac

1. In **Today → Sources → Add Google, Exchange or CalDAV**, add the accounts you use. For a Microsoft 365 work account choose Microsoft Exchange. Enable Calendars for each account. Check that its events appear in Apple Calendar. [Apple's account guide](https://support.apple.com/guide/calendar/add-calendars-and-calendar-accounts-icl4308d6701/mac) explains which accounts can sync.
2. Click **Connect calendars**. Reading events through [EventKit](https://developer.apple.com/documentation/eventkit/ekeventstore/requestfullaccesstoevents%28completion%3A%29) requires the macOS full-access prompt. Halo only reads. It never creates, edits or deletes events. A company policy blocking Apple Calendar also blocks this route.
3. Select the calendars to include in **Sources**. The combined list shows active and upcoming events today, and the full selected day on other dates. Join opens the detected HTTPS link for Teams, Meet, Zoom or Webex. Check the organizer before joining.
4. Optionally enable the 30-minute countdown in Sources. It shows minutes until the next timed event, without the event title. The focus timer and ongoing Ask requests take priority. Disconnect stops calendar reads. To revoke the OS permission as well, use System Settings → Privacy & Security → Calendars.

## Calendars on Windows and Linux

![Today on Windows and Linux](screenshots/desktop-today.png)

Choose **Calendars**, give the source a label such as Work, and connect through your browser. Add each account separately. A blank calendar ID selects the default calendar. To add a second calendar from one account, repeat with its provider calendar ID. Show or hide individual sources. The list refreshes on opening, when changing days, on request and every five minutes while visible.

Halo ships without OAuth application credentials. Your organization or a developer must first register a desktop application. Never enter a password, access token or web application secret in these fields.

- **Microsoft 365** — Use an Entra public desktop client supporting multitenant accounts, delegated Microsoft Graph Calendars.Read, offline access and the loopback redirect http://127.0.0.1/ with a dynamic port. Use the Application (client) ID. Microsoft may require an app manifest edit for the HTTP loopback IP. Your tenant can require administrator approval. See [redirect URI guidance](https://learn.microsoft.com/en-us/entra/identity-platform/reply-url) and [calendarView](https://learn.microsoft.com/en-us/graph/api/calendar-list-calendarview?view=graph-rest-1.0).
- **Google Calendar** — Enable Calendar API in a Google Cloud project, configure the consent screen and create a **Desktop app** OAuth client. Supply the desktop client ID and the desktop client secret if required by the registration. The browser requests read-only event access. See [desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app) and [Calendar scopes](https://developers.google.com/workspace/calendar/api/auth).

Sign-in uses the system browser, a random loopback port, OAuth state and PKCE. The callback expires after three minutes. Refresh credentials are encrypted using OS-backed storage. Linux requires a supported unlocked keyring. Disconnect removes the saved local credential. Revoke server-side grants separately in your provider's account settings. The agenda reads up to five pages of 250 events per source per selected day. Halo keeps account labels, client IDs, calendar IDs and visibility in the local profile. It does not persist calendar event bodies or send calendar data to Ask.

## Media

Halo controls an existing player. It does not host audio, sign into Spotify, download tracks or start a new stream automatically.

- **Mac** — Use the output icon to choose System, Spotify or Apple Music. System forwards media keys to the active session and may need Accessibility permission. For title, artist, timeline and targeted controls, launch Spotify or Music and choose that player. Grant Automation permission if prompted. Spotify covers are opt-in and contact the Spotify image host. Choose **Load synced lyrics** to attach your own UTF-8 LRC file under 512 KB to the current track. Timed lines live in memory and clear on a track change.
- **Windows** — System uses the current Windows media session. Spotify selects the Spotify session. Players must publish Windows media controls.
- **Linux** — Install playerctl and start an MPRIS-compatible player. Choose System or Spotify. Title, artist and controls depend on the session.

## Notes, focus and files

Notes and tasks persist locally as ordinary profile data. Keep credentials out of these fields. The Mac prompter scrolls a note at a configurable speed. Pomodoro runs four 25-minute focus sessions with three five-minute breaks. Use the timer to pause, resume or stop. Closing the app clears the running timer.

On Mac, choose a display and opt in to power or Downloads folder alerts in General settings. Shelf → Latest download reveals a newly detected file. Right-click an image on Shelf to export a PNG, JPEG or PDF copy. PDFs with selectable text can be exported as TXT. Conversion uses the first image frame. Keep the original for metadata and animation.

## Agent status

Enable the local API, then use [agent-hook.py](../scripts/agent-hook.py) as a local command hook. The helper accepts JSON on stdin and uses the hook event name and a hashed session ID. It sends no prompt, reply, command, transcript or tool arguments. Use Python 3 and an absolute path to the helper. For example, configure a [Claude Code command hook](https://code.claude.com/docs/en/hooks) for UserPromptSubmit, PermissionRequest, Stop or SessionEnd with this command.

```sh
python3 /path/to/halo-notch/scripts/agent-hook.py "Claude Code"
```

For a client with explicit start or finish callbacks, pass the desired state, such as `python3 /path/to/halo-notch/scripts/agent-hook.py Codex done`. The API accepts working, waiting, done and failed. Set HALO_PORT or HALO_DATA_DIR when using a different port or data directory. Twelve recent sessions stay in memory. The Agents panel reports requests that need attention. Review and authorize actions in the originating client.
