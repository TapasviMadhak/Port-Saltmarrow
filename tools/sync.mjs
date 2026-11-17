// Pushes src/ into the open Roblox Studio place through the robloxstudio MCP HTTP endpoint.
//   node tools/sync.mjs            sync everything
//   node tools/sync.mjs server     sync only paths containing "server"
// Mapping (Rojo-style):
//   src/shared  -> ReplicatedStorage.Shared
//   src/server  -> ServerScriptService.Server
//   src/client  -> StarterPlayer.StarterPlayerScripts.Client
//   Foo.server.luau -> Script, Foo.client.luau -> LocalScript, Foo.luau -> ModuleScript, dir -> Folder
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { call } from "./mcp.mjs";

const ROOT = join(fileURLToPath(new URL(".", import.meta.url)), "..", "src");
const ROOTS = {
  shared: ["ReplicatedStorage", "Shared"],
  server: ["ServerScriptService", "Server"],
  client: ["StarterPlayer", "StarterPlayerScripts", "Client"],
};
const filter = process.argv[2];

function walk(dir) {
  const files = [];
  for (const entry of readdirSync(dir)) {
    const p = join(dir, entry);
    if (statSync(p).isDirectory()) files.push(...walk(p));
    else if (p.endsWith(".luau")) files.push(p);
  }
  return files;
}

function target(file) {
  const parts = relative(ROOT, file).split(sep);
  const base = ROOTS[parts.shift()];
  if (!base) return null;
  let leaf = parts.pop();
  let className = "ModuleScript";
  if (leaf.endsWith(".server.luau")) { className = "Script"; leaf = leaf.slice(0, -12); }
  else if (leaf.endsWith(".client.luau")) { className = "LocalScript"; leaf = leaf.slice(0, -12); }
  else leaf = leaf.slice(0, -5);
  return { path: [...base, ...parts, leaf], className };
}

const q = (s) => JSON.stringify(s); // JSON strings are valid Luau string literals for plain names

let ok = 0;
for (const file of walk(ROOT)) {
  const t = target(file);
  if (!t || (filter && !file.includes(filter))) continue;
  const [service, ...rest] = t.path;
  const leaf = rest.pop();
  const ensure = `
local node = game:GetService(${q(service)})
for _, n in ipairs({${rest.map(q).join(",")}}) do
  local c = node:FindFirstChild(n)
  if not c then c = Instance.new("Folder"); c.Name = n; c.Parent = node end
  node = c
end
local s = node:FindFirstChild(${q(leaf)})
if s and s.ClassName ~= ${q(t.className)} then s:Destroy(); s = nil end
if not s then s = Instance.new(${q(t.className)}); s.Name = ${q(leaf)}; s.Parent = node end
print("ok")`;
  const r = await call("execute_luau", { code: ensure });
  if (!r.includes('"success":true')) throw new Error(`ensure ${t.path.join(".")}: ${r}`);
  await call("set_script_source", { instancePath: "game." + t.path.join("."), source: readFileSync(file, "utf8") });
  ok++;
  console.log(`synced ${t.className.padEnd(12)} game.${t.path.join(".")}`);
}
console.log(`${ok} script(s) synced`);
