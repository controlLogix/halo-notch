"use strict";
let round = 0,
  revision = 0,
  mediaPending = false;
const scratch = { note: "", tasks: [], player: "System" };
let initialized = false;
function saveToday() {
  return call("today", scratch);
}
function localDay(date) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, "0"),
    String(date.getDate()).padStart(2, "0"),
  ].join("-");
}
function chooseDay(offset) {
  const selected = offset ? new Date($("day").value + "T12:00:00") : new Date();
  selected.setDate(selected.getDate() + offset);
  $("day").value = localDay(selected);
  renderAgenda();
}
async function renderAgenda() {
  const start = new Date($("day").value + "T00:00:00");
  if (!Number.isFinite(start.valueOf())) return;
  const end = new Date(start);
  end.setDate(end.getDate() + 1);
  const token = ++revision;
  const list = $("events");
  list.textContent = "Checking calendars…";
  const rows = await call("agenda", {
    start: start.toISOString(),
    end: end.toISOString(),
  });
  if (token !== revision) return;
  list.replaceChildren();
  for (const event of rows) {
    if (event.end < Date.now() && $("day").value === localDay(new Date()))
      continue;
    const time = event.error
      ? "!"
      : event.allDay
        ? "All day"
        : new Date(event.start).toLocaleTimeString([], {
            hour: "2-digit",
            minute: "2-digit",
          });
    const info = node("div");
    info.append(node("b", event.title), node("small", event.label));
    const item = row(node("time", time), info);
    if (event.link)
      item.append(
        button("Join " + event.link.name, () => call("join", event.link.url)),
      );
    list.append(item);
  }
  if (!list.children.length) {
    list.append(
      node(
        "h2",
        data.accounts.length
          ? "No upcoming events"
          : "Bring your calendars together",
      ),
      node(
        "p",
        data.accounts.length
          ? "Choose another date or check your filters."
          : "Connect Microsoft 365 and Google accounts to see meetings in one place.",
      ),
      button("Manage calendars", accountsDialog),
    );
  }
}
function accountsDialog() {
  const form = modal("Calendars");
  for (const a of data.accounts) {
    const toggle = button(a.hidden ? "Show" : "Hide", () =>
      updateAccount("calendarToggle", a.id),
    );
    form.append(
      row(
        node("span", a.label + " · " + a.provider),
        toggle,
        button("Disconnect", () => updateAccount("calendarRemove", a.id)),
      ),
    );
  }
  const provider = node("select");
  provider.append(
    new Option("Microsoft 365", "microsoft"),
    new Option("Google Workspace", "google"),
  );
  const label = input("Account label, e.g. Work"),
    clientId = input("Desktop OAuth client ID"),
    secret = input("Google desktop client secret"),
    calendarId = input("Calendar ID (optional, defaults to primary)");
  secret.type = "password";
  const hint = node("p");
  provider.onchange = () => {
    secret.hidden = provider.value !== "google";
    hint.textContent = secret.hidden
      ? "Use your Entra public desktop app with http://127.0.0.1 redirect and delegated Calendars.Read. Work accounts may need admin consent."
      : "Use a Google Desktop OAuth client with Calendar API enabled. Allow read-only events access.";
  };
  provider.onchange();
  const submit = button("Connect in browser", async () => {
    submit.disabled = true;
    try {
      await call("calendarConnect", {
        provider: provider.value,
        label: label.value.trim(),
        clientId: clientId.value.trim(),
        calendarId: calendarId.value.trim(),
        secret: secret.hidden ? "" : secret.value.trim(),
      });
      await refresh();
      if (dialog.open && submit.isConnected) accountsDialog();
      renderAgenda();
    } catch (e) {
      hint.textContent = e.message.split("Error: ").at(-1);
    } finally {
      submit.disabled = false;
      secret.value = "";
    }
  });
  submit.disabled = !data.secure;
  form.append(
    node("h3", "Add a calendar"),
    row(provider, label),
    hint,
    row(clientId, secret),
    row(calendarId, submit),
    node(
      "p",
      data.secure
        ? "Sign-in tokens are encrypted locally. Disconnect removes the local token."
        : "Unlock the system key store to sign in.",
    ),
  );
}
async function updateAccount(cmd, id) {
  revision++;
  $("events").replaceChildren();
  await call(cmd, id);
  await refresh();
  accountsDialog();
  renderAgenda();
}
async function mediaControl(action) {
  if (mediaPending) return;
  mediaPending = true;
  const source = scratch.player;
  try {
    const info = await call("media", { source, action });
    if (source !== scratch.player) return;
    $("track").textContent = info.title || "Media";
    $("artist").textContent = info.artist || source;
    $("toggle").textContent = info.playing ? "Pause" : "Play / pause";
  } finally {
    mediaPending = false;
  }
}
function showTasks() {
  const list = $("tasks");
  list.replaceChildren();
  scratch.tasks.forEach((t, i) => {
    const check = node("input");
    check.type = "checkbox";
    check.checked = t.done;
    check.setAttribute("aria-label", "Complete " + t.text);
    check.onchange = () => {
      t.done = check.checked;
      saveToday();
      showTasks();
    };
    list.append(
      row(
        check,
        node("span", t.text, t.done ? "done" : ""),
        button("Remove", () => {
          scratch.tasks.splice(i, 1);
          saveToday();
          showTasks();
        }),
      ),
    );
  });
}
function showAgents() {
  const list = $("agents");
  list.replaceChildren();
  for (const item of data.activity) {
    const name = item.agent + " · " + item.id.slice(0, 5);
    const status =
      item.status + (item.progress == null ? "" : " " + item.progress + "%");
    list.append(
      row(
        node("span", name),
        node("small", status),
        button("×", () => call("dismissAgent", item.id)),
      ),
    );
  }
  if (!data.activity.length)
    list.append(
      node(
        "p",
        "Connect a Claude Code or Codex hook to see updates here. See docs/today.md.",
      ),
    );
}
function today() {
  if (!initialized) {
    initialized = true;
    Object.assign(scratch, data.today || {});
    $("scratch").value = scratch.note;
    $("player").value = scratch.player;
    $("scratch").oninput = () => {
      scratch.note = $("scratch").value;
      saveToday();
    };
    $("newTask").onkeydown = (e) => {
      if (
        e.key === "Enter" &&
        e.target.value.trim() &&
        scratch.tasks.length < 500
      ) {
        scratch.tasks.push({ text: e.target.value.trim(), done: false });
        e.target.value = "";
        saveToday();
        showTasks();
      }
    };
    $("agentsMode").onclick = () => {
      $("agents").hidden = false;
      $("scratch").hidden = $("checklist").hidden = true;
      showAgents();
    };
    $("notesMode").onclick = () => {
      $("agents").hidden = true;
      $("scratch").hidden = false;
      $("checklist").hidden = true;
    };
    $("tasksMode").onclick = () => {
      $("agents").hidden = true;
      $("scratch").hidden = true;
      $("checklist").hidden = false;
      showTasks();
    };
    $("pomodoro").onclick = () => {
      if (countdown || remaining) return focusTimer();
      round = 1;
      countdown = Date.now() + 1500000;
      note(
        "Four 25-minute focus rounds with five-minute breaks. Use the timer to pause or reset.",
      );
    };
    $("accounts").onclick = accountsDialog;
    $("player").onchange = () => {
      scratch.player = $("player").value;
      saveToday();
      mediaControl("status");
    };
    for (const cmd of ["previous", "toggle", "next"])
      $(cmd).onclick = () => mediaControl(cmd);
    $("day").onchange = $("sync").onclick = renderAgenda;
    $("now").onclick = () => chooseDay(0);
    $("yesterday").onclick = () => chooseDay(-1);
    $("tomorrow").onclick = () => chooseDay(1);
    $("day").value = localDay(new Date());
    const visible = () =>
      tab === "today" &&
      !document.body.classList.contains("small") &&
      !document.hidden;
    setInterval(() => {
      if (visible()) mediaControl("status");
    }, 10000);
    setInterval(() => {
      if (visible()) renderAgenda();
    }, 300000);
  }
  renderAgenda();
  mediaControl("status");
}
