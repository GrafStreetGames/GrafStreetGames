--!strict
-- The open ground of the plaza out to 264: calm paving bands on the promenade, the ring walkway with its crescents
-- and bridges, the ring street and the wells down to the under streets.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Layout = require("../layout")
local RunWall = require("../parts/RunWall")

local V, CF = r.Vector3, r.CFrame

-- Outer radius of each band from 107 outwards, and its colour. Nothing stands proud: every top is at 28.
local BANDS = {
	{ to = 110, rgb = { 92, 90, 88 } },
	{ to = 126, rgb = { 158, 152, 141 } },
	{ to = 128, rgb = { 112, 106, 98 } },
	{ to = 146, rgb = { 148, 143, 134 } },
	{ to = 148, rgb = { 112, 106, 98 } },
	{ to = 162, rgb = { 158, 152, 141 } },
	{ to = 165, rgb = { 92, 90, 88 } },
	-- Under and between the ring buildings.
	{ to = 242, rgb = { 134, 130, 123 } },
	{ to = 264, rgb = { 82, 84, 90 }, asphalt = true },
}
local FLOOR = { 152, 146, 136 }
local BODY = { 132, 126, 116 }
local COPING = { 186, 180, 168 }
local WALL = { 58, 62, 72 }
local PAINT = { 196, 160, 84 }
local CRESCENT_TOP = { 150, 144, 132 }

local Ground = {}

local function bands(k: any)
	local r0 = 101
	for _, band in BANDS do
		local asphalt = (band :: any).asphalt
		for i = 0, 71 do
			local frame = Frame.at(nil, (i + 0.5) * 5)
			local w = Frame.chord(band.to, 5) / 2
			local name = if asphalt then "street" else "paving"
			-- A hair above the ceilings of the under layer, which end at 25.
			Frame.put(k, frame, "ground")(name, -w, 25.06, r0, w, 28, band.to, band.rgb, {
				material = if asphalt then "Asphalt" else "Concrete",
			})
			if asphalt then
				local paint = Frame.put(k, frame, "street")
				for _, at in { r0 + 3, band.to - 3.8 } do
					local half = Frame.chord(at, 5) / 2
					paint(
						"paint",
						-half,
						28,
						at,
						half,
						28.04,
						at + 0.8,
						PAINT,
						{ solid = false, shadow = false }
					)
				end
			end
		end
		r0 = band.to
	end
end

local function walkway(k: any)
	-- Four level bridges between the inner ring and the crescents, with a pale edge on each side.
	for _, a in { 45, 135, 225, 315 } do
		local put = Frame.put(k, Frame.at(nil, a), "walkway")
		put("deck", -4.6, 34, 61, 4.6, 36, 89, FLOOR)
		for _, side in { -1, 1 } do
			put("edge", side * 4.6, 33.6, 61, side * 5, 36, 89, COPING)
		end
	end
	for _, q in Layout.crescents() do
		for i = 1, q.n do
			local frame = Frame.at(nil, q.a0 + (i - 0.5) * q.step)
			local wide = Frame.chord(q.r1, q.step) / 2
			local put = Frame.put(k, frame, "walkway")
			-- One flush wall outside (the run wall), a dark body, a pale line where the top begins.
			put("crescent", -wide, 28, q.r0, wide, q.y - 1.2, q.r1, BODY)
			put("coping", -wide, q.y - 1.2, q.r0, wide, q.y - 0.4, q.r1, COPING)
			put("crescent top", -wide, q.y - 0.4, q.r0, wide, q.y, q.r1, CRESCENT_TOP)
			if q.wall then
				put("parapet", -wide, q.y, q.r1 - 1.2, wide, q.y + 3, q.r1, BODY)
				put("coping", -wide, q.y + 3, q.r1 - 1.2, wide, q.y + 3.4, q.r1, COPING)
				RunWall.mark(k, frame * CF.new(0, 28, q.r1) * CF.Angles(0, math.pi, 0), wide * 2 - 0.4, 0)
			end
		end
		local mid = (q.r0 + q.r1) / 2
		for _, ramp in q.ramps do
			-- A ramp 24 long that ends on the crescent's end, coming along the ring.
			local edge = q.a0 + ramp * q.n * q.step
			local way = if ramp == 0 then 1 else -1
			local a = math.rad(edge)
			local top = V.new(mid * math.cos(a), 28, mid * math.sin(a))
			local climb = V.new(-math.sin(a), 0, math.cos(a)) * way
			local frame = CF.lookAt(top - climb * 24, top - climb * 25)
			Frame.wedge(k, frame, "walkway", "ramp", V.new(14, 8, 24), CF.new(0, 4, 12), CRESCENT_TOP)
		end
	end
end

local function wells(k: any)
	for _, well in Layout.wells() do
		local foot, head = V.new(well.foot[1], 0, well.foot[2]), V.new(well.head[1], 0, well.head[2])
		local way = head - foot
		local frame = CF.lookAt(foot, foot - way)
		Frame.stair(k, frame, "wells", 28, way.Magnitude, 14, FLOOR)
		local put = Frame.put(k, frame, "wells")
		put("under floor", -9, -2, -14, 9, -0.05, 2, BODY)
		for _, side in { -1, 1 } do
			put("parapet", side * 7, 28, 0, side * 8.2, 31, way.Magnitude - 12, BODY)
			put("coping", side * 7, 31, 0, side * 8.2, 31.4, way.Magnitude - 12, COPING)
		end
	end
end

function Ground.build(k: any)
	bands(k)
	-- The closing wall round the under layer.
	for i = 0, 71 do
		local frame = Frame.at(nil, (i + 0.5) * 5)
		local wide = Frame.chord(314, 5) / 2
		Frame.put(k, frame, "closing wall")("closing wall", -wide, -30, 310, wide, 25, 314, WALL)
	end
	walkway(k)
	wells(k)
end

return Ground
