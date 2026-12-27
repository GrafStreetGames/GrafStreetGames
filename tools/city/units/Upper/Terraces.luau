--!strict
-- The raised terraces (plinth, cabled ledge, light line, coping, rails), the high walk between them, the elevated walk
-- that sweeps past on two sides from tower to tower. The courts of the objectives A and C are in Courts.luau.
local Courts = require("./Courts")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Rails = require("../../../look/rails")

local UP, TERRACE = Layout.UP, Layout.TERRACE

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local R_T0, R_T1 = Layout.R_T0, Layout.R_T1
	local part, box, cells, curve, CF = k.part, k.box, k.cells, k.curve, k.CF
	local rails = k.look("Rails")

	local function on(r: number, a: number, y: number): { number }
		return { r * cos(rad(a)), y, r * sin(rad(a)) }
	end
	local function polar(r: number, a: number, y: number)
		local q = rad(a)
		return CF.new(r * cos(q), y, r * sin(q)) * CF.Angles(0, -q, 0)
	end
	local function arc(r: number, a0: number, a1: number, y: number, list: { { number } }?): { { number } }
		local points = list or {}
		local n = math.max(1, math.ceil(math.abs(a1 - a0) / 14))
		for i = 0, n do
			table.insert(points, on(r, a0 + (a1 - a0) * i / n, y))
		end
		return points
	end

	local joinsAtHighEnd = { [0] = true, [180] = true } -- the high walk leaves at +28 degrees there, else at -28
	for _, a in Layout.BRIDGES do
		cells(2, -136, -136, 136, 136, function(x, z)
			local d, o = Layout.radius(x, z), Layout.off(x, z, a)
			return d > R_T0 + 1.5 and d < R_T1 - 1.5 and o < 27.4 and "terrace"
		end, function(_, x0, z0, x1, z1)
			box("Terraces", "terrace", x0, UP, z0, x1, TERRACE, z1, Lib.STONE, {})
		end)
		for n, s in { { R_T0 - 0.04, R_T0 + 3 }, { R_T1 - 3, R_T1 + 0.04 } } do
			curve(
				"Terraces",
				"terrace wall",
				s[1],
				s[2],
				UP,
				TERRACE + 0.6,
				a - 28,
				a + 28,
				8,
				Lib.STONE_WARM
			)
			-- Towards the outside, the middle stays clear for the stairs.
			local outer = n == 2
			local function skip(mid: number): boolean
				return outer and math.abs(mid - a) < 4.6
			end
			local face = if outer then s[2] else s[1]
			local way = if outer then 1 else -1
			local function band(name, d0, d1, y0, y1, rgb, o: Kit.Options?, step: number?)
				local r0, r1 = face + way * d0, face + way * d1
				curve(
					"Terraces",
					name,
					math.min(r0, r1),
					math.max(r0, r1),
					y0,
					y1,
					a - 28,
					a + 28,
					step or 9.333333,
					rgb,
					o or Lib.SOFT,
					skip
				)
			end
			band("plinth", -0.2, 0.7, UP, UP + 5.3, { 98, 96, 100 })
			band("ledge", -0.2, 1.5, UP + 6, UP + 6.8, Lib.EDGE)
			band("cable channel", 0.2, 1.1, UP + 6.8, UP + 7.25, Lib.STEEL, Lib.METAL)
			band("cable run", -0.1, 0.25, UP + 7.9, UP + 8.2, { 122, 84, 66 }, Lib.METAL)
			band("light line", -0.1, 0.2, TERRACE - 2, TERRACE - 1.65, Lib.WARM_LINE, Lib.GLOW)
			curve(
				"Terraces",
				"coping",
				s[1] - 0.7,
				s[2] + 0.7,
				TERRACE - 0.3,
				TERRACE + 0.9,
				a - 28,
				a + 28,
				7,
				Lib.EDGE,
				nil,
				if outer
					then function(mid)
						return math.abs(mid - a) < 4
					end
					else nil
			)
			for i = -3, 3 do
				if not (outer and i == 0) then
					part(
						"Terraces",
						"pilaster",
						{ 0.9, TERRACE - UP - 2.4, 1.2 },
						polar(face + way * 0.25, a + i * 7.9 + 0.3, UP + 0.2 + (TERRACE - UP - 2.4) / 2 + 1.6),
						Lib.EDGE,
						Lib.SOFT
					)
				end
			end
		end
		-- The end wall is wide enough to close the steps of the floor blocks behind it (they stop at a saw-tooth edge).
		for _, e in { -1, 1 } do
			-- Wide enough to cover the steps of the terrace's 2-stud columns on one side and to meet the high walk.
			part(
				"Terraces",
				"terrace end",
				-- A hair below the floor blocks of the terrace, so that the two tops do not fight.
				{ R_T1 - R_T0 - 1, TERRACE - UP - 0.03, 3.2 },
				polar(122, a + e * 27.35, (UP + TERRACE - 0.03) / 2),
				Lib.STONE,
				{}
			)
		end

		-- Rails on the copings, open where the stairs arrive and where the high walk leaves.
		local y = TERRACE + 0.9
		Rails.run(rails, arc(R_T0 + 1, a - 27, a + 27, y), { gap = 18 })
		Rails.run(rails, arc(R_T1 - 1, a - 27, a - 4.4, y), { gap = 18 })
		Rails.run(rails, arc(R_T1 - 1, a + 4.4, a + 27, y), { gap = 18 })
		local open = if joinsAtHighEnd[a] then -1 else 1 -- the end without the walk
		Rails.run(rails, { on(R_T0 + 1, a + open * 27, y), on(R_T1 - 1, a + open * 27, y) })
	end

	for _, a in { 180, 0 } do
		curve("Terraces", "high walk", 117, 129, TERRACE - 2, TERRACE, a + 28, a + 62, 2.8333333, Lib.STONE)
		for _, s in { { 116, 117.4 }, { 128.6, 130 } } do
			curve(
				"Terraces",
				"high walk edge",
				s[1],
				s[2],
				TERRACE - 2.4,
				TERRACE + 1.2,
				a + 28,
				a + 62,
				2.8333333,
				Lib.EDGE
			)
			curve(
				"Terraces",
				"high walk light",
				s[1] + 0.4,
				s[2] - 0.4,
				TERRACE - 2.7,
				TERRACE - 2.45,
				a + 28,
				a + 62,
				5.6666667,
				Lib.WARM_LINE,
				Lib.GLOW
			)
		end
		Rails.run(rails, arc(116.7, a + 27.5, a + 62.5, TERRACE + 1.2), { gap = 14 })
		Rails.run(rails, arc(129.3, a + 27.5, a + 62.5, TERRACE + 1.2), { gap = 14 })
		for _, m in { 36, 45, 54 } do
			part(
				"Terraces",
				"high walk pier",
				{ 3, TERRACE - 2 - UP, 3 },
				polar(123, a + m, (UP + TERRACE - 2) / 2),
				Lib.EDGE,
				{}
			)
			part(
				"Terraces",
				"pier base",
				{ 3.8, 1.2, 3.8 },
				polar(123, a + m, UP + 0.6),
				Lib.PLINTH,
				Lib.SOFT
			)
			part("Terraces", "pier head", { 8, 1, 4 }, polar(123, a + m, TERRACE - 2.6), Lib.STEEL, Lib.METAL)
		end
	end

	-- A steel expansion plate closes each joint between a terrace and the turned deck of a high walk.
	local joints = {}
	for _, a in { 180, 0 } do
		for _, mid in { a + 28, a + 62 } do
			table.insert(joints, mid)
			local plate = { material = "Metal", shadow = false }
			part(
				"Terraces",
				"expansion plate",
				{ 11.5, 0.6, 5 },
				polar(122.75, mid, TERRACE - 0.1),
				{ 112, 116, 124 },
				plate
			)
			for _, e in { -1.9, 1.9 } do
				part(
					"Terraces",
					"plate groove",
					{ 11.5, 0.1, 0.35 },
					polar(122.75, mid, TERRACE + 0.22) * CF.new(0, 0, e),
					Lib.STEEL,
					Lib.DECOR
				)
			end
		end
	end
	-- The bake fails if a joint has a hole: every point of a fine grid across it needs a solid top near deck height.
	local decks = {}
	for _, p in k.unit:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			local top = p.CFrame.Position.Y + p.Size.Y / 2
			if top > TERRACE - 0.25 and top < TERRACE + 0.4 then
				table.insert(decks, p)
			end
		end
	end
	local function floored(x: number, z: number): boolean
		for _, p in decks do
			local o = p.CFrame:PointToObjectSpace(k.V.new(x, p.CFrame.Position.Y, z))
			if math.abs(o.X) <= p.Size.X / 2 and math.abs(o.Z) <= p.Size.Z / 2 then
				return true
			end
		end
		return false
	end
	for _, mid in joints do
		for turn = -3, 3, 0.1 do
			for r = 117.6, 128, 0.4 do
				local at = on(r, mid + turn, 0)
				assert(
					floored(at[1], at[3]),
					`hole in the high walk joint at {mid} degrees: {at[1]}, {at[3]}`
				)
			end
		end
	end

	-- The elevated walk: it leaves one tower, sweeps over the outer promenade and enters the next.
	local DECK, R = 56, 200
	for _, turn in { 0, 180 } do
		local a0, a1 = turn - 34, turn + 42
		curve("Walkway", "deck", R - 5, R + 5, DECK, DECK + 1.4, a0, a1, 6, Lib.EDGE, Lib.SOFT)
		curve("Walkway", "girder", R - 2.5, R + 2.5, DECK - 2.2, DECK, a0, a1, 6, Lib.STEEL, Lib.METAL)
		curve(
			"Walkway",
			"walk floor",
			R - 4,
			R + 4,
			DECK + 1.4,
			DECK + 1.62,
			a0,
			a1,
			6,
			Lib.PAVE_DARK,
			Lib.DECOR
		)
		for _, s in { -1, 1 } do
			curve(
				"Glow",
				"walk light",
				R + s * 5 - 0.2,
				R + s * 5 + 0.2,
				DECK + 0.3,
				DECK + 0.7,
				a0,
				a1,
				6,
				Lib.WARM_LINE,
				Lib.GLOW
			)
			-- A glass balustrade with a steel hand rail, in one run from tower to tower.
			curve(
				"Walkway",
				"balustrade",
				R + s * 4.5 - 0.1,
				R + s * 4.5 + 0.1,
				DECK + 1.4,
				DECK + 4.4,
				a0,
				a1,
				6,
				{ 160, 200, 212 },
				{ material = "Glass", clear = 0.55, shadow = false }
			)
			curve(
				"Walkway",
				"hand rail",
				R + s * 4.5 - 0.35,
				R + s * 4.5 + 0.35,
				DECK + 4.4,
				DECK + 4.8,
				a0,
				a1,
				6,
				Lib.STEEL,
				Lib.METAL
			)
		end
		-- A roof of glass over its middle, on slim frames.
		for i = -2, 2 do
			local a = turn + 4 + i * 7
			for _, s in { -1, 1 } do
				part(
					"Walkway",
					"frame",
					{ 0.6, 8, 0.6 },
					polar(R + s * 4.9, a, DECK + 5.4),
					Lib.STEEL,
					Lib.METAL
				)
			end
			part("Walkway", "frame", { 10.4, 0.6, 0.8 }, polar(R, a, DECK + 9.7), Lib.STEEL, Lib.METAL)
		end
		curve(
			"Walkway",
			"canopy",
			R - 5.6,
			R + 5.6,
			DECK + 10,
			DECK + 10.35,
			turn - 10,
			turn + 18,
			3.5,
			{ 150, 190, 204 },
			{ material = "Glass", clear = 0.55, solid = false, shadow = false }
		)
		-- Two cable stays and slim piers where the floor below has room.
		local stood = 0
		for _, m in { -20, 24, -12, 16, 30, -26 } do
			local x, z = R * cos(rad(turn + m)), R * sin(rad(turn + m))
			if stood < 2 and Layout.upperFree(x, z, 3) and not Layout.rift(x, z) then
				stood += 1
				box("Walkway", "pier", x - 1.4, UP, z - 1.4, x + 1.4, DECK - 2.2, z + 1.4, Lib.EDGE, {})
				box("Walkway", "pier base", x - 2, UP, z - 2, x + 2, UP + 1.4, z + 2, Lib.PLINTH, Lib.SOFT)
				part(
					"Walkway",
					"pier head",
					{ 9, 1.2, 3.6 },
					polar(R, turn + m, DECK - 2.8),
					Lib.STEEL,
					Lib.METAL
				)
			end
		end
	end

	-- Objectives A and C: the two courts.
	Courts(k)
end
