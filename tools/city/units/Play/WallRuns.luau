--!strict
-- Wall runs on both levels: two thin lines, and one marker per level that carries the WallRun tag.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local UP, runs, WAY = Layout.UP, Layout.runs, Layout.WAY
	local box = k.box
	for i, w in runs do
		local a, b = math.min(w.from, w.to), math.max(w.from, w.to)
		local n = WAY[w.face]
		local function strip(name, at, half, y0, y1, rgb, o)
			return if n[1] ~= 0
				then box("WallRuns", name, at - half, y0, a, at + half, y1, b, rgb, o)
				else box("WallRuns", name, a, y0, at - half, b, y1, at + half, rgb, o)
		end
		for _, y in { 4, 11, UP + 4, UP + 11 } do
			strip(`W{i}`, w.at, 0.12, y, y + 0.14, { 150, 100, 30 }, {
				material = "Neon",
				solid = false,
				shadow = false,
			})
		end
		-- Flat, flush, invisible and not solid: the building behind takes the run, the shots and the portals.
		for level, y0 in { under = 1, upper = UP + 1 } do
			local p = strip(`Run {i} {level}`, w.at + (n[1] + n[2]) * 0.1, 0.1, y0, y0 + 12, Palette.EDGE, {
				clear = 1,
				solid = false,
				shadow = false,
			})
			p:AddTag("WallRun")
			p:SetAttribute("Front", k.V.new(n[1], 0, n[2]))
			p:SetAttribute("Level", level)
		end
	end
end
