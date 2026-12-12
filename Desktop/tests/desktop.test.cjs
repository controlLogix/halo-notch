const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs"),
  path = require("node:path"),
  os = require("node:os");
const { once } = require("node:events");
const {
  ask,
  request,
  extract,
  expand,
  execute,
} = require("../src/features/clients.cjs");
const { listen } = require("../src/features/api.cjs");
test("provider contracts preserve images and text separately", () => {
  for (const provider of ["Claude", "Grok", "Codex"]) {
    const plain = request(provider, "test", null, "key");
    assert.equal(plain.body.messages[0].content, "test");
    const r = request(provider, "explain", "AQID", "key", "custom");
    assert.equal(r.body.model, "custom");
    assert.equal(
      r.body.messages[0].content[0].type,
      provider === "Claude" ? "image" : "image_url",
    );
    assert.equal(r.body.messages[0].content[1].text, "explain");
    assert.match(r.url, /^https:/);
  }
});
test("no automatic provider or API fallback", async () => {
  await assert.rejects(
    ask(
      { provider: "Grok", api: true, text: "hi" },
      "",
      new AbortController().signal,
    ),
    /key/,
  );
  await assert.rejects(
    ask(
      { provider: "Grok", text: "hi", image: "data:image/jpeg;base64,AQID" },
      "",
      new AbortController().signal,
    ),
    /Grok API/,
  );
});
test("extension templates expand once and preserve JSON", () => {
  assert.deepEqual(
    expand(
      { a: ["{{input}}", "{{clipboard}}", "{{secret:x}}"] },
      "{{secret:x}}",
      '"test"',
      { x: "a" },
    ),
    { a: ["{{secret:x}}", '"test"', "a"] },
  );
  assert.throws(() => expand("{{secret:a}}", "", "", {}));
  assert.equal(
    extract(
      { items: [{ type: "text", text: "one" }, { type: "skip" }] },
      "items[type=text].text",
    ),
    "one",
  );
  assert.equal(
    extract({ projects: [{ name: "a" }, { name: "b" }] }, "projects[*].name"),
    "a\nb",
  );
});
test("CLI uses literal stdin, supports cancellation and sanitizes failures", async () => {
  const controller = new AbortController();
  const text = '{{secret:key}} "$test"';
  assert.equal(
    await execute(
      process.execPath,
      ["-e", "process.stdin.pipe(process.stdout)"],
      text,
      os.tmpdir(),
      controller.signal,
    ),
    text,
  );
  const pending = execute(
    process.execPath,
    ["-e", "setTimeout(()=>{},20000)"],
    "",
    os.tmpdir(),
    controller.signal,
  );
  controller.abort();
  await assert.rejects(pending, /Stopped/);
});
test("API accepts only authorized loopback traffic without Origin", async (t) => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), "halo-api-test-")),
    file = path.join(folder, "token");
  const server = listen(file, async (cmd, body) => ({ cmd, body }), 0);
  t.after(() => {
    server.close();
    fs.rmSync(folder, { recursive: true, force: true });
  });
  await once(server, "listening");
  const url = "http://127.0.0.1:" + server.address().port + "/v1/open";
  const headers = { Authorization: "Bearer " + fs.readFileSync(file, "utf8") };
  assert.equal((await fetch(url)).status, 401);
  assert.equal(
    (await fetch(url, { headers: { ...headers, Origin: "null" } })).status,
    403,
  );
  assert.deepEqual(
    await (
      await fetch(url, { method: "POST", headers, body: '{"tab":"ask"}' })
    ).json(),
    { cmd: "POST /v1/open", body: { tab: "ask" } },
  );
});
test("client environments exclude unrelated tokens and protected clips", () => {
  const {
    childEnvironment,
    protectedFormats,
  } = require("../src/features/clients.cjs");
  assert.deepEqual(
    childEnvironment({
      Path: "test",
      ANTHROPIC_API_KEY: "fixture",
      OPENAI_API_KEY: "fixture",
      GH_TOKEN: "fixture",
      NODE_OPTIONS: "fixture",
      UNRELATED: "fixture",
    }),
    { Path: "test" },
  );
  assert.equal(protectedFormats(["text/plain"]), false);
  assert.equal(
    protectedFormats([
      "text/plain",
      "ExcludeClipboardContentFromMonitorProcessing",
    ]),
    true,
  );
});
