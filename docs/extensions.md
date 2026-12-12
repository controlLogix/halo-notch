# Writing extensions

An extension is a JSON file in `~/Library/Application Support/Halo/Extensions/` (or a folder there
with a `manifest.json`). Halo reloads the folder automatically when a file changes. Open it from
**Settings › Extensions › Open extensions folder**.

## Example

```json
{
  "id": "weather",
  "name": "Weather",
  "icon": "cloud.sun",
  "description": "Current weather from wttr.in",
  "widget": {
    "title": "Now",
    "refreshSeconds": 900,
    "run": { "type": "http", "url": "https://wttr.in/?format=3" }
  },
  "actions": [
    {
      "id": "forecast", "title": "Forecast for…", "icon": "magnifyingglass", "input": "City",
      "run": { "type": "http", "url": "https://wttr.in/{{input}}?format=4" }
    }
  ]
}
```

## Fields

| Field | Meaning |
|---|---|
| `id` | Unique id, letters, digits, `.`, `_`, `-` |
| `name`, `icon`, `description` | Shown in the notch. `icon` is an SF Symbol name |
| `secrets` | `[{ "key", "label", "help" }]`, entered in Settings and kept in the Keychain |
| `actions` | Buttons. `input` (placeholder text) adds an input box |
| `widget` | A `run` shown as text above the actions, refreshed every `refreshSeconds` (minimum 30) |

## Run types

| `type` | Fields | What it does |
|---|---|---|
| `http` | `url`, `method`, `headers`, `body`, `resultPath`, `timeout` | Sends a request. A JSON `body` is sent as JSON |
| `shell` | `command`, `timeout` | Runs `zsh -lc command` in your home folder |
| `open` | `url` | Opens a URL or app link (`slack://open`, `https://…`) |
| `copy` | `text` | Puts text on the clipboard |
| `notify` | `text` | Shows a notch alert |

### Templates (http, open, copy, notify)

`{{input}}`, `{{clipboard}}` and `{{secret:KEY}}` are replaced in URLs, headers, `text` and every
string inside a JSON `body`. Values are inserted into the parsed JSON, so quotes and newlines in your
input can't break the request.

### Shell actions

Shell commands get values as environment variables, never pasted into the command text:
`HALO_INPUT`, `HALO_CLIPBOARD` and `HALO_SECRET_<KEY>`. Quote them: `claude -p "$HALO_INPUT"`.
Extensions that run shell commands are marked in Settings.

### `resultPath`

Picks what to show from a JSON response:

- `data.0.name`: field by name or array index
- `projects[*].name`: every element, one per line
- `content[type=text].text`: elements whose `type` is `text`

Without `resultPath`, the whole response is shown pretty-printed.

## Installing through the API

`POST /v1/extensions` with a manifest as the body installs it **turned off**. Turn it on in
Settings › Extensions before it can run. This keeps a script from adding and running a shell
extension without you seeing it.
