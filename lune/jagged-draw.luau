-- Draws what rockets do to a jagged wall, as text. Usage: lune run jagged-draw [seed]
local ChunkPlan = require("../src/shared/Destruction/ChunkPlan")
local Config = require("../src/shared/Config/Destruction")
local Jagged = require("../src/shared/Destruction/Jagged")
local Remnants = require("../src/shared/Destruction/Remnants")
local process = require("@lune/process")

local wall = { u0 = -13.5, u1 = 17, y0 = 0, y1 = 12.5 }
local seed = tonumber(process.args[1]) or 1
local boxes = { { x = wall.u0, y = 0, z = 0, sx = wall.u1 - wall.u0, sy = wall.y1, sz = 2 } }
for shot, u in { 0, 7, -7, 12 } do
	local plan = Jagged.plan(wall, u, 3, seed + shot, Config.jagged.shape)
	for _, c in plan.cuts do
		local out = {}
		for _, b in boxes do
			for _, k in
				ChunkPlan.subtract(
					b,
					{ x = c.u0, y = c.y0, z = -1, sx = c.u1 - c.u0, sy = c.y1 - c.y0, sz = 4 }
				)
			do
				table.insert(out, k)
			end
		end
		boxes = out
	end
	local rects = {}
	for _, b in boxes do
		table.insert(rects, { u0 = b.x, u1 = b.x + b.sx, y0 = b.y, y1 = b.y + b.sy })
	end
	local gone = Remnants.find(
		rects,
		{ { u0 = wall.u0, u1 = wall.u1, y0 = wall.y1, y1 = wall.y1 + 2 } },
		wall,
		Config.jagged.least
	)
	for _, c in gone do
		local out = {}
		for _, b in boxes do
			for _, k in
				ChunkPlan.subtract(
					b,
					{ x = c.u0, y = c.y0, z = -1, sx = c.u1 - c.u0, sy = c.y1 - c.y0, sz = 4 }
				)
			do
				table.insert(out, k)
			end
		end
		boxes = out
	end
	print(`after rocket {shot} at u={u}: {#boxes} boxes`)
	for row = wall.y1 - 0.25, 0, -1 do
		local line = ""
		for col = wall.u0, wall.u1 - 0.5, 0.5 do
			local solid = false
			for _, b in boxes do
				if col + 0.25 > b.x and col + 0.25 < b.x + b.sx and row > b.y and row < b.y + b.sy then
					solid = true
					break
				end
			end
			line ..= if solid then "#" else "."
		end
		print(line)
	end
end
