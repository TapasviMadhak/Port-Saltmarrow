// Full rebuild of workspace.SaltmarrowMap in the open Studio place, then verification.
//   node tools/harbor/build.mjs            base + every zone + backdrop + boundary + verify
//   node tools/harbor/build.mjs zone3      only the named step(s), then verify
// Each step is its own MCP call (lib.luau is prefixed to it), so no call is large enough to time out.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { call } from "../mcp.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const ALL = ["base", "lighting", "zone1", "zone2", "zone3", "zone4", "zone5", "zone6", "backdrop", "lobby", "supplies", "daylight", "boundary"];
const wanted = process.argv.slice(2);
const steps = wanted.length ? wanted : ALL;
// lights are switched off by daylight.luau, so rerun it whenever a zone or the backdrop is rebuilt
if (steps.some((s) => /^(zone|backdrop|lobby)/.test(s)) && !steps.includes("daylight")) steps.push("daylight");
const lib = readFileSync(join(here, "lib.luau"), "utf8");

async function run(name, withLib) {
  const src = readFileSync(join(here, name + ".luau"), "utf8");
  const code = withLib ? `${lib}\ndo\n${src}\nend` : src;
  const parsed = JSON.parse(await call("execute_luau", { code }));
  for (const line of parsed.output ?? []) console.log(line);
  if (!parsed.success) {
    console.error(`STEP ${name} FAILED: ${parsed.error ?? parsed.message ?? "unknown error"}`);
    process.exit(1);
  }
}

for (const step of steps) {
  console.log(`== ${step}`);
  await run(step, step !== "verify" && step !== "heightmap");
}
if (!steps.includes("verify") && !steps.includes("heightmap")) {
  console.log("== verify");
  await run("verify", false);
}
