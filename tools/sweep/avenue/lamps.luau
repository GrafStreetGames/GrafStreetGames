--!strict
-- Street lamps on the walls of every block round the plaza: just above run height, so that no wall run meets them, with
-- a warm pool that falls on the wall and the road. Their own group, so that a front kit which redraws a wall keeps them.
local r = require("@lune/roblox")

local Shape = require("./shape")

local WARM = { 255, 200, 138 }
local HOOD = { 40, 40, 46 }
local LOW, HIGH = 47, 47.6
local EVERY = 36

-- Does a portal pad reach up here, at or near this place on the plan?
local function onPad(layout: any, x: number, z: number): boolean
	for _, pad in layout.pads() do
		if pad.y + pad.high < LOW - 1 then
			continue
		end
		for i = 1, #pad.points - 1 do
			local a, b = pad.points[i], pad.points[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			if (x - a[1] - t * dx) ^ 2 + (z - a[2] - t * dz) ^ 2 < 36 then
				return true
			end
		end
	end
	return false
end

return function(k: any, layout: any)
	for _, lot in layout.lots() do
		if lot.kind == "round" then
			continue
		end
		for _, face in Shape.faces(lot) do
			if face.w < 16 then
				continue
			end
			local n = math.max(1, math.floor(face.w / EVERY + 0.5))
			for i = 1, n do
				local x = -face.w / 2 + (i - 0.5) * face.w / n
				local at = (face.f * r.CFrame.new(x, 0, -1)).Position
				-- Not on the plaza's own fronts, nor over a pad.
				if at.X * at.X + at.Z * at.Z < 238 * 238 or onPad(layout, at.X, at.Z) then
					continue
				end
				local group = `{lot.id}/lamps`
				Shape.box(k, face.f, group, "lamp hood", x - 2.4, HIGH, -1.6, x + 2.4, HIGH + 0.5, 0, HOOD, {
					material = "Metal",
				})
				local head = Shape.box(
					k,
					face.f,
					group,
					"street lamp",
					x - 2,
					LOW + 0.2,
					-1.3,
					x + 2,
					HIGH,
					-0.2,
					WARM,
					{
						material = "Neon",
						solid = false,
						shadow = false,
					}
				)
				k.light(head, WARM, 44, 1.5)
			end
		end
	end
end
