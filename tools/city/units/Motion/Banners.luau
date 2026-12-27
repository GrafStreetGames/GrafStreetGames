--!strict
-- Cloth banners on short arms high on the street walls, standing out from them so that one sees them swing when
-- looking along a street. Above reach, never solid, never before a gate or a wall-run face. _greybox art.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Site = require("./Site")

local CLOTHS = { { 62, 140, 148 }, { 214, 150, 70 }, { 236, 226, 204 }, { 176, 92, 80 } }
local STRIPES = { { 236, 226, 204 }, { 52, 62, 84 }, { 62, 140, 148 }, { 236, 226, 204 } }
local ARM = { 52, 60, 76 }
local MOST, APART = 40, 20

return function(k: Kit.Kit, site: Site.Site)
	local CF, V = k.CF, k.V
	local UP = Layout.UP
	local placed: { any } = {}

	local function marked(p: any): boolean
		for _, run in Layout.runs do
			local axis = if string.sub(run.face, 2) == "x" then p.X else p.Z
			local along = if string.sub(run.face, 2) == "x" then p.Z else p.X
			if math.abs(axis - run.at) < 5 and along > run.from - 8 and along < run.to + 8 then
				return true
			end
		end
		return Layout.spotZone(p.X, p.Z, 6, p.Y - 7, p.Y + 7)
	end

	-- A wall seen from (x, z) along `way`, and a banner on it if there is room.
	local function try(x: number, z: number, way: any): boolean
		local from = V.new(x, UP + 18, z)
		if site.hits(x, z, UP + 12, UP + 22, 0.3) then
			return false
		end
		local d = site.ray(from, way, 70)
		if not d or d < 4 then
			return false
		end
		local wall = from + way * d
		local out = -way
		local middle = wall + out * 3.6
		for _, other in placed do
			if (other - middle).Magnitude < APART then
				return false
			end
		end
		if marked(middle) or site.hits(middle.X, middle.Z, UP + 12.5, UP + 22.5, 1.2) then
			return false
		end
		-- The arm reaches back to the face.
		local reach = 0.6
		table.insert(placed, middle)
		local n = #placed
		local at = CF.lookAlong(wall + out * reach, out) -- -z comes out of the wall
		k.part("Alive", "banner arm", { 0.25, 0.25, 5.9 }, at * CF.new(0, 4.6, -2.4), ARM, {
			material = "Metal",
			solid = false,
			shadow = false,
		})
		local group = k.mover(
			"banner",
			at * CF.new(0, 4.5, -3),
			{ { "sway", Degrees = 3.5, Seconds = 3 + n % 4 * 0.45 } },
			{ range = 240, phase = n * 1.37 }
		)
		local cloth = { material = "Fabric", solid = false, shadow = false }
		k.part(group, "banner cloth", { 0.2, 9, 4.2 }, at * CF.new(0, -0.05, -3), CLOTHS[n % 4 + 1], cloth)
		k.part(group, "banner stripe", { 0.3, 1.6, 4.3 }, at * CF.new(0, 1.5, -3), STRIPES[n % 4 + 1], cloth)
		return true
	end
	-- Slides along the wall until a free place turns up.
	local function hang(x: number, z: number, way: any)
		local along = V.new(math.abs(way.Z), 0, math.abs(way.X))
		for _, s in { 0, 5, -5, 10, -10 } do
			if #placed >= MOST or try(x + along.X * s, z + along.Z * s, way) then
				return
			end
		end
	end

	local east, west = V.new(1, 0, 0), V.new(-1, 0, 0)
	for _, s in { -1, 1 } do
		-- The courts first, then the side streets and the long streets to the bases.
		for i = 0, 11 do
			local a = i / 12 * 2 * math.pi
			local way = V.new(math.cos(a), 0, math.sin(a))
			way = if math.abs(way.X) > math.abs(way.Z)
				then V.new(math.sign(way.X), 0, 0)
				else V.new(0, 0, math.sign(way.Z))
			hang(384 * s + 30 * math.cos(a), 30 * math.sin(a), way)
		end
		for z = -168, 168, 28 do
			hang(240 * s, z * s, if z % 56 == 0 then east else west)
		end
		for z = 150, 320, 34 do
			hang(0, z * s, if z % 68 == 14 then east else west)
		end
	end
	print(`  banners: {#placed}`)
end
