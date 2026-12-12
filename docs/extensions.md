# Writing extensions

An extension is a JSON file in `~/Library/Application Support/Halo/Extensions/` (or a folder there
with a `manifest.json`). Halo reloads the folder automatically when a file changes. Open it from
**Settings › Extensions › Open extensions folder**.

On Windows and Linux choose **Extensions → Install JSON**. If editing a file in the desktop data folder, restart Halo to reload it. Review and enable the new revision. Custom extensions require approval. Unchanged bundled manifests on Mac remain available unless disabled.

Start with [Meeting note](../examples/meeting-note.json) for an offline example. The example below contacts a third-party service. Only send data you intend to share.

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
| `secrets` | `[{ "key", "label", "help" }]`, use Settings on Mac or the extension row on desktop, with OS-backed storage |
| `actions` | Buttons. `input` (placeholder text) adds an input box |
| `widget` | A `run` shown as text above the actions, refreshed every `refreshSeconds` (minimum 30 on Mac, 60 on desktop) |

## Run types

| `type` | Fields | What it does |
|---|---|---|
| `http` | `url`, `method`, `headers`, `body`, `resultPath`, `timeout` | Sends HTTPS requests without following redirects. A JSON `body` is sent as JSON |
| `shell` | `command`, `timeout` | Runs in the home folder with zsh -f on macOS, /bin/sh on Linux or PowerShell on Windows |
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
Use environment syntax appropriate for your shell. Shell startup files and inherited credentials are restricted. A script can still access your files. Never hardcode credentials in manifests.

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
