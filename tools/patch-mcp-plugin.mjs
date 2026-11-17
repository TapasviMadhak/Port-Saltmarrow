// Patches the installed robloxstudio-mcp Studio plugin so it also connects from play sessions.
//
// Why: Studio loads a fresh copy of every plugin into the play-server and play-client DataModels.
// The stock plugin only connects when its Connect button is clicked, so those copies never register
// with the MCP server -> no "server"/"client-N" targets, and the stock playtest output/stop path
// (which assumes edit and play share one LogService) never sees the game's output.
// With this patch, play-session copies auto-connect; tools/playtest.mjs then reads logs from and
// stops the test through the play server directly.
//
// Idempotent. Backs up the original once to %LOCALAPPDATA%\Roblox\MCPPlugin.original.rbxmx
// (outside the Plugins folder so Studio doesn't load it twice). Restart Studio after patching.
// Re-run after reinstalling/updating the plugin.
import { copyFileSync, existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const robloxDir = join(process.env.LOCALAPPDATA, "Roblox");
const pluginPath = join(robloxDir, "Plugins", "MCPPlugin.rbxmx");
const backupPath = join(robloxDir, "MCPPlugin.original.rbxmx");
const MARKER = "-- [patched] auto-connect play sessions";
const ANCHOR = /Communication\.checkForUpdates\(\)\r?\n/;
const PATCH = `${MARKER}
if game:GetService("RunService"):IsRunMode() then
	task.defer(function()
		Communication.activatePlugin(State.getActiveTabIndex())
		task.wait(0.5)
		elements.screenGui.Enabled = false
	end)
end
`;

let source = readFileSync(pluginPath, "utf8");
if (source.includes(MARKER)) {
  console.log("already patched:", pluginPath);
  process.exit(0);
}
const match = ANCHOR.exec(source); // the main Script's last line; file may use CRLF
if (!match) {
  console.error("anchor not found - plugin version changed; patch manually");
  process.exit(1);
}
if (!existsSync(backupPath)) {
  copyFileSync(pluginPath, backupPath);
  console.log("backup:", backupPath);
}
const eol = match[0].endsWith("\r\n") ? "\r\n" : "\n";
const end = match.index + match[0].length;
source = source.slice(0, end) + PATCH.replace(/\n/g, eol) + source.slice(end);
writeFileSync(pluginPath, source);
console.log("patched:", pluginPath, "- restart Roblox Studio to load it");
