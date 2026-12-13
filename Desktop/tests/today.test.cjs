const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const {
  meeting,
  normalize,
  authorize,
  events,
} = require("../src/features/calendar.cjs");
test("meeting buttons only accept supported HTTPS hosts", () => {
  for (const [name, url] of [
    ["Meet", "https://meet.google.com/abc"],
    ["Teams", "https://teams.microsoft.com/l/meetup-join/abc"],
    ["Zoom", "https://work.zoom.us/j/123"],
    ["Webex", "https://work.webex.com/meet/alice"],
  ]) {
    assert.deepEqual(meeting("Other https://example.com. Join " + url), {
      url,
      name,
    });
  }
  for (const url of [
    "https://example.com/zoom.us",
    "https://zoom.us.example.org/j/123",
    "https://alice@meet.google.com/test",
    "http://teams.microsoft.com/meet/test",
    "https://fakewebex.com/meet/123",
  ])
    assert.equal(meeting(url), undefined);
});
test("normalize time zones, all-day dates and cancellations", () => {
  assert.equal(normalize({ status: "cancelled" }), null);
  assert.equal(normalize({ isCancelled: true }), null);
  const event = normalize({
    subject: "Daily sync",
    start: { dateTime: "2026-12-14T11:30:00.0000000", timeZone: "UTC" },
    end: { dateTime: "2026-12-14T12:00:00.0000000", timeZone: "UTC" },
    body: {
      content: '<a href="https://teams.microsoft.com/meet/demo">link</a>',
    },
  });
  assert.equal(event.start, Date.parse("2026-12-14T11:30:00Z"));
  assert.equal(event.link.name, "Teams");
  const day = normalize({
    summary: "Holiday",
    start: { date: "2026-12-15" },
    end: { date: "2026-12-16" },
  });
  assert.equal(day.allDay, true);
  assert.equal(new Date(day.start).getDate(), 15);
});
test("OAuth callback validates state and uses PKCE without sending secrets to browser", async (t) => {
  const localFetch = global.fetch;
  for (const provider of ["google", "microsoft"]) {
    let challenge;
    const account = {
      provider,
      clientId: "fixture",
      secret: provider === "google" ? "local-only" : "",
    };
    t.mock.method(global, "fetch", async (url, { body, redirect }) => {
      assert.equal(
        new URL(url).hostname,
        provider === "google"
          ? "oauth2.googleapis.com"
          : "login.microsoftonline.com",
      );
      assert.equal(redirect, "error");
      assert.equal(
        crypto
          .createHash("sha256")
          .update(body.get("code_verifier"))
          .digest("base64url"),
        challenge,
      );
      return Response.json({ refresh_token: "fixture" });
    });
    const result = await authorize(account, async (raw) => {
      const url = new URL(raw),
        q = url.searchParams;
      assert.equal(q.get("code_challenge_method"), "S256");
      assert.equal(q.has("client_secret"), false);
      challenge = q.get("code_challenge");
      const callback = new URL(q.get("redirect_uri"));
      assert.equal(callback.hostname, "127.0.0.1");
      callback.searchParams.set("code", "fixture");
      assert.equal((await localFetch(callback)).status, 400);
      callback.searchParams.set("state", q.get("state"));
      assert.equal((await localFetch(callback)).status, 200);
    });
    assert.equal(result, "fixture");
    t.mock.restoreAll();
  }
});
test("both accounts retrieve recurring instances, follow pagination, and rotate refresh tokens", async (t) => {
  const start = "2026-12-14T00:00:00Z",
    end = "2026-12-15T00:00:00Z";
  for (const provider of ["google", "microsoft"]) {
    let pages = 0,
      rotated;
    const google = provider === "google";
    t.mock.method(global, "fetch", async (raw, opts) => {
      const url = new URL(raw);
      if (opts.method === "POST") {
        assert.equal(opts.body.get("refresh_token"), provider);
        return Response.json({
          access_token: provider,
          refresh_token: "replacement",
        });
      }
      assert.equal(opts.headers.Authorization, "Bearer " + provider);
      assert.equal(
        url.hostname,
        google ? "www.googleapis.com" : "graph.microsoft.com",
      );
      if (google) assert.equal(url.searchParams.get("singleEvents"), "true");
      else assert.match(url.pathname, /calendarView/);
      pages++;
      const item = {
        start: { dateTime: start },
        end: { dateTime: end },
        summary: provider,
      };
      return Response.json(
        google
          ? { items: [item], nextPageToken: pages === 1 ? "next" : undefined }
          : {
              value: [item],
              "@odata.nextLink":
                pages === 1
                  ? "https://graph.microsoft.com/v1.0/me/calendarView?skip=2"
                  : undefined,
            },
      );
    });
    const items = await events(
      { provider, clientId: "fixture", refresh: provider },
      start,
      end,
      (value) => {
        rotated = value;
      },
    );
    assert.equal(items.length, 2);
    assert.equal(items[0].title, provider);
    assert.equal(rotated, "replacement");
    t.mock.restoreAll();
  }
});
