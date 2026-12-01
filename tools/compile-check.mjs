import fs from "node:fs";
import p from "node:path";
import { call } from "./mcp.mjs";

const w = (d) =>
  fs.readdirSync(d).flatMap((e) => {
    const f = p.join(d, e);
    return fs.statSync(f).isDirectory() ? w(f) : f.endsWith(".luau") ? [f] : [];
  });

const files = [...w("src"), ...w("tools")];
const bad = [];
for (const f of files) {
  const src = fs.readFileSync(f, "utf8");
  const code = `local fn, err = loadstring(${JSON.stringify(src)})\nprint(fn and "COMPILED" or tostring(err))`;
  const r = await call("execute_luau", { code });
  if (!r.includes("COMPILED")) bad.push(f + " " + r.slice(0, 200));
}
console.log(files.length, "checked; bad:", bad);
