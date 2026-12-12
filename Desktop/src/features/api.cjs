const http = require("node:http");
const { randomBytes } = require("node:crypto");
const fs = require("node:fs");
function listen(tokenPath, route, port = 48620) {
  const token = fs.existsSync(tokenPath)
    ? fs.readFileSync(tokenPath, "utf8").trim()
    : randomBytes(32).toString("hex");
  if (!/^[0-9a-f]{64}$/.test(token)) throw Error("Invalid API token");
  if (process.platform !== "win32" && fs.existsSync(tokenPath))
    fs.chmodSync(tokenPath, 0o600);
  if (!fs.existsSync(tokenPath))
    fs.writeFileSync(tokenPath, token, { mode: 0o600, flag: "wx" });
  const server = http.createServer(
    { requestTimeout: 15000 },
    async (req, res) => {
      const send = (status, value) => {
        res.writeHead(status, {
          "content-type": "application/json",
          "cache-control": "no-store",
        });
        res.end(JSON.stringify(value));
      };
      if ("origin" in req.headers) return send(403, { error: "Origin denied" });
      if (req.url === "/v1/health" && req.method === "GET")
        return send(200, { ok: true, app: "Halo" });
      if (req.headers.authorization !== "Bearer " + token)
        return send(401, { error: "Unauthorized" });
      try {
        let body = "";
        req.setEncoding("utf8");
        for await (const chunk of req) {
          body += chunk;
          if (body.length > 1048576) return send(413, { error: "Too large" });
        }
        const url = new URL(req.url, "http://127.0.0.1");
        const result = await route(
          req.method + " " + url.pathname,
          body ? JSON.parse(body) : {},
          url.searchParams,
        );
        if (result === undefined)
          return send(404, { error: "Unknown endpoint" });
        send(200, result);
      } catch {
        send(400, { error: "Request failed" });
      }
    },
  );
  return server.listen(port, "127.0.0.1");
}
module.exports = { listen };
