--!strict
-- A smooth street front: one flush wall built in front of the solid body, with everything that had stood out of the
-- wall lying inside it instead. Display windows are glazed level with the wall, so that a wall run crosses them;
-- signs sit in deep niches, and small windows are cut high up. The wall places itself from the bay it is given.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Rooms = require("../Shops/Rooms")
local Shared = require("./shared")
local Smooth = require("../../smooth")

type Rgb = Shared.Rgb
export type Shop = { at: number, half: number, number: number, door: boolean, room: Rooms.Room? }

local BACKS = { { 112, 76, 46 }, { 46, 88, 90 }, { 104, 64, 50 }, { 90, 82, 66 } }
local LIT = { { 176, 128, 76 }, { 88, 140, 148 }, { 190, 160, 110 } }
local ICONS = { "cup", "fish", "drop", "bolt", "moon" }
local GLASS, DARK, DOOR = { 30, 40, 52 }, { 16, 15, 22 }, { 52, 48, 62 }

-- `passages`: stretches along the wall where a way out of a shop comes through it.
return function(k: Kit.Kit, run: Shared.Bay, shops: { Shop }, dado: Rgb, body: Rgb, passages: { { number } })
	local DEEP, TOP = Smooth.DEEP, Layout.UNDER - 0.13
	local hash = Shared.hash
	local a0, a1 = run.at - run.wide / 2 + 0.05, run.at + run.wide / 2 - 0.05
	local metal: Kit.Options = { material = "Metal", solid = false, shadow = false }

	local function slab(
		where: string,
		name: string,
		from: number,
		to: number,
		y0: number,
		y1: number,
		d0: number,
		d1: number,
		rgb: Rgb,
		options: Kit.Options?
	): any
		return Shared.slab(k, where, name, run, from, to, y0, y1, d0, d1, rgb, options or Shared.DECOR)
	end
	local function on(name, from, to, y0, y1, d0, d1, rgb, options: Kit.Options?): any
		return slab("UnderBlocks", name, from, to, y0, y1, d0, d1, rgb, options)
	end
	local function glow(name, from, to, y0, y1, d0, d1, rgb): any
		return slab("Glow", name, from, to, y0, y1, d0, d1, rgb, Shared.GLOW)
	end

	-- Every recess is a hole in the wall: from, to, bottom, top.
	local holes: { { number } } = {}
	local function hole(from: number, to: number, y0: number, y1: number): boolean
		if from < a0 + 0.4 or to > a1 - 0.4 then
			return false
		end
		for _, h in holes do
			if from < h[2] + 0.3 and to > h[1] - 0.3 and y0 < h[4] + 0.3 and y1 > h[3] - 0.3 then
				return false
			end
		end
		table.insert(holes, { from, to, y0, y1 })
		return true
	end

	-- Dark sides and head round a recess: it reads as deep in any light.
	local function reveal(from: number, to: number, y0: number, y1: number)
		on("reveal", from, from + 0.35, y0, y1, 0.14, DEEP - 0.2, DARK)
		on("reveal", to - 0.35, to, y0, y1, 0.14, DEEP - 0.2, DARK)
		on("reveal", from + 0.35, to - 0.35, y1 - 0.35, y1, 0.14, DEEP - 0.2, DARK)
	end

	for _, p in passages do
		table.insert(holes, { math.max(a0, p[1] - 0.1), math.min(a1, p[2] + 0.1), -0.1, 8.62 })
	end

	for _, shop in shops do
		local at, half, seed = shop.at, shop.half, shop.number
		local room = shop.room
		if room then
			-- A walk-in shop: the way in goes through the wall.
			local d0, d1 = Rooms.doorway(room, seed)
			hole(d0 - 0.1, d1 + 0.1, -0.1, 8.62)
		elseif shop.door then
			if hole(at - 1.7, at + 1.7, -0.1, 8.4) then
				on("door", at - 1.7, at + 1.7, -0.1, 7.6, 0.02, DEEP - 0.5, DOOR, {
					material = "Metal",
				})
				glow("door lamp", at - 1.2, at + 1.2, 7.9, 8.2, 0.05, 0.3, Shared.ORANGE)
			end
		elseif hole(at - half, at + half, 1.3, 9.4) then
			reveal(at - half, at + half, 1.3, 9.4)
			-- A display window: a lit back wall and one big shape or two behind glass that is level with the wall.
			glow("room", at - half, at + half, 1.3, 9.4, 0, 0.14, BACKS[seed % #BACKS + 1])
			glow("lamp strip", at - half + 0.6, at + half - 0.6, 8.7, 8.95, 0.14, 0.32, Shared.PALE)
			on("counter", at - half + 0.5, at + half - 0.5, 1.3, 2.8, 0.14, 0.75, Shared.FOOT, metal)
			for g = 0, 1 do
				local wide = 1.4 + hash(g, seed) * 1.6
				local x = at - half + 1 + g * half + hash(seed + g, 1) * 1.2
				local high = 1 + hash(seed, g + 3) * 1.6
				on("goods", x, x + wide, 2.8, 2.8 + high, 0.14, 0.6, Shared.CLOTH[(g + seed) % 4 + 1])
			end
			on("glazing", at - half, at + half, 1.3, 9.4, DEEP - 0.16, DEEP - 0.06, GLASS, {
				material = "Glass",
				clear = 0.7,
				shine = 0.1,
				shadow = false,
			})
		end
		-- The trade's sign in a niche over it.
		if hole(at - 3.6, at + 3.6, 11.9, 17.3) then
			on("sign board", at - 3.6, at + 3.6, 11.9, 17.3, 0, 0.12, DARK)
			local colour = if seed % 3 == 0 then Shared.CYAN else Shared.AMBER
			Shared.pixels(Shared.ART[ICONS[seed % #ICONS + 1]], 0.55, function(along, up, wide)
				glow(
					"sign",
					at + along - wide / 2,
					at + along + wide / 2,
					14.6 + up - 0.27,
					14.6 + up + 0.27,
					0.12,
					0.28,
					colour
				)
			end)
		end
	end
	-- Deep window bays where the wall would be blank, behind glass that is level with it.
	local n = 0
	for at = a0 + 4, a1 - 3.5, 8 do
		n += 1
		if hole(at - 2.2, at + 2.2, 2.4, 9.4) then
			local lit = LIT[(n % 3) + 1]
			if hash(at, run.plane + 3) < 0.6 then
				glow("window", at - 2.2, at + 2.2, 2.4, 9.4, 0, 0.14, Shared.dim(lit))
			else
				on("window", at - 2.2, at + 2.2, 2.4, 9.4, 0, 0.14, DARK)
			end
			reveal(at - 2.2, at + 2.2, 2.4, 9.4)
			on("glazing", at - 2.2, at + 2.2, 2.4, 9.4, DEEP - 0.16, DEEP - 0.06, GLASS, {
				material = "Glass",
				clear = 0.75,
				shine = 0.1,
				shadow = false,
			})
		end
	end
	-- Recesses between the signs, and a calm row of tall ones above the run height.
	local m = 0
	for at = a0 + 6, a1 - 4, 11 do
		m += 1
		local lit = LIT[(m % 3) + 1]
		if hole(at - 2.6, at + 2.6, 12.4, 17) then
			if hash(at, run.plane) < 0.4 then
				glow("window", at - 2.6, at + 2.6, 12.4, 17, 0, 0.14, Shared.dim(lit))
			else
				on("window", at - 2.6, at + 2.6, 12.4, 17, 0, 0.14, DARK)
			end
			reveal(at - 2.6, at + 2.6, 12.4, 17)
		end
		if hole(at - 2.6, at + 2.6, 19.2, 23.2) then
			if hash(at + 11, run.plane) < 0.35 then
				glow("window", at - 2.6, at + 2.6, 19.2, 23.2, 0, 0.14, lit)
			else
				on(
					"window",
					at - 2.6,
					at + 2.6,
					19.2,
					23.2,
					0,
					0.14,
					GLASS,
					{ material = "Glass", solid = false }
				)
			end
		end
	end

	-- The wall itself, in calm bands of one plane: foot, body, a pale course and a darker top.
	local function shade(by: number): Rgb
		return { math.floor(body[1] * by), math.floor(body[2] * by), math.floor(body[3] * by) }
	end
	local bands = {
		-- From, to, colour, and how far out. The foot steps in; above run height the whole mass steps out.
		{ -0.1, 1.3, Shared.FOOT, DEEP - 0.6 },
		{ 1.3, Shared.DADO_TOP, dado, DEEP },
		{ Shared.DADO_TOP, 10.4, body, DEEP },
		{ 10.4, 11.4, Shared.CONCRETE, DEEP },
		{ 11.4, Smooth.RUN + 0.6, body, DEEP },
		{ Smooth.RUN + 0.6, TOP, shade(0.75), DEEP + 0.9 },
	}
	for _, band in bands do
		local y0, y1 = band[1] :: number, band[2] :: number
		-- Cut the band where a hole starts or ends, and build what is left of each slice.
		local cuts = { y0, y1 }
		for _, h in holes do
			for _, y in { h[3], h[4] } do
				if y > y0 + 0.01 and y < y1 - 0.01 and not table.find(cuts, y) then
					table.insert(cuts, y)
				end
			end
		end
		table.sort(cuts)
		for i = 1, #cuts - 1 do
			local low, high = cuts[i], cuts[i + 1]
			local over: { { number } } = {}
			for _, h in holes do
				if h[3] < high - 0.01 and h[4] > low + 0.01 then
					table.insert(over, h)
				end
			end
			table.sort(over, function(p, q)
				return p[1] < q[1]
			end)
			local from = a0
			table.insert(over, { a1, a1, 0, 0 })
			for _, h in over do
				if h[1] - from > 0.05 then
					on(
						"front",
						from,
						h[1],
						low,
						high,
						0.013,
						band[4] :: number,
						band[3] :: Rgb,
						{ material = "Concrete" }
					)
				end
				from = h[2]
			end
		end
	end
end
