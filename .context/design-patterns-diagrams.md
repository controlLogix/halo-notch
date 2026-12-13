# Design pattern diagrams

Generated from `.context/design-patterns.md` and verified repository evidence. User notes may be added outside the generated sections.

## Screen input for HALO-STR-001

```mermaid
flowchart LR
  Gesture[Hotkey or Ask menu] --> AskSession
  AskSession --> ScreenContext
  ScreenContext --> Selection[Accessibility selection]
  ScreenContext --> Capture[Window or interactive area]
  ScreenContext --> Preview[AskView preview]
  Preview -->|Send| Route{Selected route}
  Route -->|JPEG or selection| Assistant[Claude Code, Codex or provider API]
  Route -->|Selection or Vision text| Text[Grok CLI or Apple Intelligence]
```

## Abstract pattern architecture

```mermaid
flowchart LR
  Pasteboard[(Pasteboard)] -->|HALO-PCN-001 Polling Consumer| Stores
  Folders[(Screenshot and Extensions folders)] -->|HALO-EDC-001 Event-Driven Consumer| Stores
  Scripts[Scripts and hooks] -->|HALO-CHA-001 Channel Adapter| Stores
  Stores[Feature stores<br/>HALO-SGL-001 Singleton] -->|HALO-OBS-001 Observer| Screens[SwiftUI screens]
  Screens --> Components[Atomic components]
  Screens -->|run action| Commands[HALO-CMD-001 Command<br/>extension actions]
  Screens -->|click| QuickActions[HALO-CMD-001 Quick Actions]
  QuickActions --> Native[Camera, apps and Shortcuts]
  Screens -->|ask| Providers[HALO-STR-001 Strategy<br/>Claude, Grok, Codex, Apple Intelligence]
  Commands --> Secrets[HALO-FAC-001 Facade<br/>Keychain]
  Providers --> Secrets
```

```plantuml
@startuml
database Pasteboard
folder Folders
actor Scripts
component "Feature stores\nHALO-SGL-001 Singleton" as Stores
component "SwiftUI screens" as Screens
component "Atomic components" as Components
component "HALO-CMD-001 Command" as Commands
component "HALO-STR-001 Strategy" as Providers
component "HALO-FAC-001 Facade (Keychain)" as Secrets
Pasteboard --> Stores : HALO-PCN-001 Polling Consumer
Folders --> Stores : HALO-EDC-001 Event-Driven Consumer
Scripts --> Stores : HALO-CHA-001 Channel Adapter
Stores --> Screens : HALO-OBS-001 Observer
Screens --> Components
Screens --> Commands
Screens --> [Quick Actions] : HALO-CMD-001
[Quick Actions] --> [macOS]
Screens --> Providers
Commands --> Secrets
Providers --> Secrets
@enduml
```

## Concrete implementation architecture

```mermaid
classDiagram
  class ClipboardStore { <<HALO-OBS-001, HALO-SGL-001, HALO-PCN-001>> +shared +items +poll() }
  class NotchState { <<HALO-OBS-001>> +shared +tab +expanded }
  class AskSession { <<HALO-OBS-001>> +shared +provider +submit() }
  class Assistant { <<HALO-STR-001>> +local() +request() }
  class ExtensionManager { <<HALO-SGL-001, HALO-EDC-001>> +shared +run() }
  class ActionRunner { <<HALO-CMD-001>> +run(RunSpec) }
  class ShelfStore { <<HALO-EDC-001>> +shared }
  class LocalAPIServer { <<HALO-CHA-001, HALO-SGL-001>> +handle() }
  class Keychain { <<HALO-FAC-001>> +get() +set() }
  class QuickAction { <<HALO-CMD-001>> +run() }
  class CameraCapture { <<HALO-OBS-001>> +photo }
  class CameraWindow { <<HALO-SGL-001>> +show() }
  NotchState --> QuickAction
  CameraWindow --> CameraCapture
  AskSession --> SystemLanguageModel
  AskSession --> Assistant
  ExtensionManager --> ActionRunner
  ActionRunner --> Keychain
  AskSession --> Keychain
  LocalAPIServer --> ClipboardStore
  LocalAPIServer --> ShelfStore
  LocalAPIServer --> ExtensionManager
```

```plantuml
@startuml
class ClipboardStore <<HALO-OBS-001, HALO-SGL-001, HALO-PCN-001>>
class NotchState <<HALO-OBS-001>>
class AskSession <<HALO-OBS-001>>
class Assistant <<HALO-STR-001>>
class ExtensionManager <<HALO-SGL-001, HALO-EDC-001>>
class ActionRunner <<HALO-CMD-001>>
class ShelfStore <<HALO-EDC-001>>
class LocalAPIServer <<HALO-CHA-001, HALO-SGL-001>>
class Keychain <<HALO-FAC-001>>
class QuickAction <<HALO-CMD-001>>
class CameraCapture <<HALO-OBS-001>>
class CameraWindow <<HALO-SGL-001>>
NotchState --> QuickAction
CameraWindow --> CameraCapture
AskSession --> SystemLanguageModel
AskSession --> Assistant
ExtensionManager --> ActionRunner
ActionRunner --> Keychain
AskSession --> Keychain
LocalAPIServer --> ClipboardStore
LocalAPIServer --> ShelfStore
LocalAPIServer --> ExtensionManager
@enduml
```

## Traceability

| Registry ID | Pattern | Role | Repository location | Evidence |
| --- | --- | --- | --- | --- |
| HALO-OBS-001 | Observer | Stores publish, screens observe | `src/features/*/` stores | `src/screens/ClipboardView.swift` |
| HALO-SGL-001 | Singleton | One instance per store or controller | `static let shared` | `App/HaloApp.swift` |
| HALO-CMD-001 | Command | Extension actions as data | `Extensions.swift` `ExtAction`, `ActionRunner` | `Tests/HaloTests/AssistantTests.swift` |
| HALO-STR-001 | Strategy | Provider-specific Ask routes | `Assistant.swift` `Assistant` | `Tests/HaloTests/AssistantTests.swift` |
| HALO-FAC-001 | Facade | Keychain access | `Support.swift` `Keychain` | `Extensions.swift` |
| HALO-PCN-001 | Polling Consumer | Pasteboard change polling | `ClipboardStore.poll` | `ClipboardStore.swift` |
| HALO-EDC-001 | Event-Driven Consumer | Folder watchers | `ShelfStore`, `ExtensionManager` | `ShelfStore.swift` |
| HALO-CHA-001 | Channel Adapter | Loopback HTTP into stores | `LocalAPIServer` | `docs/api.md` |

## Windows and Linux desktop

```mermaid
flowchart LR
  Clipboard -->|HALO-PCN-001| Workspace
  Folder -->|HALO-EDC-001| Workspace
  Loopback -->|HALO-CHA-001| Workspace
  Workspace -->|HALO-OBS-001| Panel
  Panel --> Preload --> Workspace
  Workspace -->|HALO-CMD-001 approved revisions| Manifests
  Workspace -->|HALO-STR-001| Clients
  Workspace -->|HALO-FAC-001| SafeStorage
```

## Today integrations

```mermaid
flowchart LR
  Calendar[EventKit] --> Agenda[Agenda · HALO-SGL-001]
  Agenda -->|HALO-OBS-001| TodayView
  Players -->|HALO-PCN-001| MediaPanel --> TodayView
  Downloads -->|HALO-EDC-001| LiveStatus --> TodayView
  Browser[OAuth browser] --> CalendarProvider[Desktop calendar · HALO-STR-001] --> Panel
  AgentHook -->|HALO-CHA-001| Loopback --> TodayView
  Loopback --> Panel
```
