-- THE server entry point. Every system is a ModuleScript in ./Systems exposing optional init()/start().
-- Phase 1: init() every system (wire signals, create state). Phase 2: start() every system (loops).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net")) -- creates every remote before any system runs

local Systems = script.Parent:WaitForChild("Systems")

local loaded: { [string]: any } = {}
for _, child in Systems:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, result = pcall(require, child)
		if ok then
			loaded[child.Name] = result
		else
			warn(`[Server] failed to load {child.Name}: {result}`)
		end
	end
end

for name, system in loaded do
	if typeof(system) == "table" and typeof(system.init) == "function" then
		local ok, err = pcall(system.init)
		if not ok then
			warn(`[Server] {name}.init failed: {err}`)
		end
	end
end

for _, system in loaded do
	if typeof(system) == "table" and typeof(system.start) == "function" then
		task.spawn(system.start)
	end
end

local names = {}
for name in loaded do
	table.insert(names, name)
end
table.sort(names)
print(`[Server] {#names} systems ready: {table.concat(names, ", ")}`)
