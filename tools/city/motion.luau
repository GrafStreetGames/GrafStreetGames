--!strict
-- Writes the tag and attributes that the client runtime reads. Kinds, values and defaults: src/shared/Config/CityMotion.
local Config = require("../../src/shared/Config/CityMotion")

-- { "spin", Seconds = 30 }: the kind first, then only the values that differ from the defaults.
export type Move = { [any]: any }
export type Options = {
	phase: number?,
	range: number?,
	far: boolean?, -- always loaded: only for what must be seen from everywhere
}

local Motion = {}

function Motion.write(model: any, pivot: any, moves: { Move }, options: Options?)
	local o: Options = options or {}
	local kinds = {}
	for _, move in moves do
		local kind = move[1]
		local known = assert(Config.kinds[kind], `no motion called {kind}`)
		assert(not table.find(kinds, kind), `{model.Name}: {kind} twice in one group`)
		table.insert(kinds, kind)
		for key, value in move do
			if key == 1 then
				continue
			end
			assert(
				typeof(value) == typeof(known[key]),
				`{model.Name}: {kind} has no value {key} of this type`
			)
			model:SetAttribute(kind .. key, value)
		end
		if kind == "travel" then
			assert(Config.paths[move.Path], `{model.Name}: no path called {move.Path}`)
		elseif kind == "stage" then
			assert(Config.cycles[move.Cycle], `{model.Name}: no cycle called {move.Cycle}`)
		end
	end
	model:AddTag(Config.tag)
	model:SetAttribute("Motion", table.concat(kinds, ","))
	model:SetAttribute("Pivot", pivot)
	if o.phase then
		model:SetAttribute("Phase", o.phase)
	end
	if o.range then
		model:SetAttribute("Range", o.range)
	end
	if o.far then
		(model :: any).ModelStreamingMode = require("@lune/roblox").Enum.ModelStreamingMode.Persistent
	end
end

return Motion
