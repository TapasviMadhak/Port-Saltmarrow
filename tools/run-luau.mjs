// Runs local .luau file(s) inside Studio (plugin/edit context) and prints their output.
//   node tools/run-luau.mjs tools/harbor/verify.luau
//   node tools/run-luau.mjs tools/harbor/lib.luau tools/harbor/zone1.luau   (files are concatenated)
// Concatenation lets a shared helper library prefix each zone script while keeping every MCP call
// small enough not to time out.
import { readFileSync } from "node:fs";
import { call } from "./mcp.mjs";

const files = process.argv.slice(2);
if (files.length === 0) {
  console.error("usage: node tools/run-luau.mjs <file.luau> [more.luau ...]");
  process.exit(1);
}
// Each file runs in its own do-block scope except the first (the library), whose locals stay visible.
const [first, ...rest] = files.map((f) => readFileSync(f, "utf8"));
const code = [first, ...rest.map((src) => `do\n${src}\nend`)].join("\n");
const out = await call("execute_luau", { code });
const parsed = JSON.parse(out);
for (const line of parsed.output ?? []) console.log(line);
if (!parsed.success) {
  console.error(parsed.error ?? parsed.message ?? out);
  process.exit(1);
}
