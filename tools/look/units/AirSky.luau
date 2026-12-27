--!strict
-- Sky and weather: cloud light, haze banks, light shafts, steam, rain and ripples.
local Kit = require("../kit")
local Plan = require("../plan")
local Types = require("../types")

type Kit = Kit.Kit
type Rgb = { number }

local Sky = {}

-- The clouds themselves are the engine's (Terrain.Clouds in default.project.json). This adds what they lack at
-- night: a thin veil that lifts the black gaps, haze along the horizon and a few folds with light behind them.
-- Angles in degrees; turn 0 is north (-z), 90 is east.
local DOME = { x = 0, y = 0, z = -20, radius = 640 }
local VEIL: Rgb = { 26, 38, 72 }
local VEIL_CLEAR = 0.65
local BACK = { half = 760, low = -800, top = 760, thick = 0.1 }
local HORIZON: Rgb = { 60, 70, 94 }
-- Rings of haze: {height angle, count, size, transparency}.
local HORIZONS = { { -3, 30, 230, 0.1 }, { 5, 26, 250, 0.35 }, { 13, 20, 260, 0.6 } }
local ROSE: Rgb = { 190, 84, 112 }
local INDIGO: Rgb = { 92, 84, 176 }
local STEEL: Rgb = { 92, 116, 170 }
-- Lit folds: {turn, height, width, colour of the edge}. Long and flat, never round.
local FOLDS: { { any } } = {
	{ -40, 38, 30, ROSE },
	{ -10, 30, 34, STEEL },
	{ 16, 44, 26, ROSE },
	{ 48, 30, 30, STEEL },
	{ 110, 34, 34, STEEL },
	{ 165, 30, 30, ROSE },
	{ 205, 38, 34, STEEL },
	{ 285, 32, 34, INDIGO },
}

local function dome(
	kit: Kit,
	turn: number,
	up: number,
	size: number,
	spin: number,
	colour: Rgb,
	bright: number,
	alpha: number
)
	local a, b = math.rad(turn), math.rad(up)
	kit:cloud(
		DOME.x + math.sin(a) * math.cos(b) * DOME.radius,
		DOME.y + math.sin(b) * DOME.radius,
		DOME.z - math.cos(a) * math.cos(b) * DOME.radius,
		size,
		spin,
		colour,
		bright,
		alpha
	)
end

function Sky.clouds(kit: Kit)
	kit:group("Veil")
	local far, thick = BACK.half, BACK.thick
	local high = BACK.top - BACK.low
	local options: Types.BoxOptions = { detail = true, shadow = false, transparency = VEIL_CLEAR }
	for _, side in { -1, 1 } do
		local at = side * far - thick / 2
		kit:glow(DOME.x + at, BACK.low, DOME.z - far, thick, high, far * 2, VEIL, options)
		kit:glow(DOME.x - far, BACK.low, DOME.z + at, far * 2, high, thick, VEIL, options)
	end
	kit:glow(DOME.x - far, BACK.top, DOME.z - far, far * 2, thick, far * 2, VEIL, options)
	kit:group("Clouds")
	local random = Kit.random(5)
	for _, ring in HORIZONS do
		for index = 1, ring[2] do
			dome(
				kit,
				(index + random() * 0.7) * 360 / ring[2],
				ring[1] + (random() - 0.5) * 3,
				ring[3] * (0.85 + random() * 0.4),
				random() * 360,
				HORIZON,
				1,
				ring[4]
			)
		end
	end
	for _, fold in FOLDS do
		for index = 0, 10 do
			-- Overlapping puffs along a wavy line: a violet-blue body with a thin lit rim on top.
			local t = index / 10
			local turn = fold[1] + (t - 0.5) * fold[3]
			local up = fold[2] + math.sin(t * 7 + fold[1]) * 3
			dome(kit, turn, up, 130 + random() * 60, random() * 360, INDIGO, 0.9, 0.5)
			if random() < 0.6 then
				dome(
					kit,
					turn + random() * 3,
					up + 3 + random() * 2,
					46 + random() * 40,
					random() * 360,
					fold[4],
					1.3,
					0.35
				)
			end
		end
	end
end

local SHAFT: Rgb = { 130, 146, 172 }
local FOG: Rgb = { 84, 96, 122 }
local MIST: Rgb = { 96, 106, 130 }
local GREY: Rgb = { 100, 104, 118 }
local TEAL: Rgb = { 46, 142, 152 }
local WARM: Rgb = { 196, 104, 66 }
local CORAL: Rgb = { 214, 84, 84 }

-- {x, y, z, sx, sy, sz, colour, puff, count, alpha}. A sign's own glow belongs to the Signs unit.
local BANKS_OF_HAZE: { { any } } = {
	-- Low mist on the plaza, thicker towards the north end.
	{ -58, 2, -130, 88, 14, 26, GREY, 40, 34, 0.86 },
	{ -56, 3, -104, 86, 18, 56, FOG, 36, 40, 0.86 },
	{ -58, 1, -50, 88, 4, 70, FOG, 24, 34, 0.84 },
	{ 30, 8, -96, 38, 26, 110, FOG, 40, 40, 0.83 },
	{ -58, 1, -30, 24, 4, 70, CORAL, 24, 20, 0.88 },
	-- The canyon under the highway and the deck: cold light from below, two warm streets.
	{ 34, -66, -170, 60, 40, 120, TEAL, 46, 46, 0.72 },
	{ 34, -66, -50, 60, 34, 90, MIST, 48, 40, 0.72 },
	{ 34, -66, 40, 66, 28, 90, WARM, 42, 34, 0.78 },
	{ 90, -64, -76, 34, 60, 70, WARM, 36, 26, 0.8 },
	{ 90, -60, 0, 20, 60, 60, TEAL, 34, 22, 0.8 },
	{ 150, -60, -150, 60, 60, 200, MIST, 64, 30, 0.76 },
	-- Behind the front row, so the towers stand in fog up to their lower third.
	{ -130, -10, -250, 130, 70, 40, MIST, 90, 34, 0.68 },
	{ 0, -30, -250, 130, 80, 50, MIST, 90, 40, 0.68 },
	{ 130, -30, -330, 130, 100, 60, TEAL, 120, 24, 0.75 },
	{ -240, 0, -370, 460, 110, 40, MIST, 150, 46, 0.68 },
	{ -230, -60, -80, 60, 60, 200, MIST, 80, 26, 0.75 },
	-- South of the plaza: in the gaps between the houses and in front of the far towers.
	{ -60, 1, 56, 96, 8, 18, FOG, 24, 22, 0.88 },
	{ -140, -30, 170, 300, 100, 30, MIST, 80, 34, 0.72 },
}

function Sky.haze(kit: Kit)
	kit:group("Haze")
	for _, h in BANKS_OF_HAZE do
		kit:haze(h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8], h[9], h[10])
	end
	kit:group("Shafts")
	-- Searchlights: one wide cone across the plaza sky, a second thin one, one down into the canyon.
	kit:beam({ -34, 190, -190 }, { 70, 18, -34 }, 5, 90, SHAFT, 0.87)
	kit:beam({ -78, 104, -104 }, { -20, 14, -40 }, 2, 34, SHAFT, 0.9)
	kit:beam({ 108, 54, -100 }, { 70, -50, -74 }, 2, 36, TEAL, 0.86)
end

-- {x, y, z, width, height, colour, count}: over floor grates and roof vents.
local PLUMES: { { any } } = {
	{ -40, 0, 8, 3, 9, CORAL, 14 },
	{ 26, 0, -52, 3, 11, GREY, 14 },
	{ -74, 37, -28, 4, 12, GREY, 12 },
	{ -30, 57, -128, 4, 14, GREY, 12 },
	{ 48, -20, 18, 5, 18, WARM, 12 },
	{ 58, -12, -98, 5, 20, TEAL, 12 },
	{ 116, 53, -112, 4, 14, GREY, 12 },
	{ 138, 65, -30, 4, 14, GREY, 10 },
}

function Sky.steam(kit: Kit)
	kit:group("Steam")
	for _, p in PLUMES do
		-- Narrow at the vent, wide and thin above.
		for index = 0, 2 do
			local wide = p[4] * (0.5 + index * 0.6)
			kit:haze(
				p[1] - wide / 2,
				p[2] + p[5] * index / 3 + 0.5,
				p[3] - wide / 2,
				wide,
				p[5] / 3,
				wide,
				p[6],
				p[4] * (1.2 + index * 0.9),
				math.ceil(p[7] / 3),
				0.8 + index * 0.05
			)
		end
	end
end

-- Rain falls 50 studs from its emitter. A tile too close above a camera would show as pale bars.
local RAIN_TILE = 24
local RAIN_CLEAR = 15
local RAIN_DROP = 50
local RAIN_RATE = 0.75 -- drops per second and square stud
-- {x, z, w, d, top, rate}
local RAIN_AREAS = {
	{ x = -60, z = -106, w = 96, d = 180, top = 46, rate = 1.6 },
	{ x = 60, z = -90, w = 48, d = 168, top = 84, rate = 0.8 },
	{ x = -32, z = -10, w = 120, d = 120, top = 136, rate = 0.7 },
}

function Sky.rain(kit: Kit)
	kit:group("Rain")
	for _, area in RAIN_AREAS do
		for x = area.x, area.x + area.w - RAIN_TILE, RAIN_TILE do
			for z = area.z, area.z + area.d - RAIN_TILE, RAIN_TILE do
				local clear = true
				for _, camera in Plan.cameras do
					local cx, cy, cz = camera.from[1], camera.from[2], camera.from[3]
					local dx = math.max(x - cx, 0, cx - x - RAIN_TILE)
					local dz = math.max(z - cz, 0, cz - z - RAIN_TILE)
					if
						cy < area.top + 4
						and cy > area.top - RAIN_DROP
						and dx * dx + dz * dz < RAIN_CLEAR * RAIN_CLEAR
					then
						clear = false
					end
				end
				if clear then
					kit:rain(
						x,
						area.top,
						z,
						RAIN_TILE,
						RAIN_TILE,
						RAIN_RATE * area.rate * RAIN_TILE * RAIN_TILE
					)
				end
			end
		end
	end
end

local RING: Rgb = { 128, 150, 196 }
local RING_PALE: Rgb = { 176, 190, 212 }

local function ripples(
	kit: Kit,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	count: number,
	random: () -> number
)
	local rings = {}
	local function ring(u: number, v: number, size: number, alpha: number)
		table.insert(rings, {
			u = u,
			v = v,
			w = size,
			h = size,
			colour = if random() < 0.25 then RING_PALE else RING,
			alpha = alpha,
			ring = true,
		})
	end
	for _ = 1, count do
		-- Young rings are small and clear, old ones wide and almost gone.
		local age = random()
		local size = 0.2 + age * 1.1
		local u, v = random() * (w - 1.6), random() * (d - 1.6)
		local alpha = 0.3 + age * 0.55
		ring(u, v, size, alpha)
		if age > 0.55 and random() < 0.4 then
			ring(u + size * 0.25, v + size * 0.25, size * 0.5, math.min(0.92, alpha + 0.1))
		end
	end
	kit:panel("+y", x, y, z, w, d, rings, { pixels = 40 })
end

function Sky.ripples(kit: Kit)
	kit:group("Ripples")
	local random = Kit.random(77)
	local plaza, deck = Plan.plaza, Plan.deck
	local w, d = plaza.w / 4, plaza.d / 8
	for column = 0, 3 do
		for row = 0, 7 do
			-- The far end of the plaza needs fewer: there they are smaller than a pixel.
			local count = if row < 3 then 16 else 24 + math.floor(random() * 16)
			ripples(kit, plaza.x + column * w, 0, plaza.z + row * d, w, d, count, random)
		end
	end
	local long = (deck.z2 - deck.z1) / 10
	for index = 0, 9 do
		ripples(
			kit,
			deck.x + 1,
			deck.top,
			deck.z1 + index * long,
			deck.w - 2,
			long,
			12 + math.floor(random() * 12),
			random
		)
	end
end

return Sky
