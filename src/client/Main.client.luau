-- THE client entry point. Every controller is a ModuleScript in ./Controllers with optional init()/start().
local Controllers = script.Parent:WaitForChild("Controllers", 10)

local loaded: { [string]: any } = {}
if Controllers then
	for _, child in Controllers:GetChildren() do
		if child:IsA("ModuleScript") then
			local ok, result = pcall(require, child)
			if ok then
				loaded[child.Name] = result
			else
				warn(`[Client] failed to load {child.Name}: {result}`)
			end
		end
	end
end

for name, controller in loaded do
	if typeof(controller) == "table" and typeof(controller.init) == "function" then
		local ok, err = pcall(controller.init)
		if not ok then
			warn(`[Client] {name}.init failed: {err}`)
		end
	end
end

for _, controller in loaded do
	if typeof(controller) == "table" and typeof(controller.start) == "function" then
		task.spawn(controller.start)
	end
end
