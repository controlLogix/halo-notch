"use strict";
const { call, on, filePath } = window.halo;
const $ = (id) => document.getElementById(id);
const note = (text) => ($("notice").textContent = text);
const dialog = document.querySelector("dialog");
function modal(title, ...children) {
  $("label").textContent = title;
  $("modal").replaceChildren(...children);
  if (!dialog.open) dialog.showModal();
  return $("modal");
}
function error(err) {
  const message = String(err.message || err)
    .split("Error: ")
    .at(-1);
  note(message);
  if (dialog.open) $("label").textContent = message;
}
window.addEventListener("unhandledrejection", (e) => error(e.reason));
$("cancel").onclick = () => dialog.close();
let data,
  tab = "ask",
  busy = false,
  attachment = "",
  countdown = 0,
  remaining = 0,
  stream,
  recorder,
  editing = false;
const tabs = {
  today: "#95baff",
  clipboard: "#6bc4ff",
  shelf: "#ffb064",
  ask: "#62ead6",
  actions: "#ff799f",
  extensions: "#bea3ff",
};
for (const name of Object.keys(tabs)) {
  const el = button(name[0].toUpperCase() + name.slice(1), () => select(name));
  el.dataset.tab = name;
  document.querySelector("nav").append(el);
}
function select(name) {
  if (dialog.open) dialog.close();
  if (name === "area" || name === "window") {
    select("ask");
    return capture(name);
  }
  if (name === "settings") name = "preferences";
  tab = Object.hasOwn(tabs, name) || name === "preferences" ? name : "ask";
  document.documentElement.style.setProperty("--accent", tabs[tab] || tabs.ask);
  for (const el of document.querySelectorAll("nav button"))
    el.setAttribute("aria-current", el.dataset.tab === tab);
  for (const el of document.querySelectorAll("section"))
    el.hidden = el.id !== tab;
  note(
    "Esc   Collapse     ·     Ctrl + Alt + J   Ask     ·     Ctrl + Alt + U   Capture",
  );
  if (data) render();
}
function render() {
  if (tab === "today") today();
  if (tab === "clipboard") clips();
  if (tab === "shelf") files();
  if (tab === "actions") actions();
  if (tab === "extensions") extensions();
  if (tab === "preferences") settings();
}
async function refresh() {
  data = await call("state");
  if (tab === "today" && !$("agents").hidden) showAgents();
  if (["clipboard", "shelf", "actions"].includes(tab)) render();
  else if (
    tab === "extensions" &&
    !$("manifests").contains(document.activeElement)
  )
    extensions();
}
on("refresh", refresh);
on("tab", select);
on("size", (small) => document.body.classList.toggle("small", small));
$("close").onclick = () => call("collapse");
$("pill").onclick = $("pill").onmouseenter = () => call("expand");
$("settings").onclick = () => select("preferences");
$("quit").onclick = () => call("quit");
document.addEventListener("keydown", (e) => {
  if (dialog.open) return;
  if (e.key === "Escape") call("collapse");
  if (e.ctrlKey && e.key === "Enter" && tab === "ask") send();
  if (e.ctrlKey && e.key === "f" && tab === "clipboard") $("query").focus();
});
function clips() {
  $("pause").textContent = data.paused ? "Enable history" : "Pause history";
  const list = $("clips");
  list.replaceChildren();
  data.clips
    .map((clip, i) => ({ ...clip, i }))
    .sort((a, b) => Number(b.pin) - Number(a.pin))
    .forEach((c) => {
      if (
        !{
          All: true,
          Pinned: c.pin,
          Text: !c.image,
          Images: c.image,
          Links: /^https?:\/\//i.test(c.value),
        }[$("filter").value]
      )
        return;
      const text = c.image ? "Image" : c.value;
      if (!text.toLowerCase().includes($("query").value.toLowerCase())) return;
      const title = node("span", text);
      title.title = text.slice(0, 500);
      list.append(
        row(
          ...(c.image ? [img(c.value, "thumb")] : []),
          title,
          button(c.pin ? "Unpin" : "Pin", () => call("pin", c.i)),
          button("Copy", async () => {
            await call("copy", c);
            note("Copied. Paste with Ctrl + V.");
          }),
          button("Ask", () => {
            if (!busy) {
              reset();
              select("ask");
              if (c.image) loadImage(c.value);
              else $("prompt").value = text;
            }
          }),
          button("Remove", () => call("delete", c.i)),
        ),
      );
    });
  if (!list.childElementCount)
    list.append(
      node(
        "h2",
        data.paused ? "Clipboard history is off" : "No matching items",
      ),
      node(
        "p",
        "Enable history to keep up to 100 text and image clips on this computer. Avoid copying secrets while it is on.",
      ),
    );
}
$("query").oninput = $("filter").onchange = clips;
for (const id of ["pause", "clear", "watch", "add", "folder", "install"])
  $(id).onclick = () => call(id);
function files() {
  $("watch").textContent = data.captureFolder
    ? "Stop watching"
    : "Watch captures";
  $("watch").title = data.captureFolder || "Choose a screenshots folder";
  const list = $("files");
  list.replaceChildren();
  for (const [i, path] of data.shelf.entries()) {
    const r = row(
      node("span", path),
      button("Open", async () => note((await call("open", i)) || "Opened")),
      button("Reveal", () => call("reveal", i)),
      button("Remove", () => call("remove", i)),
    );
    r.draggable = true;
    r.ondragstart = (e) => {
      e.preventDefault();
      call("drag", i);
    };
    list.append(r);
  }
  if (!list.childElementCount)
    list.append(
      node("h2", "Drop files here"),
      node(
        "p",
        "Your shelf keeps references to files. Drag a row out to another application.",
      ),
    );
}
document.ondragover = (e) => e.preventDefault();
document.ondrop = (e) => {
  e.preventDefault();
  if (!dialog.open) {
    select("shelf");
    call("add", { files: [...e.dataTransfer.files].map(filePath) });
  }
};
function attach(url) {
  attachment = url;
  $("preview").hidden = $("detach").hidden = !url;
  if (url) $("preview").src = url;
  else $("preview").removeAttribute("src");
  $("welcome").hidden = Boolean(url || $("reply").textContent);
  if (url && !$("prompt").value.trim())
    $("prompt").value = "Summarize the key points and explain what matters.";
}
function reset() {
  if (busy) return;
  $("reply").textContent = $("prompt").value = "";
  attach("");
}
$("preview").onclick = () => modal("Attached image", img(attachment, "large"));
$("reset").onclick = reset;
$("detach").onclick = () => attach("");
$("paste").onclick = async () => {
  $("prompt").value += await call("paste");
};
for (const el of document.querySelectorAll("#drafts button:nth-child(-n+3)")) {
  el.onclick = () => {
    $("prompt").value =
      el.textContent +
      ": " +
      $("prompt").value.replace(
        /^(Summarize|Rewrite|Explain): |^Summarize the key points and explain what matters\./,
        "",
      );
    $("prompt").focus();
  };
}
async function send() {
  if (busy) return call("stop");
  const text = $("prompt").value,
    provider = $("provider").value;
  if (!text.trim()) return note("Enter a prompt first.");
  busy = true;
  $("send").textContent = "Stop";
  $("welcome").hidden = true;
  $("reply").textContent = "Waiting for " + provider + "…";
  for (const el of document.querySelectorAll(
    "#ask :is(button,input,textarea,select):not(#send)",
  ))
    el.disabled = true;
  try {
    $("reply").textContent = await call("ask", {
      text,
      provider,
      image: attachment,
      api: $("route").selectedIndex === 1,
      model: data.models[provider],
    });
  } catch (e) {
    $("reply").textContent = e.message.split("Error: ").at(-1);
  } finally {
    busy = false;
    $("send").textContent = "Send ↵";
    for (const el of document.querySelectorAll("#ask :disabled"))
      el.disabled = false;
  }
}
$("send").onclick = send;
function canvasFor(
  source,
  x = 0,
  y = 0,
  w = source.naturalWidth,
  h = source.naturalHeight,
) {
  const c = node("canvas"),
    scale = Math.min(1, 1920 / Math.max(w, h));
  c.width = Math.round(w * scale);
  c.height = Math.round(h * scale);
  c.getContext("2d").drawImage(source, x, y, w, h, 0, 0, c.width, c.height);
  return c;
}
async function deliver(canvas, save) {
  if (save)
    return saveBlob(
      await new Promise((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.9)),
    );
  if (busy) return note("Wait for the current answer.");
  select("ask");
  $("reply").textContent = "";
  attach(canvas.toDataURL("image/jpeg", 0.86));
  note("Review before sending. Your client may send this image to the cloud.");
}
async function loadImage(url) {
  const source = img(url);
  await source.decode();
  await deliver(canvasFor(source));
}
$("attach").onclick = () => $("image").click();
$("image").onchange = async () => {
  const f = $("image").files[0];
  if (!f) return;
  const url = URL.createObjectURL(f);
  try {
    await loadImage(url);
  } finally {
    URL.revokeObjectURL(url);
    $("image").value = "";
  }
};
$("area").onclick = () => capture("area");
$("window").onclick = () => capture("window");
async function capture(mode, save = false) {
  if (!save && busy) return note("Wait for the current answer.");
  if (!save) {
    attach("");
    $("reply").textContent = "";
  }
  const grid = node("div", undefined, "grid");
  modal("Choose a " + (mode === "window" ? "window" : "display"), grid);
  const sources = await call(
    "sources",
    mode === "window" ? "window" : "screen",
  );
  if (!sources.length)
    throw Error("No capture sources. Check screen sharing permissions.");
  for (const item of sources) {
    const tile = button(item.name, async () => {
      if (mode === "record") {
        await call("record", item.id);
        dialog.close();
        return record();
      }
      const source = img(item.image);
      await source.decode();
      if (mode === "window") {
        dialog.close();
        return deliver(canvasFor(source), save);
      }
      const c = canvasFor(source),
        ctx = c.getContext("2d");
      modal("Drag to select an area", c);
      const point = (e) => [
        Math.round(
          Math.max(0, Math.min(c.width, (e.offsetX * c.width) / c.clientWidth)),
        ),
        Math.round(
          Math.max(
            0,
            Math.min(c.height, (e.offsetY * c.height) / c.clientHeight),
          ),
        ),
      ];
      c.onpointerdown = (e) => {
        const [x, y] = point(e);
        c.setPointerCapture(e.pointerId);
        c.onpointermove = (m) => {
          const [a, b] = point(m);
          ctx.drawImage(source, 0, 0, c.width, c.height);
          ctx.strokeStyle = "cyan";
          ctx.lineWidth = 4;
          ctx.strokeRect(x, y, a - x, b - y);
        };
        c.onpointerup = (end) => {
          c.onpointermove = null;
          const [a, b] = point(end),
            w = Math.abs(a - x),
            h = Math.abs(b - y);
          if (w < 4 || h < 4) return;
          ctx.drawImage(source, 0, 0, c.width, c.height);
          dialog.close();
          deliver(canvasFor(c, Math.min(a, x), Math.min(b, y), w, h), save);
        };
      };
    });
    tile.prepend(img(item.image));
    grid.append(tile);
  }
}
async function saveBlob(blob, video = false) {
  await call("saveMedia", { video, bytes: await blob.arrayBuffer() });
}
dialog.onclose = () => {
  if (stream) {
    stream.getTracks().forEach((t) => t.stop());
    stream = null;
  }
  $("modal").replaceChildren();
};
async function camera() {
  const video = node("video");
  video.autoplay = true;
  video.muted = true;
  const shoot = button("Take photo", async () => {
    const c = canvasFor(video, 0, 0, video.videoWidth, video.videoHeight);
    dialog.close();
    await deliver(c, true);
  });
  shoot.disabled = true;
  video.onplaying = () => (shoot.disabled = false);
  modal("Camera", video, shoot);
  const media = await navigator.mediaDevices.getUserMedia({
    video: true,
    audio: false,
  });
  if (!video.isConnected || !dialog.open)
    return media.getTracks().forEach((t) => t.stop());
  stream = video.srcObject = media;
}
async function record() {
  const media = await navigator.mediaDevices.getDisplayMedia({
    video: true,
    audio: false,
  });
  const chunks = [];
  recorder = new MediaRecorder(media, { mimeType: "video/webm" });
  recorder.ondataavailable = (e) => chunks.push(e.data);
  recorder.onstop = () => {
    media.getTracks().forEach((t) => t.stop());
    recorder = null;
    $("record").textContent = "Record screen";
    saveBlob(new Blob(chunks), true);
  };
  recorder.start(1000);
  $("record").textContent = "Stop recording";
  select("shelf");
  const current = recorder;
  setTimeout(() => {
    if (current.state === "recording") current.stop();
  }, 120000);
  note("Recording video only. Stops automatically after two minutes.");
}
$("record").onclick = () =>
  recorder ? recorder.stop() : capture("record", true);
function focusTimer() {
  const mins = input("Minutes", "25");
  mins.type = "number";
  mins.min = 1;
  mins.max = 240;
  modal(
    "Focus timer",
    row(
      mins,
      button("Start", () => {
        if (mins.checkValidity() && mins.value) {
          round = 0;
          countdown = Date.now() + Number(mins.value) * 60000;
          dialog.close();
        }
      }),
      button(countdown ? "Pause" : "Resume", () => {
        if (countdown) {
          remaining = countdown - Date.now();
          countdown = 0;
        } else if (remaining) countdown = Date.now() + remaining;
        dialog.close();
      }),
      button("Reset", () => {
        countdown = remaining = round = 0;
        dialog.close();
      }),
    ),
  );
}
setInterval(() => {
  if (countdown && Date.now() >= countdown) {
    countdown = remaining = 0;
    if (round && round < 7) {
      round++;
      const rest = round % 2 === 0;
      countdown = Date.now() + (rest ? 5 : 25) * 60000;
      call("notify", rest ? "Break · 5 min" : "Focus · 25 min");
    } else {
      round = 0;
      call("notify", "Focus complete");
    }
  }
  const s = Math.max(
    0,
    Math.ceil((countdown ? countdown - Date.now() : remaining) / 1000),
  );
  const text = s
    ? Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    : "";
  $("timer").textContent =
    (round ? (round % 2 ? "Focus " : "Break ") : "") + (text || "Focus");
  $("clock").textContent = text;
}, 500);
$("timer").onclick = focusTimer;
function actions() {
  $("edit").textContent = editing ? "Done" : "Edit actions";
  const tiles = $("tiles");
  tiles.replaceChildren();
  if (editing) {
    const list = node("div");
    data.actions.forEach((a, i) => {
      const move = (d) => {
        const items = data.actions.slice();
        items.splice(i, 1);
        if (d) items.splice(i + d, 0, a);
        call("actions", items);
      };
      const title = input("Title", a.title);
      title.onchange = () => {
        if (title.value.trim()) {
          a.title = title.value;
          call("actions", data.actions);
        }
      };
      list.append(
        row(
          title,
          node("small", a.kind),
          ...(i ? [button("↑", () => move(-1))] : []),
          ...(i < data.actions.length - 1 ? [button("↓", () => move(1))] : []),
          button("Remove", () => move(0)),
        ),
      );
    });
    const kind = node("select");
    for (const name of [
      "Application",
      "File",
      "Folder",
      "Link",
      "Camera",
      "Downloads",
      "Capture area",
      "Capture window",
      "Record screen",
      "Focus timer",
    ])
      kind.append(new Option(name));
    const title = input("Button name"),
      target = input("https://…");
    target.hidden = true;
    kind.onchange = () => (target.hidden = kind.value !== "Link");
    list.append(
      row(
        kind,
        title,
        target,
        button("Add", async () => {
          let value = target.value;
          if (["Application", "File", "Folder"].includes(kind.value)) {
            value = await call("pick", { directory: kind.value === "Folder" });
            if (!value) return;
          }
          if (kind.value === "Link" && !/^https?:\/\//i.test(value))
            return note("Enter a web address starting with https://");
          call("actions", [
            ...data.actions,
            {
              kind: kind.value,
              target: value,
              title: title.value.trim() || kind.value,
            },
          ]);
        }),
      ),
    );
    tiles.append(list);
    return;
  }
  const icons = {
    Camera: "◉",
    "Capture area": "⌗",
    "Capture window": "▣",
    "Record screen": "●",
    Downloads: "↓",
    "Focus timer": "◷",
    Link: "↗",
    Folder: "▤",
  };
  data.actions.forEach((a, i) => {
    const tile = button(a.title, async () => {
      switch (a.kind) {
        case "Camera":
          return camera();
        case "Capture area":
          return capture("area", true);
        case "Capture window":
          return capture("window", true);
        case "Record screen":
          return $("record").click();
        case "Focus timer":
          return focusTimer();
        default:
          note((await call("launch", i)) || "Opened");
      }
    });
    tile.prepend(node("b", icons[a.kind] || "↗"));
    tiles.append(tile);
  });
  if (!tiles.childElementCount)
    tiles.append(node("p", "Use Edit actions to add your first button."));
}
$("edit").onclick = () => {
  editing = !editing;
  actions();
};
function secret(name, label) {
  const field = input(data.keys.includes(name) ? "Key saved" : label);
  field.type = "password";
  return row(
    node("span", label),
    field,
    button("Save", async () => {
      if (field.value) {
        await call("secret", { name, value: field.value });
        field.value = "";
        field.placeholder = "Key saved";
        note("Saved in system-backed storage.");
      }
    }),
    button("Remove", async () => {
      await call("secret", { name, value: "" });
      field.placeholder = label;
      field.value = "";
    }),
  );
}
function extensions() {
  const list = $("manifests");
  const opened = [...list.querySelectorAll("details[open]")].map((el) => el.id);
  list.replaceChildren();
  for (const m of data.extensions) {
    const group = node("details");
    group.id = "manifest-" + m.id;
    group.open = opened.includes(group.id);
    group.append(
      node("summary", m.name + (m.enabled ? "   ·   Enabled" : "")),
      node("p", m.description || m.id),
      button(m.enabled ? "Disable" : "Enable", async () => {
        await call("enable", m.id);
        await refresh();
        extensions();
      }),
    );
    if (m.enabled) {
      if (m.preview) group.append(node("p", m.preview));
      for (const s of m.secrets || [])
        group.append(secret(m.id + "/" + s.key, s.label));
      for (const a of m.actions) {
        const field = input(a.input || ""),
          output = node("p");
        const run = button("Run", async () => {
          run.disabled = true;
          try {
            output.textContent = await call("run", {
              id: m.id,
              action: a.id,
              input: field.value,
            });
          } finally {
            run.disabled = false;
          }
        });
        group.append(
          row(node("span", a.title), ...(a.input ? [field] : []), run),
          output,
        );
      }
    }
    list.append(group);
  }
}
function settings() {
  $("system").textContent = data.secure
    ? "API keys use the operating system key store."
    : "Unlock the system key store to save credentials.";
  $("providers").replaceChildren(
    ...Object.entries(data.models).map(([provider, model]) => {
      const box = node("div"),
        field = input("Model", model);
      field.onchange = () =>
        call("model", { provider, value: field.value.trim() });
      box.append(
        secret("ask/" + provider, provider),
        row(node("small", "API model"), field),
      );
      return box;
    }),
  );
  $("api").textContent = data.api ? "Disable local API" : "Enable local API";
  $("keys").textContent =
    "Ctrl + Alt + T / V / S / J / K / E opens the six tabs. U opens the window picker, Shift + U selects an area.";
  call("shortcuts").then((failed) => {
    if (failed.length)
      $("keys").textContent += " Unavailable: " + failed.join(", ");
  });
}
$("data").onclick = () => call("folder");
$("api").onclick = async () => {
  await call("api");
  await refresh();
  settings();
};
for (const element of document.querySelectorAll("select,textarea,input")) {
  element.setAttribute("aria-label", element.placeholder || element.id);
}
const ready = refresh().then(() => select("today"));
window.haloSmoke = async () => {
  await ready;
  for (const name of Object.keys(tabs)) {
    select(name);
    if ($(name).hidden) return false;
  }
  select("today");
  $("tasksMode").click();
  $("newTask").value = "Smoke fixture";
  $("newTask").dispatchEvent(new KeyboardEvent("keydown", { key: "Enter" }));
  const saved = await call("state");
  if (saved.today?.tasks?.[0]?.text !== "Smoke fixture") return false;
  $("notesMode").click();
  $("accounts").click();
  if (!dialog.open) return false;
  dialog.close();
  select("preferences");
  const png = document.querySelector("header img");
  await png.decode();
  return (
    $("accounts") &&
    $("player") &&
    data.extensions.length === 7 &&
    $("tiles").children.length >= 6 &&
    $("providers").children.length === 3 &&
    png.naturalWidth > 0
  );
};
