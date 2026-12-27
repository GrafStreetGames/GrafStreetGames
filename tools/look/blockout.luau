--!strict
-- PLACEHOLDER content, one function per unit. It stands in until that unit returns true.
local Ground = require("./ground")
local Kit = require("./kit")
local Palette = require("./palette")
local Plan = require("./plan")
local Rails = require("./rails")
local merge = require("./merge")

type Kit = Kit.Kit

local Blockout = {}

local RIPPLE_TILE = 23

local SECOND: { [string]: { string } } = {
	amber = { "orange", "cream" },
	amberPale = { "cream" },
	orange = { "amber", "mint" },
	coral = { "orange" },
	cream = { "amber", "cyan" },
	cyan = { "mint", "amberPale" },
	mint = { "cyan", "amberPale" },
}

local function windows(
	kit: Kit,
	block: Plan.Block,
	seed: number,
	cell: { number },
	pane: { number },
	bright: number,
	mirror: boolean
)
	local gui = Palette.gui
	local colours = { gui[block.light] }
	for _, name in SECOND[block.light] do
		table.insert(colours, gui[name])
	end
	local base = math.max(block.base, -66) + 3
	local high = block.top - base - 3
	for index, face in { "+z", "-z", "+x", "-x" } do
		local alongX = index <= 2
		kit:windows({
			face = face :: any,
			x = if face == "+x" then block.x + block.w else block.x + (if alongX then 2 else 0),
			y = base,
			z = if face == "+z" then block.z + block.d else block.z + (if alongX then 0 else 2),
			w = (if alongX then block.w else block.d) - 4,
			h = high,
			cellW = cell[1],
			cellH = cell[2],
			paneW = pane[1],
			paneH = pane[2],
			lit = block.lit,
			run = if block.lit > 0.8 then 0 else 0.45,
			colours = colours,
			bright = bright,
			mirror = mirror and (face == "+z" or face == "+x"),
			seed = seed * 10 + index,
		})
	end
end

local function mass(kit: Kit, block: Plan.Block, seed: number, step: number)
	local random = Kit.random(seed)
	kit:group(block.name)
	kit:box(block.x, block.base, block.z, block.w, block.top - block.base, block.d, block.wall)
	-- Ledges and roof boxes, so the outline is not a plain box.
	for y = math.max(block.base, -60) + step, block.top, step do
		kit:box(block.x - 1, y - 1, block.z - 1, block.w + 2, 1, block.d + 2, "trim", { detail = true })
	end
	for _ = 1, 3 do
		local w, d = 5 + math.floor(random() * 9), 5 + math.floor(random() * 9)
		kit:box(
			block.x + 1 + math.floor(random() * (block.w - w - 2)),
			block.top,
			block.z + 1 + math.floor(random() * (block.d - d - 2)),
			w,
			3 + math.floor(random() * 9),
			d,
			"trim"
		)
	end
end

function Blockout.Towers(kit: Kit)
	for index, block in Plan.near do
		mass(kit, block, index, 14)
		windows(kit, block, index, { 4, 7 }, { 2, 3 }, 1, block.base == 0 and block.top <= 96)
	end
	for index, block in Plan.far do
		mass(kit, block, 100 + index, 35)
		windows(kit, block, 100 + index, { 4, 6 }, { 2, 3 }, 1.6, false)
	end
	for index, block in Plan.low do
		mass(kit, block, 200 + index, 14)
		windows(kit, block, 200 + index, { 4, 7 }, { 2, 3 }, 1, false)
	end
end

local function lamp(kit: Kit, x: number, z: number, heads: number)
	local floor = Plan.floor.plaza
	kit:box(x - 1, floor, z - 1, 2, 3, 2, "steel")
	kit:box(x - 0.5, floor + 3, z - 0.5, 1, 9, 1, "steel")
	kit:box(x - 3, floor + 11.5, z - 0.5, 6, 0.5, 1, "brass", { detail = true })
	local spots = if heads == 3 then { { -3, 12 }, { 0, 13 }, { 3, 12 } } else { { -2.5, 12 }, { 2.5, 12 } }
	for _, spot in spots do
		local left, y = x + spot[1] - 1, floor + spot[2]
		kit:box(left, y, z - 1, 2, 0.5, 2, "brass", { detail = true })
		kit:glow(left + 0.25, y + 0.5, z - 0.75, 1.5, 1.5, 1.5, "lamp", { detail = true, mirror = true })
		kit:box(left, y + 2, z - 1, 2, 0.5, 2, "brass", { detail = true })
	end
	kit:light(x, floor + 11, z, "lamp", 34, 0.55)
	kit:haze(x - 4, floor + 9, z - 4, 8, 7, 8, "lamp", 16, 16, 0.92)
end

function Blockout.Street(kit: Kit)
	local plaza, podium = Plan.plaza, Plan.podium
	kit:group("Ground")
	local floor = merge(plaza.w, 1, plaza.d, function(x, _, z)
		return if Ground.isWater(plaza.x + x, plaza.z + z) then nil else "ground"
	end)
	for _, slab in floor do
		kit:box(plaza.x + slab.x, -0.2, plaza.z + slab.z, slab.sx, 0.2, slab.sz, slab.key)
	end
	kit:group("Podium")
	-- Water pane, then the dark hollow block that hides the mirrored lights from outside.
	kit:box(plaza.x, -0.45, plaza.z, plaza.w, 0.25, plaza.d, "water", { transparency = 0.35, shadow = false })
	local high = -podium.bottom - 0.5
	local east, south = podium.x + podium.w, podium.z + podium.d
	kit:box(podium.x, podium.bottom, podium.z, 1, high, podium.d, "black")
	kit:box(east - 1, podium.bottom, podium.z, 1, high, podium.d, "black")
	kit:box(podium.x + 1, podium.bottom, podium.z, podium.w - 2, high, 1, "black")
	kit:box(podium.x + 1, podium.bottom, south - 1, podium.w - 2, high, 1, "black")
	kit:box(podium.x + 1, podium.bottom, podium.z + 1, podium.w - 2, 1, podium.d - 2, "black")
	kit:box(podium.x, -0.5, podium.z, plaza.x - podium.x, 0.5, podium.d, "groundDark")
	kit:box(plaza.x, -0.5, podium.z, plaza.w, 0.5, plaza.z - podium.z, "groundDark")
	kit:box(-400, Plan.floor.lower - 1, -500, 800, 1, 800, "groundDark")

	kit:group("Lamps")
	for _, post in Plan.lamps do
		lamp(kit, post.x, post.z, post.heads)
	end
	kit:group("Monument")
	local m = Plan.monument
	kit:box(m.x - m.radius, 0, m.z - m.radius, m.radius * 2, 3, m.radius * 2, "wallBrown")
	for index = 0, 3 do
		local w = 9 - index * 2
		kit:box(m.x - w / 2, 3 + index * 7, m.z - w / 2, w, 7, w, "wallBlue")
	end

	for _, name in { "viaduct", "highway", "deck" } do
		local road = (Plan :: any)[name]
		kit:group(name)
		local long = road.z2 - road.z1
		kit:box(road.x, road.top - road.thick, road.z1, road.w, road.thick, long, "trim")
		for _, x in { road.x + Rails.edge, road.x + road.w - Rails.edge } do
			Rails.run(kit, { { x, road.top, road.z1 + 0.5 }, { x, road.top, road.z2 - 0.5 } })
		end
		for z = road.z1 + 20, road.z2, 40 do
			local floor = if name == "viaduct" then 0 else Plan.floor.lower
			kit:box(road.x + road.w / 2 - 2, floor, z, 4, road.top - road.thick - floor, 4, "steel")
		end
	end
	kit:group("highway")
	for z = Plan.highway.z1, Plan.highway.z2 - 12, 12 do
		kit:glow(Plan.highway.x - 0.3, Plan.highway.top - 1, z, 0.3, 0.6, 10, "lampSoft", { detail = true })
	end
	kit:group("deck")
	for z = Plan.deck.z1 + 14, Plan.deck.z2, 36 do
		kit:box(Plan.deck.x + 0.5, Plan.deck.top, z, 0.8, 13, 0.8, "steel")
		kit:glow(Plan.deck.x + 0.5, Plan.deck.top + 13, z - 2.5, 1, 0.5, 6, "white", { detail = true })
		kit:light(Plan.deck.x + 2, Plan.deck.top + 12, z, "white", 30, 0.5)
	end
	local link = Plan.deckLink
	kit:box(link.x, link.top - link.thick, link.z1, link.w, link.thick, link.z2 - link.z1, "trim")
	kit:group("bridge")
	local b = Plan.bridge
	kit:box(b.x1, b.top - b.thick, b.z, b.x2 - b.x1, b.thick, b.d, "trim")
	for _, z in { b.z + Rails.edge, b.z + b.d - Rails.edge } do
		Rails.run(kit, { { b.x1 + 0.5, b.top, z }, { b.x2 - 0.5, b.top, z } })
	end
	kit:group("crane")
	local c = Plan.crane
	kit:box(c.x, c.base, c.z, 6, c.top - c.base, 6, "steelRed")
	kit:box(c.x - 16, c.top, c.z + 1, 58, 4, 4, "steelRed")
end

function Blockout.Signs(kit: Kit)
	kit:group("Bands")
	kit:glow(-2, 50, -142, 34, 6, 2, "cyanHot", { detail = true })
	kit:glow(4, 148, -168, 22, 3, 22, "lampSoft", { detail = true })
	kit:glow(-101, 36, 27, 42, 0.5, 1.5, "red", { detail = true })
	kit:glow(152.2, 58, 52, 0.5, 1, 50, "orangeHot", { detail = true })
	kit:light(14, 48, -136, "cyan", 50, 0.8)
	kit:haze(-6, 40, -140, 40, 16, 6, "cyan", 28, 18, 0.9)
end

function Blockout.Air(kit: Kit)
	kit:group("Haze")
	kit:haze(-56, 2, -138, 92, 30, 36, "grey", 46, 70, 0.84)
	kit:haze(-56, 4, -90, 90, 10, 110, "grey", 40, 40, 0.92)
	kit:haze(34, -60, -160, 70, 60, 260, "blue", 60, 110, 0.84)
	kit:haze(100, -40, -170, 120, 70, 240, "grey", 80, 90, 0.85)
	kit:haze(-120, 20, -330, 320, 90, 60, "blue", 130, 60, 0.84)
	kit:group("Clouds")
	local random = Kit.random(5)
	for _, bank in
		{
			{ 240, 330, -620, 12, 190, 50, "blue" },
			{ 170, 270, -600, 4, 70, 30, "rose" },
			{ -330, 360, -600, 12, 190, 50, "blue" },
			{ -230, 440, -580, 4, 70, 30, "rose" },
		} :: { { any } }
	do
		for _ = 1, bank[4] do
			kit:cloud(
				bank[1] + (random() * 2 - 1) * bank[5],
				bank[2] + (random() * 2 - 1) * bank[6],
				bank[3],
				120 + random() * 150,
				random() * 360,
				bank[7],
				2.2,
				0.4
			)
		end
	end
	kit:group("Rain")
	kit:rain(-40, 46, -30, 80, 90, 1500)
	kit:rain(56, 84, 20, 60, 80, 1100)
	kit:rain(40, 140, 70, 60, 50, 700)
	local plaza = Plan.plaza
	for x = plaza.x, plaza.x + plaza.w - RIPPLE_TILE, RIPPLE_TILE do
		for z = plaza.z + 60, plaza.z + plaza.d - RIPPLE_TILE, RIPPLE_TILE do
			local rings = {}
			for _ = 1, 45 do
				local size = 0.3 + random() * 0.9
				table.insert(rings, {
					u = random() * (RIPPLE_TILE - 2),
					v = random() * (RIPPLE_TILE - 2),
					w = size,
					h = size,
					colour = { 150, 165, 190 },
					alpha = 0.2 + random() * 0.5,
					ring = true,
				})
			end
			kit:panel("+y", x, 0, z, RIPPLE_TILE, RIPPLE_TILE, rings, { pixels = 40 })
		end
	end
end

return Blockout
