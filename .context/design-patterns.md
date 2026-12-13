# Design pattern context

This registry records how, where, and why approved Dofactory and Enterprise Integration Patterns are used in this repository. Keep historical entries and transition their status rather than deleting them.

<!-- design-patterns-registry:v1 -->
```json
{
  "schemaVersion": "1.0.0",
  "lastReviewed": "2026-12-13",
  "entries": [
    {
      "id": "HALO-OBS-001",
      "pattern": "Observer",
      "catalog": "dofactory",
      "source": "https://www.dofactory.com/net/observer-design-pattern",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "Each store is an ObservableObject with @Published state; SwiftUI screens subscribe with @ObservedObject or @EnvironmentObject and redraw on change. CameraCapture publishes permission errors, readiness and photo data to CameraScreen. The desktop workspace signals the renderer to reload local presentation data. A refresh requires an IPC round trip. Agenda and MediaPanel publish display state to TodayView.",
      "why": "Keeps screens free of manual refresh code; the clipboard poller, folder watchers and API all change state the same way.",
      "tradeoffs": "Any @Published change redraws every observing screen; fine at this size, but large histories need care (lazy stacks are used).",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Clipboard/ClipboardStore.swift",
          "symbol": "ClipboardStore"
        },
        {
          "path": "Sources/Halo/src/features/Notch/NotchController.swift",
          "symbol": "NotchState"
        },
        {
          "path": "Sources/Halo/src/features/Ask/Assistant.swift",
          "symbol": "AskSession"
        },
        {
          "path": "Sources/Halo/src/features/Actions/CameraCapture.swift",
          "symbol": "CameraCapture"
        },
        {
          "path": "Desktop/src/features/workspace.cjs",
          "symbol": "refresh"
        },
        {
          "path": "Sources/Halo/src/features/Today/Agenda.swift",
          "symbol": "Agenda"
        },
        {
          "path": "Sources/Halo/src/features/Today/Media.swift",
          "symbol": "MediaPanel"
        }
      ],
      "verificationEvidence": [
        "Sources/Halo/src/screens/ClipboardView.swift",
        "Tests/HaloTests/AssistantTests.swift",
        "docs/architecture.md",
        "Desktop/README.md",
        "docs/today.md"
      ]
    },
    {
      "id": "HALO-SGL-001",
      "pattern": "Singleton",
      "catalog": "dofactory",
      "source": "https://www.dofactory.com/net/singleton-design-pattern",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "Stores and controllers expose one process-wide instance through `static let shared`. The system calendar and player controllers have one identity across tab changes.",
      "why": "One menu bar process owns one pasteboard, one panel, one listener; screens, the API and hotkeys all reach the same state.",
      "tradeoffs": "Hidden coupling and harder isolation in tests; screens reaching `.shared` is why ClipRow and ShelfTile stay in screens/ for now (see docs/architecture.md next slices).",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Clipboard/ClipboardStore.swift",
          "symbol": "ClipboardStore.shared"
        },
        {
          "path": "Sources/Halo/src/features/Notch/NotchController.swift",
          "symbol": "NotchController.shared"
        },
        {
          "path": "Sources/Halo/src/features/Extensions/Extensions.swift",
          "symbol": "ExtensionManager.shared"
        },
        {
          "path": "Sources/Halo/src/features/API/LocalAPIServer.swift",
          "symbol": "LocalAPIServer.shared"
        },
        {
          "path": "Sources/Halo/src/screens/CameraWindow.swift",
          "symbol": "CameraWindow.owner"
        },
        {
          "path": "Sources/Halo/src/features/Today/Agenda.swift",
          "symbol": "Agenda.shared"
        },
        {
          "path": "Sources/Halo/src/features/Today/Media.swift",
          "symbol": "MediaPanel.shared"
        },
        {
          "path": "Sources/Halo/src/features/Today/LiveStatus.swift",
          "symbol": "LiveStatus.shared"
        }
      ],
      "verificationEvidence": [
        "Sources/Halo/App/HaloApp.swift",
        "docs/architecture.md",
        "docs/today.md"
      ]
    },
    {
      "id": "HALO-CMD-001",
      "pattern": "Command",
      "catalog": "dofactory",
      "source": "https://www.dofactory.com/net/command-design-pattern",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "Extension actions are JSON command objects (ExtAction with a RunSpec); ActionRunner executes them by type (http, shell, open, copy, notify) with input, clipboard and secrets substituted once. QuickAction stores an ordered, editable command list and dispatches explicit clicks to native macOS features. Windows and Linux dispatch shared manifests through the desktop workspace. Custom manifest approval is tied to a revision digest. Shell syntax varies by OS.",
      "why": "Lets users add actions without code and lets the UI, hotkeys and the API run the same action.",
      "tradeoffs": "Manifests are programs: shell actions run as the user, so API-installed extensions start disabled and secrets stay in the Keychain. Unlike fixed buttons, saved paths and menu titles can go stale. Only unique menu commands can run.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Extensions/Extensions.swift",
          "symbol": "ExtAction"
        },
        {
          "path": "Sources/Halo/src/features/Extensions/Extensions.swift",
          "symbol": "ActionRunner.run"
        },
        {
          "path": "Sources/Halo/src/features/Actions/QuickAction.swift",
          "symbol": "QuickAction.run"
        },
        {
          "path": "Desktop/src/features/workspace.cjs",
          "symbol": "run"
        }
      ],
      "verificationEvidence": [
        "Tests/HaloTests/AssistantTests.swift",
        "Extensions/claude.json",
        "docs/architecture.md",
        "Tests/HaloTests/WorkspaceTests.swift",
        "Desktop/README.md"
      ]
    },
    {
      "id": "HALO-STR-001",
      "pattern": "Strategy",
      "catalog": "dofactory",
      "source": "https://www.dofactory.com/net/strategy-design-pattern",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "The Assistant enum (claude, grok, codex) supplies the provider-specific executable lookup, local CLI invocation and API request; AskSession picks one at run time. AskSession also allows explicit on-device generation with Foundation Models. ScreenContext prepares a reviewed attachment as text or JPEG for that route. The desktop client chooses a CLI or HTTP provider explicitly. Grok CLI images require a different route. Desktop calendar providers share PKCE and normalize Google events and Microsoft calendarView. Mac chooses the system or a running player.",
      "why": "One screen can offer provider clients, their APIs and an independent on-device route without silent fallback.",
      "tradeoffs": "Adding a provider means touching every switch in the enum; acceptable for three, reconsider at many. OCR routes lose visual layout.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Ask/Assistant.swift",
          "symbol": "Assistant"
        },
        {
          "path": "Sources/Halo/src/features/Ask/Assistant.swift",
          "symbol": "AskSession.submit"
        },
        {
          "path": "Sources/Halo/src/features/Ask/ScreenContext.swift",
          "symbol": "ScreenContext.prepare"
        },
        {
          "path": "Desktop/src/features/clients.cjs",
          "symbol": "ask"
        },
        {
          "path": "Desktop/src/features/calendar.cjs",
          "symbol": "events"
        },
        {
          "path": "Sources/Halo/src/features/Today/Media.swift",
          "symbol": "Player"
        }
      ],
      "verificationEvidence": [
        "Tests/HaloTests/ScreenContextTests.swift",
        "Tests/HaloTests/AssistantTests.swift",
        "Desktop/README.md",
        "docs/today.md"
      ]
    },
    {
      "id": "HALO-FAC-001",
      "pattern": "Facade",
      "catalog": "dofactory",
      "source": "https://www.dofactory.com/net/facade-design-pattern",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "Keychain wraps the Security framework's SecItem calls behind get/set for the app.halo.secrets service. Windows and Linux read encrypted provider keys through Electron safeStorage. Missing system keyrings block credential storage.",
      "why": "Callers never build SecItem dictionaries; all secrets go through one place.",
      "tradeoffs": "Only generic-password items are supported, which is all Halo needs.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Support/Support.swift",
          "symbol": "Keychain"
        },
        {
          "path": "Desktop/src/features/workspace.cjs",
          "symbol": "key"
        }
      ],
      "verificationEvidence": [
        "Sources/Halo/src/features/Extensions/Extensions.swift",
        "Desktop/README.md"
      ]
    },
    {
      "id": "HALO-PCN-001",
      "pattern": "Polling Consumer",
      "catalog": "eip",
      "source": "https://www.enterpriseintegrationpatterns.com/patterns/messaging/PollingConsumer.html",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "ClipboardStore polls NSPasteboard.changeCount every 0.4 s and imports new items. Desktop polls the clipboard when enabled. Selection and privacy metadata vary by OS. Today refreshes media metadata and optional power state periodically.",
      "why": "macOS has no pasteboard change notification.",
      "tradeoffs": "Constant small wakeups; worst-case 0.4 s latency, inside the 1 s target.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Clipboard/ClipboardStore.swift",
          "symbol": "ClipboardStore.poll"
        },
        {
          "path": "Desktop/src/features/workspace.cjs",
          "symbol": "sample"
        },
        {
          "path": "Sources/Halo/src/features/Today/LiveStatus.swift",
          "symbol": "checkBattery"
        },
        {
          "path": "Desktop/src/screens/today.js",
          "symbol": "mediaControl"
        }
      ],
      "verificationEvidence": [
        "Sources/Halo/src/features/Clipboard/ClipboardStore.swift",
        "Desktop/README.md",
        "docs/today.md"
      ]
    },
    {
      "id": "HALO-EDC-001",
      "pattern": "Event-Driven Consumer",
      "catalog": "eip",
      "source": "https://www.enterpriseintegrationpatterns.com/patterns/messaging/EventDrivenConsumer.html",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "DispatchSource file-system sources watch the screenshot folder and the Extensions folder and reload on write, rename or delete. Desktop watches a chosen capture directory. File events vary by filesystem. Opt-in Mac Downloads monitoring reacts to directory changes and skips unfinished files.",
      "why": "Picks up new captures and edited manifests without polling.",
      "tradeoffs": "Directory-level events only; a large folder is rescanned on each event.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/Shelf/ShelfStore.swift",
          "symbol": "ShelfStore"
        },
        {
          "path": "Sources/Halo/src/features/Extensions/Extensions.swift",
          "symbol": "ExtensionManager"
        },
        {
          "path": "Desktop/src/features/workspace.cjs",
          "symbol": "watch"
        },
        {
          "path": "Sources/Halo/src/features/Today/LiveStatus.swift",
          "symbol": "configure"
        }
      ],
      "verificationEvidence": [
        "Sources/Halo/src/features/Shelf/ShelfStore.swift",
        "Desktop/README.md",
        "docs/today.md"
      ]
    },
    {
      "id": "HALO-CHA-001",
      "pattern": "Channel Adapter",
      "catalog": "eip",
      "source": "https://www.enterpriseintegrationpatterns.com/patterns/messaging/ChannelAdapter.html",
      "referenceDepth": "full-public-reference",
      "status": "observed",
      "how": "LocalAPIServer adapts loopback HTTP requests (NWListener) into calls on the stores: clipboard, shelf, notify, open, extensions. The desktop opt-in loopback server maps authenticated requests to workspace commands. Shelf responses are paths. Local agent hooks enter the authenticated API as transient status events.",
      "why": "Scripts, Claude Code hooks and Codex can drive Halo without linking to it.",
      "tradeoffs": "It is a trust boundary: bearer token, loopback-only endpoint and Origin refusal guard it; the token reads history and runs enabled actions.",
      "locations": [
        {
          "path": "Sources/Halo/src/features/API/LocalAPIServer.swift",
          "symbol": "LocalAPIServer.handle"
        },
        {
          "path": "Sources/Halo/src/features/API/LocalAPIServer.swift",
          "symbol": "HTTPRequest"
        },
        {
          "path": "Desktop/src/features/api.cjs",
          "symbol": "listen"
        },
        {
          "path": "Sources/Halo/src/features/Today/Activity.swift",
          "symbol": "AgentActivity"
        },
        {
          "path": "scripts/agent-hook.py",
          "symbol": "payload"
        }
      ],
      "verificationEvidence": [
        "docs/api.md",
        "scripts/halo",
        "Desktop/README.md",
        "docs/today.md"
      ]
    }
  ]
}
```
