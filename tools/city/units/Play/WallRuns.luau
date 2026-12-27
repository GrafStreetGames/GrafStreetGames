--!strict
-- Wall runs on both levels: two thin lines.
local Kit = require("../../kit")
local Layout = require("../../layout")

return function(k: Kit.Kit)
	local UP, runs, WAY = Layout.UP, Layout.runs, Layout.WAY
	local box = k.box
	for i, w in runs do
		for _, y in { 4, 11, UP + 4, UP + 11 } do
			local a, b = math.min(w.from, w.to), math.max(w.from, w.to)
			local o = { material = "Neon", solid = false, shadow = false }
			local p = if WAY[w.face][1] ~= 0
				then box("WallRuns", `W{i}`, w.at - 0.15, y, a, w.at + 0.15, y + 0.4, b, { 196, 140, 40 }, o)
				else box(
					"WallRuns",
					`W{i}`,
					a,
					y,
					w.at - 0.15,
					b,
					y + 0.4,
					w.at + 0.15,
					{ 196, 140, 40 },
					o
				)
			p:AddTag("WallRun")
		end
	end
end
