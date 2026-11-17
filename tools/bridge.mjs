// Local relay for the in-game Studio bridge (src/server/Systems/StudioBridge.luau).
//   node tools/bridge.mjs serve            run the relay on :58790 (keep it running in the background)
//   node tools/bridge.mjs send <command>    queue a command for the running playtest and print the reply
//                                           (any F8 dev command, plus "status" and "stop")
//   node tools/bridge.mjs log [n] [filter]  print the last n log lines (default 80); filter = error|warn
//   node tools/bridge.mjs clear             clear the stored log
// Logs are kept in memory and appended to tools/.bridge/playtest.log.
import { appendFileSync, mkdirSync } from "node:fs";
import { createServer } from "node:http";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const PORT = 58790;
const BASE = `http://localhost:${PORT}`;
const LOG_DIR = join(fileURLToPath(new URL(".", import.meta.url)), ".bridge");
const LOG_FILE = join(LOG_DIR, "playtest.log");

const [cmd = "serve", ...args] = process.argv.slice(2);

function readBody(req) {
  return new Promise((resolve) => {
    let data = "";
    req.on("data", (c) => (data += c));
    req.on("end", () => resolve(data));
  });
}

function serve() {
  mkdirSync(LOG_DIR, { recursive: true });
  const lines = [];
  const queue = [];
  const results = new Map();
  let nextId = 1;
  let lastGamePoll = 0;

  const server = createServer(async (req, res) => {
    const url = new URL(req.url, BASE);
    const body = await readBody(req);
    const json = (code, obj) => {
      res.writeHead(code, { "Content-Type": "application/json" });
      res.end(obj === undefined ? "" : JSON.stringify(obj));
    };
    try {
      // ---- from the game ----
      if (req.method === "POST" && url.pathname === "/log") {
        for (const e of JSON.parse(body)) {
          const line = `${new Date().toISOString().slice(11, 19)} ${e.kind.padEnd(5)} ${e.msg}`;
          lines.push({ kind: e.kind, line });
          appendFileSync(LOG_FILE, line + "\n");
        }
        if (lines.length > 5000) lines.splice(0, lines.length - 5000);
        return json(200, { ok: true });
      }
      if (req.method === "GET" && url.pathname === "/cmd") {
        lastGamePoll = Date.now();
        const next = queue.shift();
        return next ? json(200, next) : json(200, undefined);
      }
      if (req.method === "POST" && url.pathname === "/result") {
        const r = JSON.parse(body);
        results.set(r.id, r.text);
        return json(200, { ok: true });
      }
      // ---- from the CLI ----
      if (req.method === "POST" && url.pathname === "/enqueue") {
        const id = nextId++;
        queue.push({ id, line: JSON.parse(body).line });
        return json(200, { id });
      }
      if (req.method === "GET" && url.pathname === "/result") {
        const id = Number(url.searchParams.get("id"));
        return results.has(id) ? json(200, { text: results.get(id) }) : json(200, { pending: true });
      }
      if (req.method === "GET" && url.pathname === "/log") {
        const n = Number(url.searchParams.get("n") ?? 80);
        const filter = url.searchParams.get("filter");
        const pick = filter ? lines.filter((l) => l.kind === filter || (filter === "warn" && l.kind === "error")) : lines;
        return json(200, { gameConnected: Date.now() - lastGamePoll < 3000, lines: pick.slice(-n).map((l) => l.line) });
      }
      if (req.method === "POST" && url.pathname === "/clear") {
        lines.length = 0;
        return json(200, { ok: true });
      }
      json(404, { error: "not found" });
    } catch (e) {
      json(500, { error: String(e) });
    }
  });
  server.listen(PORT, "127.0.0.1", () => console.log(`bridge relay listening on ${BASE}`));
}

async function send(line) {
  const { id } = await (await fetch(`${BASE}/enqueue`, { method: "POST", body: JSON.stringify({ line }) })).json();
  for (let i = 0; i < 40; i++) {
    await new Promise((r) => setTimeout(r, 250));
    const r = await (await fetch(`${BASE}/result?id=${id}`)).json();
    if (!r.pending) return console.log(r.text);
  }
  console.log("no reply after 10s - is a playtest running with StudioBridge connected?");
}

async function log(n = 80, filter) {
  const q = new URLSearchParams({ n: String(n) });
  if (filter) q.set("filter", filter);
  const r = await (await fetch(`${BASE}/log?${q}`)).json();
  console.log(`[game ${r.gameConnected ? "connected" : "NOT connected"}]`);
  console.log(r.lines.join("\n"));
}

if (cmd === "serve") serve();
else if (cmd === "send") await send(args.join(" "));
else if (cmd === "log") await log(args[0] ?? 80, args[1]);
else if (cmd === "clear") await fetch(`${BASE}/clear`, { method: "POST" });
else {
  console.error("commands: serve | send <command> | log [n] [error|warn] | clear");
  process.exit(1);
}
