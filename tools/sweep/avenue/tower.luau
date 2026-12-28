--!strict
-- The round tower in a bend: a round lobby two storeys high with a gallery, under a closed shaft.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Shape = require("./shape")

local V, CF = r.Vector3, r.CFrame
local GOLD, LAMP = { 172, 132, 76 }, { 255, 220, 172 }
local FLOOR, STONE = { 76, 70, 68 }, { 44, 44, 52 }

return function(k: any, lot: any, tone: any)
	local c, radius = lot.c, lot.r
	local group = `{lot.id}/1`
	local wide = Frame.chord(radius, 10)
	local doors = {
		[0] = true,
		[1] = true,
		[9] = true,
		[10] = true,
		[18] = true,
		[19] = true,
		[27] = true,
		[28] = true,
	}
	for i = 0, 35 do
		local f = Frame.at(c, i * 10) * CF.new(0, 0, radius) * CF.Angles(0, math.pi, 0)
		local h = wide / 2
		local function box(name, x0, y0, z0, x1, y1, z1, rgb, o: any?)
			return Shape.box(k, f, group, name, x0, y0, z0, x1, y1, z1, rgb, o)
		end
		box("header", -h, 54, 0, h, 58, 2, tone.wall)
		if doors[i] then
			Shape.glass(k, f, group, -h, h, 42, 54)
			box("door head", -h, 40, 0, h, 42, 2, GOLD)
		elseif i % 3 == 2 then
			box("pier", -h, 28, 0, h, 54, 2, tone.wall)
		else
			box("sill", -h, 28, 0, h, 31, 2, tone.wall)
			Shape.glass(k, f, group, -h, h, 31, 54)
		end
	end
	-- Gallery, two stairs up to it from the middle, and the ceiling.
	Frame.deck(k, c, 27, radius - 2, 0, 10, 36, 42, 42, group, FLOOR)
	for _, a in { 45, 225 } do
		local f = Frame.at(c, a) * CF.new(0, 28, 9)
		Frame.stair(k, f, group, 14, 18, 9, FLOOR)
	end
	for i = 0, 35 do
		local a = i * 10
		if math.abs((a % 180) - 45) > 9 then
			local f = Frame.at(c, a)
			local half = Frame.chord(27.4, 10) / 2
			Shape.box(k, f, group, "parapet", -half, 42, 27, half, 45.4, 27.8, GOLD, { material = "Metal" })
		end
	end
	for i = 0, 17 do
		local f = Frame.at(c, i * 10)
		local half = wide / 2
		Shape.box(
			k,
			f,
			group,
			"ceiling",
			-half,
			56 + (i % 2) * 0.02,
			-radius + 1,
			half,
			59,
			radius - 1,
			STONE
		)
	end
	-- The core, a desk ring and the hanging ring of light: the one large thing.
	for i = 0, 8 do
		local f = Frame.at(c, i * 20)
		local half = Frame.chord(6, 20) / 2
		Shape.box(k, f, group, "core", -half, 28, -6, half, 56, 6, STONE, { material = "SmoothPlastic" })
	end
	for i = 0, 35 do
		local f = Frame.at(c, i * 10)
		local half = Frame.chord(16, 10) / 2
		local ring = Shape.box(k, f, group, "ring light", -half, 49, 15.6, half, 49.3, 16, LAMP, {
			material = "Neon",
			solid = false,
			shadow = false,
		})
		Shape.box(
			k,
			f,
			group,
			"ring",
			-half,
			49.3,
			15.4,
			half,
			51,
			16.2,
			GOLD,
			{ material = "Metal", solid = false }
		)
		if i % 6 == 0 then
			k.light(ring, LAMP, 36, 1.4)
		end
	end

	-- The closed shaft above: dark glass, gold fins, a few broad bands and a stepped crown.
	local function drum(name, rr, y0, y1, rgb, o: any?)
		local half = Frame.chord(rr, 10) / 2
		for i = 0, 17 do
			Shape.box(
				k,
				Frame.at(c, i * 10),
				group,
				name,
				-half,
				y0,
				-rr,
				half,
				y1 - (i % 2) * 0.02,
				rr,
				rgb,
				o
			)
		end
	end
	local top = lot.top
	drum("shaft", radius - 2, 59, top - 30, { 44, 58, 80 }, { material = "SmoothPlastic", shine = 0.18 })
	for _, y in { 59, 104, 176, 260, 344 } do
		if y < top - 50 then
			drum("band", radius, y, y + 7, tone.wall)
		end
	end
	drum("band", radius, top - 34, top - 24, tone.wall)
	drum("crown", radius - 9, top - 24, top, tone.trim)
	for i = 0, 11 do
		Shape.box(
			k,
			Frame.at(c, i * 30),
			group,
			"fin",
			-0.8,
			59,
			radius - 2.4,
			0.8,
			top - 24,
			radius + 0.15,
			GOLD,
			{ material = "Metal" }
		)
	end
end
