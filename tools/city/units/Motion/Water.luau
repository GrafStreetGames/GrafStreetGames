--!strict
-- The channels below flow: short glints on the water light up one after the other round each ring.
local Kit = require("../../kit")

return function(k: Kit.Kit)
	local CF = k.CF
	local channels = {}
	for _, item in k.unit.Parent:GetDescendants() do
		if item.Name == "channel" and item:IsA("BasePart") then
			table.insert(channels, item)
		end
	end
	local PHASES, SECONDS = 6, 3
	local groups: { [string]: string } = {}
	for index, channel in channels do
		local p = channel.CFrame.Position
		local radius = math.floor(math.sqrt(p.X * p.X + p.Z * p.Z) + 0.5)
		local turn = math.deg(math.atan2(p.Z, p.X)) % 360
		local phase = math.floor(turn / 10) % PHASES
		local key = `{radius} {math.floor(p.Y)} {phase}`
		if not groups[key] then
			groups[key] = k.mover(
				"glint",
				CF.new(0, p.Y, 0),
				{ { "pulse", Seconds = SECONDS, Dim = 0 } },
				{ phase = -phase / PHASES * SECONDS, range = 260 }
			)
		end
		local top = channel.CFrame
			* CF.new(if index % 2 == 0 then 0.55 else -0.5, channel.Size.Y / 2 + 0.03, 0)
		k.part(groups[key], "glint", { 0.14, 0.04, 2.4 }, top, { 130, 216, 232 }, {
			material = "Neon",
			clear = 0.35,
			solid = false,
			shadow = false,
		})
	end
end
