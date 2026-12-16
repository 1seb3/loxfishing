--!strict
-- Two-phase loader shared by every place. Requires each ModuleScript in the
-- given folders, calls init() on all of them, then start() on all of them.

local Bootstrap = {}

type Module = {
	init: (() -> ())?,
	start: (() -> ())?,
}

function Bootstrap.run(label: string, folders: { Instance? })
	local loaded: { [string]: Module } = {}
	for _, folder in folders do
		if folder == nil then
			continue
		end
		for _, child in folder:GetChildren() do
			if child:IsA("ModuleScript") then
				assert(loaded[child.Name] == nil, `duplicate module name {child.Name}`)
				loaded[child.Name] = (require :: any)(child)
			end
		end
	end

	for _, mod in loaded do
		if mod.init then
			mod.init()
		end
	end
	for _, mod in loaded do
		if mod.start then
			task.spawn(mod.start)
		end
	end

	print(`[LoxFishing:{label}] started`)
end

return Bootstrap
