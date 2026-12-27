--!strict
-- Pipes along the old walls, cables that sag between the piers and swing a little, fans behind grilles, steam from
-- grates, water dripping from the ceiling and the traffic deep in the rift.
local Config = require("../../../../src/shared/Config/CityMotion")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local cos, sin, rad, abs = math.cos, math.sin, math.rad, math.abs
	local UNDER, PLAZA, GALLERY, grid, radius =
		Layout.UNDER, Layout.PLAZA, Layout.GALLERY, Layout.grid, Layout.radius
	local part, box, CF, V = k.part, k.box, k.CF, k.V
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash
	local metal = { material = "Metal", solid = false, shadow = false }

	local _, long = Shared.walls()
	for i, run in long do
		if run.wide < 10 then
			continue
		end
		local a0, a1 = run.at - run.wide / 2 + 0.3, run.at + run.wide / 2 - 0.3
		local rgb = if i % 3 == 0 then Shared.PIPE2 else Shared.PIPE
		Shared.slab(
			k,
			"Pipes",
			"pipe",
			run,
			a0,
			a1,
			20.2 + i % 7 * 0.07,
			21.6 + i % 7 * 0.07,
			0, -- against the wall: most runs have no clamps to hold them off it
			1.4,
			rgb,
			metal
		)
		if radius(run.x, run.z) < 200 then
			Shared.slab(
				k,
				"Pipes",
				"thin pipe",
				run,
				a0,
				a1,
				19.1 + i % 7 * 0.07,
				19.6 + i % 7 * 0.07,
				0.35,
				0.85,
				Shared.STEEL,
				metal
			)
			for at = a0 + 4, a1 - 3, 22 do
				Shared.slab(
					k,
					"Pipes",
					"clamp",
					run,
					at,
					at + 0.6,
					18.8 + i % 3 * 0.07,
					22.2 + i % 3 * 0.07,
					0,
					1.85,
					Shared.TRIM,
					DECOR
				)
			end
		end
	end
	-- The service tunnel: steel frames that carry the roof, and two thin pipes on each wall of its first leg.
	for _, s in { -1, 1 } do
		for _, z in { -10, 10 } do
			local inward = if z > 0 then -1 else 1
			for j, y in { PLAZA + 9, PLAZA + 10.4 } do
				local rgb = if j == 1 then Shared.PIPE else Shared.PIPE2
				local out = z + inward * (0.55 + j * 0.1)
				box(
					"Pipes",
					"tunnel pipe",
					s * 80,
					y,
					s * z,
					s * 122,
					y + 0.55 + j * 0.1,
					s * out,
					rgb,
					metal
				)
			end
		end
		for x = 82, 118, 9 do
			for _, z in { -10, 10 } do
				local inward = if z > 0 then -1 else 1
				box(
					"Pipes",
					"tunnel frame",
					s * x,
					PLAZA,
					s * z,
					s * (x + 1),
					-10.05,
					s * (z + inward * 1.1),
					Shared.STEEL,
					metal
				)
				box(
					"Glow",
					"tunnel line",
					s * (x + 0.35),
					PLAZA + 2,
					s * (z + inward * 1.1),
					s * (x + 0.65),
					PLAZA + 7,
					s * (z + inward * 1.25),
					Shared.PALE,
					GLOW
				)
			end
			box(
				"Pipes",
				"tunnel frame",
				s * (x + 0.02),
				-10.9,
				s * -8.9,
				s * (x + 0.98),
				-10.02,
				s * 8.9,
				Shared.STEEL,
				metal
			)
		end
	end

	-- Cables between neighbouring piers: held at both ends, sagging, swinging about the line between their ends.
	local at: { [string]: { number } } = {}
	for _, g in grid do
		at[`{g[1]} {g[2]}`] = g
	end
	local cables = 0
	for _, g in grid do
		local other = at[`{g[1]} {g[2] + 42}`]
		if cables >= 18 or not other or radius(g[1], g[2]) > 270 or hash(g[2], g[1]) < 0.25 then
			continue
		end
		local x = g[1] + (if cables % 2 == 0 then 2 else -2)
		local y = UNDER - 3.4
		local a, b = V.new(x, y, g[2] + g[4]), V.new(x, y, other[2] - other[4])
		if (b - a).Magnitude < 10 then
			continue
		end
		cables += 1
		local swing = k.mover(
			`cable {cables}`,
			CF.lookAt(a:Lerp(b, 0.5), b),
			{ { "sway", Degrees = 3, Seconds = 5 + cables % 4 } },
			{
				phase = cables * 2.1,
				range = 200,
			}
		)
		local last = a
		local sag = 2 + hash(g[1], g[2]) * 1.6
		for n = 1, 4 do
			local t = n / 4
			local p = a:Lerp(b, t) - V.new(0, sag * 4 * t * (1 - t), 0)
			part(
				swing,
				"cable",
				{ 0.3, 0.3, (p - last).Magnitude + 0.1 },
				CF.lookAt((last + p) / 2, p),
				{ 12, 12, 16 },
				DECOR
			)
			last = p
		end
	end

	-- Fans on the piers, on the face away from the lamp.
	local fans = 0
	for i, g in grid do
		local x, z, hx, hz = g[1], g[2], g[3], g[4]
		local long2 = math.max(hx, hz)
		if fans >= 14 or long2 < 5 or radius(x, z) > 290 or i % 2 == 0 then
			continue
		end
		fans += 1
		local n = if hx >= hz
			then V.new(0, 0, if z > 0 then 1 else -1)
			else V.new(if x > 0 then 1 else -1, 0, 0)
		local p = V.new(x + n.X * (hx + 0.55), 15.6, z + n.Z * (hz + 0.55))
		Shared.fan(
			k,
			`fan {fans}`,
			CF.lookAlong(p, n),
			(if fans % 3 == 0 then -1 else 1) * (1.6 + fans % 4 * 0.5)
		)
	end

	-- Steam: grates in the floor near the piers, the channels of the plaza, the lip of the rift.
	local function grate(x: number, y: number, z: number, big: number)
		box(
			"Pipes",
			"steam grate",
			x - 1.6,
			y,
			z - 1.6,
			x + 1.6,
			y + 0.18,
			z + 1.6,
			Shared.TRIM,
			{ material = "DiamondPlate", solid = false }
		)
		local mouth = box(
			"Pipes",
			"steam mouth",
			x - 1,
			y + 0.18,
			z - 1,
			x + 1,
			y + 0.3,
			z + 1,
			{ 0, 0, 0 },
			{ clear = 1, solid = false, shadow = false }
		)
		Shared.steam(k, mouth, big)
	end
	local vents = 0
	for i, g in grid do
		if vents < 16 and i % 3 == 1 and radius(g[1], g[2]) < 300 then
			vents += 1
			grate(
				g[1] + (if g[3] >= g[4] then 0 else g[3] + 3),
				0,
				g[2] + (if g[3] >= g[4] then g[4] + 3 else 0),
				2.2
			)
		end
	end
	for _, deg in { 22, 112, 202, 292 } do
		grate(73 * cos(rad(deg)), PLAZA, 73 * sin(rad(deg)), 2.6)
		grate(89 * cos(rad(deg + 40)), GALLERY, 89 * sin(rad(deg + 40)), 2)
	end
	for _, s in { -1, 1 } do
		for _, deg in { -20, 12 } do
			local a = rad(deg + (if s > 0 then 0 else 180))
			local mouth = box(
				"Pipes",
				"rift steam",
				165 * cos(a) - 0.5,
				-30,
				165 * sin(a) - 0.5,
				165 * cos(a) + 0.5,
				-29,
				165 * sin(a) + 0.5,
				{ 0, 0, 0 },
				{
					clear = 1,
					solid = false,
					shadow = false,
				}
			)
			Shared.steam(k, mouth, 6)
		end
	end
	for i, deg in { 40, 100, 170, 230, 290, 350 } do
		local d = if i % 2 == 0 then 94 else 101
		local x, z = d * cos(rad(deg)), d * sin(rad(deg))
		local nozzle = box(
			"Pipes",
			"leak",
			x - 0.25,
			UNDER - 0.7,
			z - 0.25,
			x + 0.25,
			UNDER,
			z + 0.25,
			Shared.PIPE2,
			metal
		)
		Shared.drip(k, nozzle)
	end

	-- Traffic deep in the rift, below all fighting. It drives where the map has a lane for it, and hovers until then.
	for i, v in
		{
			{ -22, -30, 1 },
			{ -4, -42, -1 },
			{ 19, -26, 1 },
			{ 158, -34, -1 },
			{ 176, -46, 1 },
			{ 201, -28, -1 },
		}
	do
		local a = rad(v[1])
		local y, way = v[2], v[3]
		local name = if v[1] < 90 then "underRiftEast" else "underRiftWest"
		local r = 165 + way * 4
		local p = V.new(r * cos(a), y, r * sin(a))
		local pose = CF.lookAlong(p, V.new(-sin(a), 0, cos(a)) * way)
		local lane = Config.paths[name]
		local moves: any = if lane
			then { { "travel", Path = name, At = i * 27, Speed = 14 } }
			else { { "bob", Studs = 0.8, Seconds = 4 + i % 3 } }
		local car = k.mover(`rift traffic {i}`, pose, moves, { phase = i * 1.3 })
		local function piece(
			x: number,
			y2: number,
			z: number,
			size: { number },
			rgb: Shared.Rgb,
			options: Kit.Options?
		)
			part(car, "car", size, pose * CF.new(x, y2, z), rgb, options or metal)
		end
		piece(0, 0, 0, { 4, 1.4, 9 }, if i % 2 == 0 then Shared.PATCH[1] else Shared.RUST)
		piece(0, 1.2, 0.6, { 3, 1, 4.4 }, { 20, 24, 34 })
		piece(0, -0.85, 0, { 3, 0.3, 6 }, if i % 2 == 0 then Shared.CYAN else Shared.ORANGE, GLOW)
		for _, sx in { -1.3, 1.3 } do
			piece(sx, 0, -4.6, { 0.9, 0.5, 0.3 }, Shared.PALE, GLOW)
			piece(sx, 0.1, 4.6, { 0.9, 0.4, 0.3 }, Shared.RED, GLOW)
		end
		piece(
			0,
			-0.2,
			9.4,
			{ 0.5, 0.2, 9 },
			Shared.RED,
			{ material = "Neon", clear = 0.6, solid = false, shadow = false }
		)
	end
	local _ = abs
end
