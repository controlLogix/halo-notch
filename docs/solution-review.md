# Halo integration review

## How the app works

A single Swift package builds a macOS menu bar app. AppKit owns the nonactivating panel,
global shortcuts, focus restoration and drag tracking. SwiftUI draws the selected screen.
The hardware cutout has a reserved central area. Each tab has a distinct accent and a
consistent selection outline so the active panel remains identifiable at a glance.

| Surface | Data and behavior | Remaining considerations |
| --- | --- | --- |
| Clipboard | Change detection skips known concealed types and excluded apps. Text and image history persist locally. Explain in Ask prepares a draft for review. | Filters cannot recognize all secrets. History files are readable by the user. Clear sensitive clips and review before sending. |
| Shelf | File references survive launches. The screenshot directory watcher updates Quick Look thumbnails. | Moving a source file can invalidate the saved reference. Large directories increase the work on each scan. |
| Ask | One in-memory request survives panel collapse. Stop cancels it. Each submission contains the current prompt and any visible attachment. | Cloud clients may retain their own history. Clearing the panel cannot recall a transmitted prompt. Copying an answer adds it to clipboard history. |
| Extensions | User-editable JSON provides HTTP, shell, URL, copy and notification actions and scheduled widgets. | Treat manifests like programs. Shell commands run as the user and receive clipboard and declared secret variables. Inspect them before enabling. |
| Loopback API | The listener uses 127.0.0.1. Health is public. Other routes check the bearer token and reject Origin headers. | Protect the token like a password. A caller can read history and run enabled extension actions. Disable the listener when unused. |

## Routing and compatibility

The new Ask screen is built into Halo. Bundled extensions are copied once, so changing the
Claude and Codex manifests alone would miss existing users or require overwriting their edits.
The separate screen provides the same choices on fresh installs and upgrades. The tradeoff
is that extension actions keep their original behavior and credentials. The loopback API
can open Ask but cannot submit its draft. The CLI helper's extension commands still call
the selected manifest directly.

| Installed client | Input and execution | Optional API | Default model |
| --- | --- | --- | --- |
| Claude Code | Print mode, stdin, customizations and built-in tools disabled, no session persistence | [Anthropic Messages](https://platform.claude.com/docs/en/api/messages/create) | `claude-sonnet-4-6` |
| Grok Build | Private prompt file, one turn, web search and subagents disabled | [xAI Chat Completions](https://docs.x.ai/developers/models) | `grok-4.3` |
| Codex | Stdin, ephemeral read-only execution with shell tool disabled, ignores user config and project rules | [OpenAI Chat Completions](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create) | `gpt-4.1-mini` |

The CLI route starts a fixed executable without a shell in a private temporary directory.
Halo removes the temporary files on return. Clients still have their own authentication,
configuration and permission models. A read-only client can still read files. Use a direct
API when the provider should receive just the typed request without a local coding agent.
The API route uses a separate Keychain entry per provider and rejects redirects. No retry
or automatic paid fallback occurs. Model availability depends on the account.

The extension template parser now expands tokens once. A prompt or clipboard value containing
literal template syntax no longer triggers another round of substitutions. Key replacement
updates an existing Keychain item in place so a failed update preserves the old item.

## Screen context

Ask reads a selection through Accessibility or requests one window by process and window ID using ScreenCaptureKit. A missing window produces an error. The separate area picker uses macOS screencapture with a 90-second timeout. The source app is checked against clipboard exclusions and accessible secure fields. These checks cannot identify every secret, hidden browser field or other app included in a manually drawn rectangle. Protected content may appear blank.

Captures stay out of clipboard and Shelf history. The area picker and Codex need a temporary file in a private directory, removed on normal completion or cancellation. Force quitting may leave temporary files. Claude receives a JPEG in a JSON message over stdin. Grok CLI and Apple Intelligence receive Vision text. API requests carry an inline image. A question can reuse the same attachment without rereading the source. Capture and submission are separate user gestures. Neither is exposed over loopback.

## Verification

Run `swift test` for isolated client fixtures, template substitution, provider requests and
responses, cancellation, timeouts and loopback parsing. Run `scripts/bundle.sh` to build
the signed app. Launch `build/Halo.app/Contents/MacOS/Halo --demo --open --tab ask` to
inspect the layout. Add `--demo-context` for a sample chart. Run `HALO_TEST_WINDOW=1 swift test` on a Mac with capture access to test one synthetic window through OCR. Demo Ask returns a sample response without contacting a provider.

The On device route uses the Apple Foundation Models framework independently of the CLI and provider accounts. System availability gates submission.

For release testing, check both a notched display and an external display. Verify that Esc
returns focus, closing and reopening preserves an in-flight request, a missing key produces
setup guidance, and failed requests never switch providers. Check paste after signing because
macOS can require a fresh Accessibility grant. Test live API models only on authorized accounts.
