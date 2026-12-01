import { call } from "./mcp.mjs";

const choices = ["1", "2", "3", "4", "5", "6", "boat", "off"];
const wanted = process.argv[2];

if (!choices.includes(wanted)) {
  console.log(`usage: node tools/stage.mjs <${choices.join("|")}>`);
  process.exit(1);
}

const value = wanted === "off" ? "nil" : JSON.stringify(wanted);
const code = `game:GetService("ServerStorage"):SetAttribute("DevStartStage", ${value})
print(game:GetService("ServerStorage"):GetAttribute("DevStartStage"))`;
const reply = JSON.parse(await call("execute_luau", { code }));

if (!reply.success) {
  console.error(reply.error ?? reply.message ?? "Studio did not run the command (is a playtest still running?)");
  process.exit(1);
}
console.log(
  wanted === "off"
    ? "Press Play to start normally from the lobby."
    : `Press Play to start at stage ${wanted}. Run 'node tools/stage.mjs off' to go back to normal.`,
);
