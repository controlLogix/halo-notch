# Local API

Halo listens on `http://127.0.0.1:48620` (change the port in Settings › API).

- Every route except `GET /v1/health` needs `Authorization: Bearer <token>`. The token is in
  `~/Library/Application Support/Halo/api-token` (file mode 600).
- Only loopback connections are accepted, and any request carrying an `Origin` header (that is, from
  a web page) is refused.
- Bodies are JSON. Responses are JSON.

| Method and path | Body | Result |
|---|---|---|
| `GET /v1/health` | | `{ "ok": true }` |
| `GET /v1/clipboard?limit=20` | | Recent clipboard items |
| `POST /v1/clipboard` | `{ "text" }` | Copies text (it enters history like any copy) |
| `GET /v1/shelf` | | Dropped files and recent captures |
| `POST /v1/shelf` | `{ "path" }` or `{ "paths": [] }` | Adds files to the shelf |
| `POST /v1/notify` | `{ "title", "body", "icon", "seconds" }` | Shows a notch alert. `icon` is an SF Symbol |
| `POST /v1/open` | `{ "tab": "clipboard" \| "shelf" \| "ask" \| "extensions" \| "actions" }` | Opens the notch |
| `GET /v1/extensions` | | Extensions, whether they're on, and their actions |
| `POST /v1/extensions` | an extension manifest | Installs it, turned off |
| `POST /v1/extensions/{id}/actions/{action}` | `{ "input" }` | Runs an action, returns `{ "output", "error" }` |

## curl

```bash
TOKEN=$(cat ~/Library/Application\ Support/Halo/api-token)
curl -s -X POST http://127.0.0.1:48620/v1/notify \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"title":"Deploy finished","body":"api v2.4 is live","icon":"checkmark.seal"}'
```

`scripts/halo` wraps these calls; copy it onto your `PATH`.

## Claude Code hook

Add to `~/.claude/settings.json` to get a notch alert when a session stops:

```json
{
  "hooks": {
    "Stop": [ { "hooks": [ { "type": "command", "command": "/path/to/halo-notch/scripts/halo notify 'Claude Code' 'Finished'" } ] } ]
  }
}
```
