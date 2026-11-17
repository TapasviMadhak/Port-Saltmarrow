// Minimal client for the robloxstudio MCP streamable-HTTP endpoint (stateless JSON-RPC).
export const ENDPOINT = process.env.ROBLOX_MCP_URL || "http://localhost:58741/mcp";

let id = 0;
export async function call(name, args) {
  const res = await fetch(ENDPOINT, {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json, text/event-stream" },
    body: JSON.stringify({ jsonrpc: "2.0", id: ++id, method: "tools/call", params: { name, arguments: args } }),
  });
  const text = await res.text();
  const line = text.split("\n").find((l) => l.startsWith("data: "));
  const msg = JSON.parse(line ? line.slice(6) : text);
  if (msg.error) throw new Error(`${name}: ${JSON.stringify(msg.error)}`);
  const out = msg.result?.content?.[0]?.text ?? "";
  if (msg.result?.isError) throw new Error(`${name}: ${out}`);
  return out;
}
