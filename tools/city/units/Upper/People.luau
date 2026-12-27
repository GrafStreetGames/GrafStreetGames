--!strict
-- Calm voxel people in pale coats, never team colours. Some stroll round the great opening (src/client/CityMotion/
-- Walkers moves them all), the others stand talking at shops, on the terraces and on the walk. No collision, no query.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")

local Person = require("./Person")

local UP, RING, TERRACE = Layout.UP, Layout.RING, Layout.TERRACE

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local CF, V = k.CF, k.V
	local person = Person(k)

	-- Strollers: one group each, so that they pass one another.
	local function stroll(cx: number, y: number, cz: number, r: number, a: number, speed: number)
		local turn = if speed > 0 then 1 else -1
		local q = rad(a)
		local x, z = cx + r * cos(q), cz + r * sin(q)
		-- A positive spin carries a point towards smaller angles, atan2(z, x).
		local way = V.new(sin(q), 0, -cos(q)) * turn
		local pose = CF.lookAlong(V.new(x, y + 0.02, z), way)
		-- Along a circle the angle grows with the distance, so a positive speed walks towards larger angles.
		local group = k.walker({
			Pivot = pose,
			Middle = V.new(cx, y + 0.02, cz),
			Radius = r,
			At = q * r,
			Speed = -speed,
		})
		person(group, pose, true)
	end
	for i = 0, 17 do
		local r = ({ 90, 93, 96 })[i % 3 + 1]
		local speed = if i % 2 == 0 then 3.4 + i % 3 * 0.5 else -(3.8 + i % 4 * 0.4)
		stroll(0, UP, 0, r, i * 20 + Lib.noise(i) * 9, speed)
	end
	for i = 0, 5 do
		-- One way and one pace: the free strip between the benches and the planters is narrow.
		stroll(0, RING, 0, 50.5, i * 60 + 17, 2.9)
	end
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			stroll(s * 384, UP, 0, 20 + i % 2 * 5, i * 72 + 11, if i % 2 == 0 then 3 else -3.4)
		end
	end

	-- Those who stand: in twos and threes, turned to each other.
	local groups = 0
	local function talk(x: number, y: number, z: number)
		groups += 1
		local n = 2 + (if groups % 4 == 0 then 1 else 0)
		for i = 1, n do
			local a = i / n * 2 * math.pi + groups
			local spot = V.new(x + 1.5 * cos(a), y, z + 1.5 * sin(a))
			local pose = CF.lookAt(spot, V.new(x, y, z))
			person(k.walker({ Pivot = pose, Phase = groups * 1.7 + i * 2.3 }), pose, false)
		end
	end
	for _, a in { 14, 76, 104, 166, 194, 256, 284, 346 } do
		talk(122 * cos(rad(a)), TERRACE, 122 * sin(rad(a)))
	end
	-- More where one walks most: before the shops, at the stair feet and round the courts.
	for _, s in { -1, 1 } do
		for _, p in
			{
				{ 16, 214 },
				{ -14, 190 },
				{ 58, 182 },
				{ -44, 262 },
				{ 8, 292 },
				{ 352, 22 },
				{ 410, -30 },
				{ 262, -40 },
			}
		do
			local x, z = s * p[1], s * p[2]
			if Layout.upperFree(x, z, 2) or Layout.court(x, z) < 34 then
				talk(x, UP, z)
			end
		end
	end
	for _, s in { -1, 1 } do
		for _, p in { { -40, 362 }, { 30, 330 }, { -24, 262 }, { 36, 196 }, { -34, 232 } } do
			local x, z = s * p[1], s * p[2]
			if Layout.upperFree(x, z, 3) then
				talk(x, UP, z)
			end
		end
		for _, p in { { 232, 26 }, { 300, -26 }, { 188, 62 } } do
			local x, z = s * p[1], s * p[2]
			if Layout.upperFree(x, z, 3) then
				talk(x, UP, z)
			end
		end
		talk(s * 200, 57.62, s * 6)
		talk(s * 199, 57.62, -s * 34)
	end
end
