const { createServer } = require("node:http");
const { createHash, randomBytes } = require("node:crypto");
const providers = {
  google: {
    auth: "https://accounts.google.com/o/oauth2/v2/auth",
    token: "https://oauth2.googleapis.com/token",
    scope: "https://www.googleapis.com/auth/calendar.events.readonly",
  },
  microsoft: {
    auth: "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
    token: "https://login.microsoftonline.com/common/oauth2/v2.0/token",
    scope: "offline_access https://graph.microsoft.com/Calendars.Read",
  },
};
function meeting(text) {
  for (const raw of text.match(/https:\/\/[^\s<>"']+/gi) || []) {
    try {
      const u = new URL(raw.replace(/[),.;]+$/, "").replaceAll("&amp;", "&"));
      if (u.username || u.password || u.port || u.pathname.length < 2) continue;
      const host = u.hostname;
      const name =
        host === "meet.google.com"
          ? "Meet"
          : [
                "teams.microsoft.com",
                "teams.live.com",
                "teams.cloud.microsoft",
              ].includes(host)
            ? "Teams"
            : /(^|\.)zoom\.(us|com)$/.test(host)
              ? "Zoom"
              : /(^|\.)webex\.com$/.test(host)
                ? "Webex"
                : null;
      if (name) return { name, url: u.href };
    } catch {}
  }
}
function normalize(event) {
  if (event.status === "cancelled" || event.isCancelled) return null;
  const time = (t) =>
    t.date
      ? t.date + "T00:00:00"
      : t.dateTime +
        (!/[zZ]|[+-]\d\d:\d\d$/.test(t.dateTime) && t.timeZone === "UTC"
          ? "Z"
          : "");
  const start = Date.parse(time(event.start)),
    end = Date.parse(time(event.end));
  if (!Number.isFinite(start) || !Number.isFinite(end)) return null;
  return {
    title: event.summary || event.subject || "Busy",
    start,
    end,
    allDay: Boolean(event.start.date || event.isAllDay),
    link: meeting(
      [
        event.hangoutLink,
        event.onlineMeeting?.joinUrl,
        event.location?.displayName,
        event.location,
        event.description,
        event.body?.content,
      ].join("\n"),
    ),
  };
}
async function json(url, opts) {
  let response;
  try {
    response = await fetch(url, {
      ...opts,
      redirect: "error",
      signal: AbortSignal.timeout(20000),
    });
  } catch {
    throw Error("Calendar server unavailable. Try again.");
  }
  if (!response.ok)
    throw Error(
      "Calendar request failed (" +
        response.status +
        "). Check account consent and client registration.",
    );
  return response.json();
}
function tokens(account, params) {
  const body = new URLSearchParams({ ...params, client_id: account.clientId });
  if (account.provider === "google" && account.secret)
    body.set("client_secret", account.secret);
  return json(providers[account.provider].token, { method: "POST", body });
}
async function authorize(account, open) {
  const config = providers[account.provider];
  if (!Object.hasOwn(providers, account.provider) || !account.clientId)
    throw Error("Enter a desktop OAuth client ID.");
  const verifier = randomBytes(48).toString("base64url");
  const state = randomBytes(32).toString("base64url");
  const challenge = createHash("sha256").update(verifier).digest("base64url");
  let redirect;
  const code = await new Promise((resolve, reject) => {
    const listener = createServer({ requestTimeout: 10000 }, (req, res) => {
      const url = URL.parse(req.url, "http://127.0.0.1");
      if (!url) {
        res.writeHead(400);
        res.end();
        return;
      }
      if (
        req.method !== "GET" ||
        url.pathname !== "/" ||
        url.searchParams.get("state") !== state
      ) {
        res.writeHead(400);
        res.end();
        return;
      }
      res.writeHead(200, {
        "Content-Type": "text/plain",
        "Cache-Control": "no-store",
        "Referrer-Policy": "no-referrer",
      });
      const code = url.searchParams.get("code");
      res.end(
        "Return to Halo to check your calendar connection. You can close this tab.",
      );
      res.once("finish", () =>
        finish(code ? null : Error("Calendar access was declined."), code),
      );
    });
    const timer = setTimeout(
      () => finish(Error("Calendar sign-in timed out.")),
      180000,
    );
    function finish(error, code) {
      clearTimeout(timer);
      listener.close();
      listener.closeAllConnections();
      if (error) reject(error);
      else resolve(code);
    }
    listener.on("error", () => finish(Error("Calendar callback unavailable.")));
    listener.listen(0, "127.0.0.1", () => {
      redirect = "http://127.0.0.1:" + listener.address().port + "/";
      const params = new URLSearchParams({
        client_id: account.clientId,
        scope: config.scope,
        redirect_uri: redirect,
        response_type: "code",
        state,
        code_challenge: challenge,
        code_challenge_method: "S256",
        prompt:
          account.provider === "google"
            ? "consent select_account"
            : "select_account",
      });
      if (account.provider === "google") params.set("access_type", "offline");
      open(config.auth + "?" + params).catch(() =>
        finish(Error("Cannot open browser.")),
      );
    });
  });
  const grant = await tokens(account, {
    code,
    code_verifier: verifier,
    redirect_uri: redirect,
    grant_type: "authorization_code",
  });
  if (!grant.refresh_token)
    throw Error("No offline access. Check your organization’s consent policy.");
  return grant.refresh_token;
}
async function events(account, start, end, rotate) {
  const grant = await tokens(account, {
    grant_type: "refresh_token",
    refresh_token: account.refresh,
  });
  if (!grant.access_token) throw Error("Reconnect this calendar.");
  if (grant.refresh_token) await rotate(grant.refresh_token);
  const google = account.provider === "google";
  const base = google
    ? "https://www.googleapis.com/calendar/v3/calendars/" +
      encodeURIComponent(account.calendarId || "primary") +
      "/events"
    : "https://graph.microsoft.com/v1.0/me/" +
      (account.calendarId
        ? "calendars/" + encodeURIComponent(account.calendarId) + "/"
        : "") +
      "calendarView";
  const query = new URLSearchParams(
    google
      ? {
          timeMin: start,
          timeMax: end,
          singleEvents: "true",
          orderBy: "startTime",
          maxResults: "250",
          fields:
            "items(summary,start,end,hangoutLink,location,description,status),nextPageToken",
        }
      : {
          startDateTime: start,
          endDateTime: end,
          $top: "250",
          $select:
            "subject,start,end,isAllDay,isCancelled,location,onlineMeeting,body",
        },
  );
  const rows = [];
  let next = base + "?" + query;
  for (let page = 0; next && page < 5; page++) {
    if (new URL(next).origin !== new URL(base).origin)
      throw Error("Unexpected calendar host");
    const result = await json(next, {
      headers: { Authorization: "Bearer " + grant.access_token },
    });
    rows.push(
      ...(google ? result.items : result.value).map(normalize).filter(Boolean),
    );
    if (google) {
      query.set("pageToken", result.nextPageToken || "");
      next = result.nextPageToken ? base + "?" + query : null;
    } else next = result["@odata.nextLink"];
  }
  return rows;
}
module.exports = { meeting, normalize, authorize, events };
