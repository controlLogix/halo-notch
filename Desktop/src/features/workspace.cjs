const {
  clipboard,
  nativeImage,
  safeStorage,
  shell,
  dialog,
  Notification,
  app,
} = require("electron");
const fs = require("node:fs"),
  path = require("node:path");
const {
  childEnvironment,
  protectedFormats,
  ask,
  providers,
  http,
  expand,
  execute,
} = require("./clients.cjs");
const { listen } = require("./api.cjs");
const defaults = [
  "Camera",
  "Capture area",
  "Capture window",
  "Record screen",
  "Downloads",
  "Focus timer",
];
const read = (file, fallback) =>
  fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")) : fallback;
module.exports = function workspace(folder, assets, open, refresh, smoke) {
  const config = path.join(folder, "workspace.json"),
    token = path.join(folder, "api-token");
  const state = {
    clips: [],
    shelf: [],
    keys: {},
    enabled: [],
    actions: defaults.map((title) => ({ title, kind: title })),
    paused: true,
    ...read(config, {}),
  };
  let activity = [];
  const agenda = require("./calendar.cjs");
  const { media } = require("./media.cjs");
  state.accounts ??= [];
  state.today ??= { note: "", tasks: [], player: "System" };
  let watcher;
  function watch() {
    watcher?.close();
    if (!state.captureFolder || smoke) return;
    const folder = state.captureFolder;
    try {
      watcher = fs.watch(folder, (event, name) => {
        if (
          event !== "rename" ||
          !name ||
          !/[.](png|jpe?g|webp|mp4|webm|mov)$/i.test(name)
        )
          return;
        const file = path.join(folder, name);
        if (!state.shelf.includes(file) && fs.existsSync(file)) {
          shelf([file]);
          notify("Capture added", name);
        }
      });
      watcher.on("error", () => notify("Capture folder unavailable", folder));
    } catch {
      notify("Capture folder unavailable", folder);
    }
  }
  const save = () => {
    fs.writeFileSync(config + ".tmp", JSON.stringify(state), { mode: 0o600 });
    fs.renameSync(config + ".tmp", config);
    refresh();
  };
  const notify = (title, body = "") => new Notification({ title, body }).show();
  const extensions = path.join(folder, "Extensions");
  fs.mkdirSync(extensions, { recursive: true });
  const manifests = new Map();
  const revisions = new Map();
  state.approved ??= {};
  const enabled = (id) =>
    state.enabled.includes(id) &&
    revisions.has(id) &&
    state.approved[id] === revisions.get(id);

  function install(m, bundled = false) {
    if (
      typeof m.id !== "string" ||
      m.id === "ask" ||
      !Array.isArray(m.actions) ||
      m.actions.some((a) => !a?.run?.type || typeof a.id !== "string") ||
      !Array.isArray(m.secrets || []) ||
      !/^[a-zA-Z0-9_-][a-zA-Z0-9._-]{0,95}$/.test(m.id) ||
      typeof m.name !== "string" ||
      m.secrets?.some(
        (x) =>
          !x || typeof x.key !== "string" || !/^[A-Za-z0-9_]+$/.test(x.key),
      ) ||
      manifests.has(m.id)
    )
      throw Error("Invalid or duplicate extension");
    if (!bundled && state.enabled.includes(m.id))
      throw Error("Choose a new extension ID");
    if (!bundled)
      fs.writeFileSync(
        path.join(extensions, m.id + ".json"),
        JSON.stringify(m, null, 2),
        { flag: "wx", mode: 0o600 },
      );
    revisions.set(
      m.id,
      require("node:crypto")
        .createHash("sha256")
        .update(JSON.stringify(m))
        .digest("hex"),
    );
    manifests.set(m.id, m);
  }
  for (const dir of [path.join(assets, "Extensions"), extensions]) {
    for (const file of fs.readdirSync(dir).filter((x) => x.endsWith(".json"))) {
      try {
        install(read(path.join(dir, file)), true);
      } catch {
        if (!smoke) notify("Could not load extension", file);
      }
    }
  }
  const secure = async () =>
    !smoke &&
    (await safeStorage.isAsyncEncryptionAvailable()) &&
    (process.platform !== "linux" ||
      ["gnome_libsecret", "kwallet", "kwallet5", "kwallet6"].includes(
        safeStorage.getSelectedStorageBackend(),
      ));
  const key = async (name) =>
    state.keys[name] && (await secure())
      ? (
          await safeStorage.decryptStringAsync(
            Buffer.from(state.keys[name], "base64"),
          )
        ).result
      : "";
  let last = "",
    active,
    server;
  function sample() {
    if (state.paused) return;
    if (protectedFormats(clipboard.availableFormats())) return;
    const text = clipboard.readText();
    const image = text ? null : clipboard.readImage();
    if (image?.isEmpty()) return;
    const value = text || image.toDataURL();
    if (
      !value ||
      value.length > 4000000 ||
      value === last ||
      value === "data:image/png;base64,"
    )
      return;
    last = value;
    const existing = state.clips.find((c) => c.value === value);
    const clips = [
      existing || { value, image: !text, pin: false },
      ...state.clips.filter((c) => c !== existing),
    ];
    let bytes = 0;
    state.clips = clips
      .sort((a, b) => Number(b.pin) - Number(a.pin))
      .filter((c) => (bytes += c.value.length) <= 24000000)
      .slice(0, 100);
    save();
  }
  function shelf(files) {
    state.shelf = [
      ...new Set([
        ...files.filter(
          (x) =>
            typeof x === "string" && path.isAbsolute(x) && fs.existsSync(x),
        ),
        ...state.shelf,
      ]),
    ].slice(0, 200);
    save();
  }
  async function run(id, action, input = "", widget = false) {
    const m = manifests.get(id);
    if (!m || !enabled(id)) throw Error("Enable the extension first.");
    const spec = (widget ? m.widget : m.actions.find((x) => x.id === action))
      ?.run;
    if (!spec) throw Error("Missing action");
    const secrets = Object.fromEntries(
      await Promise.all(
        (m.secrets || []).map(async (s) => [
          s.key,
          await key(id + "/" + s.key),
        ]),
      ),
    );
    const clip =
      !protectedFormats(clipboard.availableFormats()) &&
      (JSON.stringify(spec).includes("{{clipboard}}") ||
        spec.command?.includes("HALO_CLIPBOARD"))
        ? clipboard.readText()
        : "";
    if (spec.type === "shell") {
      const windows = process.platform === "win32";
      const command = windows
        ? spec.command
            .replaceAll("$HALO_INPUT", "$env:HALO_INPUT")
            .replaceAll("$HALO_CLIPBOARD", "$env:HALO_CLIPBOARD")
        : spec.command;
      return execute(
        windows ? "powershell.exe" : "/bin/sh",
        windows
          ? ["-NoProfile", "-NonInteractive", "-Command", command]
          : ["-c", command],
        "",
        app.getPath("home"),
        new AbortController().signal,
        {
          ...childEnvironment(),
          HALO_INPUT: input,
          HALO_CLIPBOARD: clip,
          ...Object.fromEntries(
            Object.entries(secrets).map(([k, v]) => ["HALO_SECRET_" + k, v]),
          ),
        },
      );
    }
    const r = expand(spec, input, clip, secrets);
    if (r.type === "http") return http(r, new AbortController().signal);
    if (
      r.type === "open" &&
      /^(https?|slack|discord|msteams|claude):\/\//i.test(r.url)
    )
      await shell.openExternal(r.url);
    else if (r.type === "copy") clipboard.writeText(r.text);
    else if (r.type === "notify") notify(m.name, r.text);
    else throw Error("Unsupported action");
    return "Done";
  }
  function describe() {
    return [...manifests.values()].map((m) => ({
      ...m,
      enabled: enabled(m.id),
    }));
  }
  async function route(cmd, b, q) {
    switch (cmd) {
      case "GET /v1/clipboard":
        return state.clips
          .slice(0, Math.max(0, Number(q.get("limit") || 10)))
          .map((c) => (c.image ? { type: "image" } : { text: c.value }));
      case "POST /v1/clipboard":
        clipboard.writeText(b.text);
        sample();
        break;
      case "GET /v1/shelf":
        return state.shelf;
      case "POST /v1/shelf":
        shelf(b.paths || [b.path]);
        break;
      case "POST /v1/agents": {
        const { agent, status, id, progress } = b;
        if (
          !["Claude Code", "Codex", "Cursor", "Other"].includes(agent) ||
          !["working", "waiting", "done", "failed"].includes(status) ||
          typeof id !== "string" ||
          !id.length ||
          id.length > 100
        )
          throw Error("Invalid agent status");
        activity = [
          {
            agent,
            status,
            id,
            progress:
              Number.isInteger(progress) && progress >= 0 && progress <= 100
                ? progress
                : null,
          },
          ...activity.filter((item) => item.id !== id),
        ].slice(0, 12);
        if (status !== "working")
          notify(
            agent,
            status === "waiting" ? "Review in your client" : status,
          );
        refresh();
        break;
      }
      case "POST /v1/notify":
        notify(b.title, b.body);
        break;
      case "POST /v1/open":
        open(b.tab);
        break;
      case "GET /v1/extensions":
        return describe();
      case "POST /v1/extensions":
        install(b);
        save();
        break;
      default: {
        const m = cmd.match(
          /^POST \/v1\/extensions\/([\w-]+)\/actions\/([\w-]+)$/,
        );
        if (!m) return;
        return { output: await run(m[1], m[2], b.input) };
      }
    }
    return { ok: true };
  }
  function api() {
    server?.close();
    server = null;
    if (state.api) {
      try {
        server = listen(token, route);
      } catch {
        state.api = false;
        save();
        notify(
          "Halo API unavailable",
          "Check the token file in the data folder.",
        );
      }
    }
    server?.on("error", () => {
      state.api = false;
      save();
      notify("Halo API unavailable", "Port 48620 is in use.");
    });
  }
  if (!smoke) {
    watch();
    setInterval(() => {
      try {
        sample();
      } catch {
        state.paused = true;
        notify("Clipboard history paused", "Check storage access.");
      }
    }, 650);
    api();
    const seen = new Map();
    setInterval(() => {
      for (const m of manifests.values()) {
        if (!m.widget || !enabled(m.id) || Date.now() < (seen.get(m.id) || 0))
          continue;
        seen.set(
          m.id,
          Date.now() + Math.max(60, m.widget.refreshSeconds || 600) * 1000,
        );
        run(m.id, "", "", true)
          .catch((e) => e.message)
          .then((text) => {
            m.preview = text.slice(0, 400);
            refresh();
          });
      }
    }, 5000);
  }
  return async function handle(cmd, b = {}) {
    switch (cmd) {
      case "dismissAgent":
        activity = activity.filter((item) => item.id !== b);
        refresh();
        return;
      case "today":
        state.today = {
          note: String(b.note),
          tasks: b.tasks.slice(0, 500),
          player: b.player,
        };
        save();
        return;
      case "media":
        if (smoke)
          return {
            title: "Studio session",
            artist: "Sample player",
            playing: false,
          };
        try {
          return await media(b.source, b.action);
        } catch {
          return {
            title: "No active player",
            artist:
              process.platform === "linux"
                ? "Install playerctl and open a player"
                : "Open a media session to connect",
          };
        }
      case "calendarConnect": {
        if (smoke || !(await secure()))
          throw Error("Unlock the system key store before signing in.");
        const { provider, clientId, calendarId, label, secret } = b;
        if (!label.trim()) throw Error("Give the account a name.");
        const id = require("node:crypto").randomUUID();
        const refreshToken = await agenda.authorize(
          { provider, clientId, secret },
          (url) => shell.openExternal(url),
        );
        const encrypted = await safeStorage.encryptStringAsync(
          JSON.stringify({ refresh: refreshToken, secret }),
        );
        state.keys["calendar:" + id] = encrypted.toString("base64");
        state.accounts.push({ id, provider, clientId, calendarId, label });
        save();
        return;
      }
      case "calendarRemove":
        state.accounts = state.accounts.filter((a) => a.id !== b);
        delete state.keys["calendar:" + b];
        save();
        return;
      case "calendarToggle": {
        const account = state.accounts.find((a) => a.id === b);
        if (account) account.hidden = !account.hidden;
        save();
        return;
      }
      case "agenda": {
        if (smoke)
          return [
            {
              label: "Work · Microsoft 365",
              title: "Planning sync",
              start: Date.now() + 1800000,
              end: Date.now() + 3600000,
            },
            {
              label: "Studio · Google",
              title: "Design review",
              start: Date.now() + 5400000,
              end: Date.now() + 7200000,
            },
          ];
        const rows = await Promise.all(
          state.accounts
            .filter((a) => !a.hidden)
            .map(async (account) => {
              try {
                const keyName = "calendar:" + account.id;
                const credentials = JSON.parse(await key(keyName));
                const meetings = await agenda.events(
                  { ...account, ...credentials },
                  b.start,
                  b.end,
                  async (refresh) => {
                    const encrypted = await safeStorage.encryptStringAsync(
                      JSON.stringify({ ...credentials, refresh }),
                    );
                    if (state.accounts.includes(account)) {
                      state.keys[keyName] = encrypted.toString("base64");
                      save();
                    }
                  },
                );
                return meetings.map((item) => ({
                  ...item,
                  label: account.label,
                }));
              } catch {
                return [
                  {
                    label: account.label,
                    error: true,
                    title: "Check keyring or reconnect calendar",
                  },
                ];
              }
            }),
        );
        return rows.flat().sort((x, y) => (x.start || 0) - (y.start || 0));
      }
      case "join": {
        const link = agenda.meeting(b);
        if (!link || link.url !== b || smoke)
          throw Error("Unsupported meeting link");
        await shell.openExternal(link.url);
        return;
      }
      case "model":
        if (!Object.hasOwn(providers, b.provider))
          throw Error("Unknown provider");
        state.overrides = { ...state.overrides, [b.provider]: b.value };
        break;
      case "state":
        return {
          ...state,
          activity,
          keys: Object.keys(state.keys),
          secure: await secure(),
          extensions: describe(),
          models: Object.fromEntries(
            Object.entries(providers).map(([k, v]) => [
              k,
              state.overrides?.[k] || v[1],
            ]),
          ),
        };
      case "pause":
        state.paused = !state.paused;
        break;
      case "api":
        state.api = !state.api;
        api();
        break;
      case "folder":
        await shell.openPath(folder);
        return;
      case "clear":
        state.clips = state.clips.filter((c) => c.pin);
        break;
      case "pin":
        state.clips[b].pin = !state.clips[b].pin;
        break;
      case "delete":
        state.clips.splice(b, 1);
        break;
      case "copy":
        if (b.image)
          clipboard.writeImage(nativeImage.createFromDataURL(b.value));
        else clipboard.writeText(b.value);
        return;
      case "paste":
        if (protectedFormats(clipboard.availableFormats()))
          throw Error("Protected clipboard item skipped.");
        return clipboard.readText();
      case "watch": {
        if (state.captureFolder) state.captureFolder = "";
        else
          state.captureFolder = (
            await dialog.showOpenDialog({ properties: ["openDirectory"] })
          ).filePaths[0];
        watch();
        break;
      }
      case "add":
        shelf(
          b.files ||
            (
              await dialog.showOpenDialog({
                properties: ["openFile", "multiSelections"],
              })
            ).filePaths,
        );
        return;
      case "remove":
        state.shelf.splice(b, 1);
        break;
      case "reveal":
        shell.showItemInFolder(state.shelf[b]);
        return;
      case "open":
        return shell.openPath(state.shelf[b]);
      case "secret":
        if (!b.value) delete state.keys[b.name];
        else if (await secure())
          state.keys[b.name] = (
            await safeStorage.encryptStringAsync(b.value)
          ).toString("base64");
        else throw Error("Unlock your system keyring first.");
        break;
      case "ask":
        if (active) throw Error("Ask is busy.");
        active = new AbortController();
        try {
          return await ask(
            b,
            b.api ? await key("ask/" + b.provider) : "",
            active.signal,
          );
        } finally {
          active = null;
        }
      case "stop":
        active?.abort();
        return;
      case "install": {
        const file = (
          await dialog.showOpenDialog({
            filters: [{ name: "Extensions", extensions: ["json"] }],
          })
        ).filePaths[0];
        if (file) install(read(file));
        break;
      }
      case "enable": {
        const m = manifests.get(b);
        if (enabled(b)) state.enabled = state.enabled.filter((x) => x !== b);
        else if (
          (
            await dialog.showMessageBox({
              type: "warning",
              message: "Trust " + m.name + "?",
              detail:
                "Can run commands, send data and run periodic widgets. Only enable code you trust.\n" +
                JSON.stringify(m, null, 2).slice(0, 5000),
              buttons: ["Cancel", "Enable"],
              defaultId: 0,
              cancelId: 0,
            })
          ).response === 1
        ) {
          state.approved[b] = revisions.get(b);
          state.enabled = [...new Set([...state.enabled, b])];
        }
        break;
      }
      case "run":
        return run(b.id, b.action, b.input);
      case "actions":
        state.actions = b;
        break;
      case "pick":
        return (
          await dialog.showOpenDialog({
            properties: [b.directory ? "openDirectory" : "openFile"],
          })
        ).filePaths[0];
      case "launch": {
        const a = state.actions[b];
        if (a.kind === "Link" && /^https?:\/\//i.test(a.target))
          return shell.openExternal(a.target);
        if (a.kind === "Downloads")
          return shell.openPath(app.getPath("downloads"));
        if (["Application", "Folder", "File"].includes(a.kind))
          return shell.openPath(a.target);
        throw Error("Choose an application, file, folder or HTTPS link.");
      }
      case "notify":
        notify("Halo", b);
        return;
      case "saveMedia": {
        const file = (
          await dialog.showSaveDialog({
            defaultPath: path.join(
              app.getPath("pictures"),
              "Halo-" + Date.now() + (b.video ? ".webm" : ".jpg"),
            ),
          })
        ).filePath;
        if (file) await fs.promises.writeFile(file, Buffer.from(b.bytes));
        return;
      }
      default:
        throw Error("Unknown operation");
    }
    save();
  };
};
