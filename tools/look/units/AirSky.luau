--!strict
-- Sky and weather: lit clouds, haze banks, light shafts, steam, rain and ripples.
local Kit = require("../kit")
local Plan = require("../plan")
local Types = require("../types")

type Kit = Kit.Kit
type Rgb = { number }

local Sky = {}

-- Clouds stand on a dome around the plaza. Angles in degrees; turn 0 is north (-z), 90 is east.
local DOME = { x = 0, y = 0, z = -40, radius = 560 }
local WASH: Rgb = { 24, 44, 124 }
local DEEP: Rgb = { 34, 74, 206 }
local EDGE: Rgb = { 104, 168, 255 }
-- Closes the gaps between the clouds. Fog mixes into it, so it reads as a deep blue-grey night.
local BACKDROP: Rgb = { 8, 12, 44 }
local BACK = { half = 720, low = -90, top = 760, thick = 8 }
local INDIGO: Rgb = { 76, 70, 196 }
local TUFT: Rgb = { 88, 104, 226 }
local ROSE: Rgb = { 255, 112, 122 }

-- Large dim puffs that close the black gaps: rings of {height angle, count, size}.
local WASHES = { { 2, 20, 330 }, { 14, 22, 330 }, { 32, 18, 350 }, { 52, 12, 360 }, { 74, 5, 400 } }
-- Lit banks: {turn, height, width, colour, second colour}. Uneven on purpose, more of them to the north.
local BANKS: { { any } } = {
	{ -52, 24, 34, DEEP, EDGE },
	{ -36, 45, 26, INDIGO, ROSE },
	{ -14, 30, 26, DEEP, EDGE },
	{ 4, 37, 34, INDIGO, ROSE },
	{ 24, 27, 24, DEEP, EDGE },
	{ 41, 48, 30, INDIGO, ROSE },
	{ -68, 14, 26, DEEP, EDGE },
	{ -24, 15, 22, DEEP, EDGE },
	{ 14, 17, 20, DEEP, EDGE },
	{ 52, 14, 24, DEEP, EDGE },
	{ 66, 27, 34, DEEP, EDGE },
	{ 104, 30, 36, DEEP, EDGE },
	{ 150, 24, 40, DEEP, ROSE },
	{ 196, 34, 36, DEEP, EDGE },
	{ 238, 22, 36, DEEP, EDGE },
	{ 278, 31, 34, DEEP, EDGE },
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
	kit:group("Backdrop")
	local far, thick = BACK.half, BACK.thick
	local high = BACK.top - BACK.low
	local options: Types.BoxOptions = { detail = true, shadow = false }
	for _, side in { -1, 1 } do
		local at = side * far - thick / 2
		kit:glow(DOME.x + at, BACK.low, DOME.z - far, thick, high, far * 2, BACKDROP, options)
		kit:glow(DOME.x - far, BACK.low, DOME.z + at, far * 2, high, thick, BACKDROP, options)
	end
	kit:glow(DOME.x - far, BACK.top, DOME.z - far, far * 2, thick, far * 2, BACKDROP, options)
	kit:group("Clouds")
	local random = Kit.random(5)
	for _, ring in WASHES do
		for index = 1, ring[2] do
			dome(
				kit,
				(index + random() * 0.7) * 360 / ring[2],
				ring[1] + (random() - 0.5) * 12,
				ring[3] * (0.85 + random() * 0.4),
				random() * 360,
				WASH,
				1.9,
				0.15
			)
		end
	end
	for _, bank in BANKS do
		-- Every bank has a heavy end. Its lit rim runs along the upper side.
		for index = 0, 8 do
			local t = index / 8
			local size = 240 - 140 * t + random() * 40
			local turn = bank[1] + (t - 0.4) * bank[3]
			local up = bank[2] + t * 5 + (random() - 0.5) * 4
			dome(kit, turn, up, size, random() * 360, bank[4], 3.4, 0.25)
			-- Small bright tufts give the soft puffs a readable edge.
			for _ = 1, 2 do
				-- Rose is rare: most tufts of a rose bank stay cold.
				local tint = if bank[5] == ROSE and random() < 0.75 then TUFT else bank[5]
				local lift = (random() - 0.2) * size / 26
				dome(
					kit,
					turn + (random() - 0.5) * size / 14,
					up + lift,
					size * 0.3,
					random() * 360,
					tint,
					4.6,
					0.3
				)
			end
			if random() < (if bank[5] == ROSE then 0.35 else 0.75) then
				dome(
					kit,
					turn + 2 + random() * 3,
					up + size / 45,
					size * 0.55,
					random() * 360,
					bank[5],
					4.2,
					0.2
				)
			end
		end
	end
end

local SHAFT: Rgb = { 120, 146, 190 }
local FOG: Rgb = { 92, 122, 172 }
local MIST: Rgb = { 112, 124, 158 }
local GREY: Rgb = { 104, 108, 130 }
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
local RAIN_RATE = 0.4 -- drops per second and square stud
-- {x, z, w, d, top, rate}
local RAIN_AREAS = {
	{ x = -60, z = -106, w = 96, d = 168, top = 46, rate = 1.6 },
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
