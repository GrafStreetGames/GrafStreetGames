--!strict
-- Light on the walls of every block round the plaza, just above run height, so that no wall run meets it: by turns a
-- slim cool street lamp and a thin tube in the company's colour. Warm light is left to the shops and doors. Their own group, so that a front kit which redraws a wall keeps them.
local r = require("@lune/roblox")

local Shape = require("./shape")
local Signs = require("./signs")

local COOL = { 206, 224, 255 }
local LOW = 46.4
local EVERY = 56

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
	local turn = 0
	for _, lot in layout.lots() do
		if lot.kind == "round" then
			continue
		end
		local _, tube = Signs.company(lot.id)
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
				turn += 1
				local company = turn % 2 == 0
				local long = if company then math.min(9, face.w / n / 2 - 3) else 1.6
				local rgb = if company then tube else COOL
				local head = Shape.box(
					k,
					face.f,
					`{lot.id}/lamps`,
					if company then "company line" else "street lamp",
					x - long,
					LOW,
					-0.5,
					x + long,
					LOW + 0.24,
					-0.1,
					rgb,
					{ material = "Neon", solid = false, shadow = false }
				)
				k.light(head, rgb, if company then 28 else 40, if company then 1 else 0.8)
			end
		end
	end
end
