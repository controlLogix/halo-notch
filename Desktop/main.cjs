const {
  app,
  BrowserWindow,
  Menu,
  Tray,
  nativeImage,
  screen,
  globalShortcut,
  ipcMain,
  desktopCapturer,
  session,
} = require("electron");
const fs = require("node:fs"),
  os = require("node:os"),
  path = require("node:path");
const { pathToFileURL } = require("node:url");
const smoke = process.argv.includes("--smoke");
const assets = path.join(__dirname, "assets");
const page = path.join(__dirname, "src/screens/index.html");
if (smoke) {
  app.setPath(
    "userData",
    fs.mkdtempSync(path.join(os.tmpdir(), "halo-check-")),
  );
  app.disableHardwareAcceleration();
  setTimeout(() => app.exit(2), 30000).unref();
} else if (!app.requestSingleInstanceLock()) {
  app.quit();
  return;
}
app.commandLine.appendSwitch("enable-features", "GlobalShortcutsPortal");
let win,
  tray,
  compact = false,
  recordSource;
function resize(small) {
  compact = small;
  const area = screen.getPrimaryDisplay().workArea;
  const width = Math.min(area.width, small ? 124 : 900),
    height = Math.min(area.height, small ? 32 : 570);
  win.setBounds({
    x: Math.round(area.x + (area.width - width) / 2),
    y: area.y,
    width,
    height,
  });
  win.webContents.send("size", small);
}
function open(tab) {
  resize(false);
  win.show();
  win.focus();
  if (tab) win.webContents.send("tab", tab);
}
app.on("second-instance", () => {
  if (win) open();
});
app.on("will-quit", () => globalShortcut.unregisterAll());
app
  .whenReady()
  .then(async () => {
    const icon = nativeImage.createFromPath(path.join(assets, "Ribbon.png"));
    win = new BrowserWindow({
      width: 900,
      height: 570,
      icon,
      show: false,
      frame: false,
      transparent: true,
      alwaysOnTop: true,
      webPreferences: {
        preload: path.join(__dirname, "preload.cjs"),
        sandbox: true,
        contextIsolation: true,
        nodeIntegration: false,
        backgroundThrottling: false,
      },
    });
    win.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
    win.webContents.on("will-navigate", (e) => e.preventDefault());
    const trusted = (wc) =>
      wc === win.webContents && wc.getURL() === pathToFileURL(page).href;
    session.defaultSession.setPermissionRequestHandler((wc, p, cb, d) =>
      cb(
        trusted(wc) &&
          (p === "media" || (p === "display-capture" && !!recordSource)) &&
          d.mediaTypes?.length === 1 &&
          d.mediaTypes[0] === "video",
      ),
    );
    session.defaultSession.setDisplayMediaRequestHandler(async (req, cb) => {
      try {
        if (req.frame !== win.webContents.mainFrame || !recordSource)
          return cb({});
        const source = recordSource;
        recordSource = null;
        cb({ video: source });
      } catch {
        cb({});
      }
    });
    const workspace = require("./src/features/workspace.cjs")(
      app.getPath("userData"),
      assets,
      open,
      () => win.webContents.send("refresh"),
      smoke,
    );
    const failed = [];
    ipcMain.handle("halo", async (e, action, b) => {
      if (!trusted(e.sender) || e.senderFrame !== win.webContents.mainFrame)
        throw Error("Invalid sender");
      switch (action) {
        case "collapse":
          return resize(true);
        case "expand":
          if (compact) open();
          return;
        case "quit":
          return app.quit();
        case "shortcuts":
          return failed;
        case "sources": {
          if (smoke) throw Error("No capture during smoke tests");
          win.hide();
          let list;
          try {
            await new Promise((resolve) => setTimeout(resolve, 240));
            list = await desktopCapturer.getSources({
              types: [b],
              thumbnailSize: { width: 1920, height: 1080 },
            });
          } finally {
            win.show();
          }
          return list
            .filter(
              (x) => x.id !== win.getMediaSourceId() && !x.thumbnail.isEmpty(),
            )
            .map((x) => ({
              name: x.name,
              id: x.id,
              image:
                "data:image/jpeg;base64," +
                x.thumbnail.toJPEG(86).toString("base64"),
            }));
        }
        case "record": {
          recordSource = (
            await desktopCapturer.getSources({
              types: ["screen"],
              thumbnailSize: { width: 0, height: 0 },
            })
          ).find((x) => x.id === b);
          if (!recordSource) throw Error("Select a display again.");
          return;
        }
        case "drag": {
          const data = await workspace("state");
          if (data.shelf[b])
            e.sender.startDrag({
              file: data.shelf[b],
              icon: icon.resize({ width: 32 }),
            });
          return;
        }
        default:
          return workspace(action, b);
      }
    });
    if (!smoke) {
      tray = new Tray(icon.resize({ width: 24 }));
      tray.setToolTip("Halo");
      tray.on("click", () => open());
      tray.setContextMenu(
        Menu.buildFromTemplate(
          [
            "Today",
            "Clipboard",
            "Shelf",
            "Ask",
            "Actions",
            "Extensions",
            "Settings",
          ]
            .map((label) => ({ label, click: () => open(label.toLowerCase()) }))
            .concat([{ role: "quit" }]),
        ),
      );
      for (const [key, tab] of Object.entries({
        T: "today",
        V: "clipboard",
        S: "shelf",
        J: "ask",
        K: "actions",
        E: "extensions",
        U: "window",
        "Shift+U": "area",
      })) {
        const shortcut = "Control+Alt+" + key;
        if (!globalShortcut.register(shortcut, () => open(tab)))
          failed.push(shortcut);
      }
    }
    win.webContents.on("console-message", (event) => {
      if (smoke) console.log(event.message);
    });
    await win.loadFile(page);
    resize(false);
    win.show();
    if (smoke) {
      if (process.argv.includes("--preview") && !app.isPackaged) {
        await new Promise((resolve) => setTimeout(resolve, 500));
        fs.writeFileSync(
          "../build/desktop-preview.png",
          (await win.webContents.capturePage()).toPNG(),
        );
      }
      const result =
        await win.webContents.executeJavaScript("window.haloSmoke()");
      if (!result) throw Error("Missing desktop controls");
      console.log("Halo smoke passed");
      app.exit(0);
    }
  })
  .catch((err) => {
    console.error(err);
    app.exit(1);
  });
