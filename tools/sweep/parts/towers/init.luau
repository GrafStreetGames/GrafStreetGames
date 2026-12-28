--!strict
-- Everything above the street zone (y 70) on a lot of the curved city, its bridges and the far towers. A lot's type
-- and company come from tools/sweep/look.luau.
local Bridge = require("./towers/Bridge")
local Far = require("./towers/Far")
local Look = require("../look")
local Skin = require("./towers/Skin")
local Tops = require("./towers/Tops")
local Types = require("./towers/Types")

local Towers = {}

-- How far a mass may come out over a street: the plaza, the avenue (the high road is beside it), any other.
local function caps(lot: any): (number, number)
	if lot.c[1] == 0 and lot.c[2] == 0 then
		return if lot.r0 <= 170 then 12 else 4, 4
	end
	local function cap(z: number): number
		-- The avenue runs from radius 282 to 319 of the other circle.
		return if math.abs(z - 282) <= 12 or math.abs(z - 319) <= 12 then 6 else 4
	end
	local far = if lot.r1 then lot.r1 else lot.r0 + lot.l
	return cap(lot.r0), cap(far)
end

local function random(seed: number): () -> number
	local state = (seed * 7919 + 104729) % 2147483647
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- Lit slots between y 84 and 140, per face: never two side by side, none behind a name.
local function light(masses: { Skin.Mass }, next01: () -> number)
	for _, side in { "in", "out" } do
		local free = {}
		for _, m in masses do
			for _, y in Skin.rows(m) do
				if y >= 84 and y <= 138 then
					table.insert(free, { m = m, y = y, order = next01() })
				end
			end
		end
		table.sort(free, function(a, b)
			return a.order < b.order
		end)
		local taken = {}
		for _, f in free do
			if #taken >= 6 then
				break
			end
			local near = false
			for _, t in taken do
				near = near or math.abs(t.y - f.y) < 3 and math.abs(t.i - f.m.col.i) <= 1
			end
			if not near then
				table.insert(taken, { y = f.y, i = f.m.col.i })
				local real = side == "in" and #taken <= 4
				local rooms = f.m.rooms or {}
				table.insert(rooms, {
					y = f.y,
					high = (f.m.slots :: any).high,
					side = side,
					warm = next01() < 0.7,
					real = real,
				})
				f.m.rooms = rooms
			end
		end
	end
end

-- Builds all of a lot above y 70 and returns how many parts that took.
function Towers.build(k: any, lot: any, seed: number): number
	local count = { n = 0 }
	local entry = Look.lots[lot.id] or Look.lots[(lot.id:gsub("t$", ""))]
	if not entry then
		return 0
	end
	local company = entry.company or "ORVANE"
	if lot.kind == "round" then
		Tops.round(k, lot, company, lot.top, count)
		return count.n
	end
	local cols = Skin.columns(lot)
	local capIn, capOut = caps(lot)
	local T = if lot.up then lot.up.top else 70
	local next01 = random(seed)
	if entry.type == "DECK" or T <= 100 then
		-- A DECK roof ends about at the wall line: no ledge stands out of a low building.
		local low = entry.type == "DECK"
		Tops.deck(k, lot, cols, company, if low then 0.6 else capIn, if low then 0.6 else capOut, count)
		return count.n
	end
	-- The first closed slab, so that no hole shows if the street kit is missing.
	for _, col in cols do
		Skin.mass(k, lot, count, { col = col, y0 = 70, y1 = 71, din = 0, dout = 0, colour = "deep" })
	end
	if T < 170 then
		Tops.crate(k, lot, cols, company, T, capIn, capOut, count, next01)
		return count.n
	end
	local kind = entry.type
	if #cols < 3 and (kind == "HANGER" or kind == "SPLIT") then
		kind = "SHOULDER"
	end
	local plan: Types.Plan = {
		k = k,
		lot = lot,
		cols = cols,
		n = #cols,
		T = T,
		U = T - 84,
		company = company,
		tube = Look.companies[company].tube,
		capIn = capIn,
		capOut = capOut,
		masses = {},
		signs = {},
		count = count,
		random = next01,
	}
	-- The waist.
	for _, col in cols do
		table.insert(plan.masses, { col = col, y0 = 71, y1 = 84, din = -6, dout = -6, colour = "deep" })
	end
	local build = assert((Types :: any)[kind], `no type {kind} for {lot.id}`)
	build(plan)

	-- Each tower has its own rhythm: thin slots, wide bands of glass, or tall bays, changing from one side of the
	-- tower (or one stacked box) to the other. The edge lines carry the company's colour.
	local tint = {}
	for i, v in plan.tube do
		tint[i] = math.floor(v + (255 - v) * 0.15)
	end
	for _, m in plan.masses do
		m.tint = tint
		if m.groove then
			m.groove.rgb = tint
		end
		if m.slots and m.slots.high < 5 then
			local group = if kind == "STACK" then m.y0 // 40 else if m.col.i > #cols / 2 then 1 else 0
			local style = (seed + group) % 3
			if style == 1 then
				m.slots = { step = 18, high = 8 }
			elseif style == 2 and m.y1 - m.y0 >= 20 then
				m.bays = true
			end
		end
	end

	-- What each mass hangs over, and which of its sides stand free.
	local function at(i: number, y: number): Skin.Mass?
		for _, m in plan.masses do
			if m.col.i == i and m.y0 < y and m.y1 > y then
				return m
			end
		end
		return nil
	end
	for _, m in plan.masses do
		if m.y0 > 72 then
			local below = at(m.col.i, m.y0 - 0.5)
			m.under = if below then below.din else (m.col.front - m.col.back) / 2
			m.underOut = if below then below.dout else (m.col.front - m.col.back) / 2
		end
		if m.slots then
			local sides = {}
			local y = (m.y0 + m.y1) / 2
			if m.col.first or not at(m.col.i - 1, y) then
				table.insert(sides, 1)
			end
			if m.col.last or not at(m.col.i + 1, y) then
				table.insert(sides, -1)
			end
			m.sides = sides
		end
	end
	light(plan.masses, next01)
	for _, m in plan.masses do
		Skin.mass(k, lot, count, m)
	end
	for _, sign in plan.signs do
		sign()
	end
	return count.n
end

function Towers.bridge(k: any, spec: Bridge.Spec): number
	local count = { n = 0 }
	Bridge(k, spec, count)
	return count.n
end

function Towers.far(k: any): number
	local count = { n = 0 }
	Far(k, count)
	return count.n
end

return Towers
