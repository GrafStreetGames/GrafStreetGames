--!strict
-- The four tower types, as masses. Columns 1..n run from the reader's left as seen from the "in" street.
-- T = the top of the tower, U = T - 84: what stands above the waist.
local r = require("@lune/roblox")

local Look = require("../../look")
local Name = require("./Name")
local Skin = require("./Skin")
local Tops = require("./Tops")

local CF, Angles = r.CFrame.new, r.CFrame.Angles

local Types = {}

export type Plan = {
	k: any,
	lot: any,
	cols: { Skin.Column },
	n: number,
	T: number,
	U: number,
	company: string,
	tube: { number },
	capIn: number,
	capOut: number,
	masses: { Skin.Mass },
	signs: { () -> () },
	count: { n: number },
	random: () -> number,
}

type Spec = {
	y0: number,
	y1: number,
	d: number,
	colour: string,
	slots: { step: number, high: number }?,
}

local function add(p: Plan, i: number, s: Spec): Skin.Mass
	local mass: Skin.Mass = {
		col = p.cols[i],
		y0 = s.y0,
		y1 = s.y1,
		din = math.min(s.d, p.capIn),
		dout = math.min(s.d, p.capOut),
		colour = s.colour,
		slots = s.slots,
	}
	table.insert(p.masses, mass)
	return mass
end

local function put(p: Plan, i: number): Skin.Put
	return Skin.put(p.k, p.lot, p.cols[i], p.count)
end

-- The wall of column i on the "in" side, d proud of the lot's front.
local function face(p: Plan, i: number, d: number): any
	return p.cols[i].frame * CF(0, 0, p.cols[i].front - d)
end

-- The wall on the "out" side, turned to face that street.
local function backFace(p: Plan, i: number, d: number): any
	return p.cols[i].frame * CF(0, 0, p.cols[i].back + d) * Angles(0, math.pi, 0)
end

local function mark(p: Plan, at: any, x: number, y: number, size: number)
	table.insert(p.signs, function()
		Name.mark(p.k, at, `{p.lot.id}/signs`, Look.companies[p.company].mark, x, y, size, p.tube, p.count)
	end)
end

-- The company's name upright between y and `top`, its letters as large as fit (8 by 10 at most).
local function upright(p: Plan, at: any, x: number, y: number, top: number, deep: number?)
	local needed = (#p.company - 1) * 13 + 10
	local scale = math.clamp((top - y) / needed, 0.6, if p.T < 200 then 0.6 else 1)
	table.insert(p.signs, function()
		Name.upright(p.k, at, `{p.lot.id}/signs`, p.company, x, y, scale, p.tube, p.count, deep)
	end)
end

local function groove(mass: Skin.Mass, edge: number, y0: number, y1: number)
	mass.groove = { edge = edge, y0 = y0, y1 = math.min(y1, y0 + 130), rgb = Look.colours.line.rgb }
end

local function range(a: number, b: number): { number }
	local list = {}
	for i = a, b do
		table.insert(list, i)
	end
	return list
end

local SLOTS = { step = 7, high = 2.4 }
local WIDE = { step = 14, high = 3 }

function Types.HANGER(p: Plan)
	local n, T, U = p.n, p.T, p.U
	local middle = if n >= 5 then range(2, n - 1) elseif n == 4 then { 2, 3 } else { 2 }
	local centre = middle[math.ceil(#middle / 2)]
	local jaw, neck, head = 84 + 0.25 * U, T - 0.24 * U, T - 0.24 * U
	for _, i in middle do
		-- The column behind the mark stays blank.
		add(p, i, { y0 = 84, y1 = jaw, d = 10, colour = "stone", slots = if i ~= centre then SLOTS else nil })
		-- Tall dark bays, not rows of slots: the trunk is the tallest face over the plaza.
		local trunk = add(p, i, { y0 = jaw, y1 = neck, d = -4, colour = "coal" })
		trunk.bays = true
		if i == middle[1] and i ~= centre then
			groove(trunk, 1, jaw + 2, neck - 2)
		elseif i == middle[#middle] and i ~= centre then
			groove(trunk, -1, jaw + 2, neck - 2)
		end
	end
	for _, i in range(1, n) do
		if not table.find(middle, i) then
			add(p, i, { y0 = 84, y1 = 84 + 0.2 * U, d = 0, colour = "coal" })
		end
		add(p, i, { y0 = head, y1 = T, d = 8, colour = "steel", slots = { step = 14, high = 7 } })
	end
	local size = math.min(24, 0.25 * U - 8)
	mark(p, face(p, centre, math.min(10, p.capIn)), 0, 84 + 0.125 * U, size)
	upright(p, face(p, centre, -4), 0, jaw + 6, neck - 6)
	table.insert(p.signs, function()
		Tops.masts(put(p, n), p.cols[n], T)
	end)
end

function Types.SPLIT(p: Plan)
	local n, T, U = p.n, p.T, p.U
	local left = if n >= 4 then { 1, 2 } else { 1 }
	local slot = #left + 1
	local right = range(slot + 1, n)
	local high = T - 0.27 * U
	for _, i in left do
		local shaft = add(p, i, { y0 = 84, y1 = T - 4, d = 6, colour = "coal", slots = WIDE })
		if i == slot - 1 then
			groove(shaft, -1, 92, T - 30)
		end
	end
	add(p, slot, { y0 = 84, y1 = T - 0.3 * U, d = -20, colour = "deep" })
	for _, i in right do
		local shaft = add(p, i, {
			y0 = 84,
			y1 = high,
			d = 0,
			colour = if i == n and #right > 1 then "copper" else "steel",
			slots = WIDE,
		})
		if i == right[1] then
			groove(shaft, 1, 92, high - 6)
		end
	end
	for _, y in { 84 + 0.14 * U, 84 + 0.47 * U } do
		add(p, slot, { y0 = y, y1 = y + 14, d = -6, colour = "steel" })
	end
	-- A's top carries a slab that reaches over the slot.
	for _, i in left do
		add(p, i, { y0 = T - 4, y1 = T, d = 12, colour = "deep" })
	end
	table.insert(p.signs, function()
		local col = p.cols[slot - 1]
		local x0 = col.span(col.front - 6)
		put(p, slot - 1)("slot slab", x0 - 6, T - 4, col.front - 6, x0, T, col.front + 16, "deep")
	end)
	upright(p, face(p, slot - 1, math.min(6, p.capIn)), 0, 96, T - 12)
	mark(p, face(p, right[1], 0), 0, high - 20, math.min(24, (high - 84) / 3))
end

function Types.SHOULDER(p: Plan)
	local n, T, U = p.n, p.T, p.U
	local tops = if n >= 5
		then { T, T, T - 0.3 * U, T - 0.54 * U, T - 0.78 * U }
		elseif n == 4 then { T, T, T - 0.54 * U, T - 0.78 * U }
		elseif n == 3 then { T, T - 0.3 * U, T - 0.6 * U }
		else { T, T - 0.5 * U }
	for i = 1, n do
		local high = tops[i]
		-- The first column stays back, or it hides half of each letter on the fin beside it.
		local d = if i == 2 then 6 else 0
		local mass = add(
			p,
			i,
			{ y0 = 84, y1 = high - 4, d = d, colour = "slate", slots = if i ~= 2 then SLOTS else nil }
		)
		if (i == 2 or i == 3) and i < n then
			groove(mass, -1, 92, tops[i + 1] + 60)
		end
		add(p, i, { y0 = high - 4, y1 = high, d = d + 6, colour = "deep" })
	end
	-- The fin at the high end, with the name on both sides.
	local col = p.cols[1]
	local _, x1 = col.span(col.front)
	local z0, z1 = col.front - 14, col.front + 2
	table.insert(p.signs, function()
		put(p, 1)("fin", x1 - 4, 84, z0, x1, T + 32, z1, "bone")
	end)
	local zc = col.front - 8
	for _, s in { 1, -1 } do
		local x = if s > 0 then x1 else x1 - 4
		upright(p, col.frame * CF(x, 0, zc) * Angles(0, -s * math.pi / 2, 0), 0, 96, T + 24)
	end
	mark(p, backFace(p, 1, math.min(6, p.capOut)), 0, 115, 24)
end

function Types.STACK(p: Plan)
	local n, T, U = p.n, p.T, p.U
	local all = range(1, n)
	local short = if n >= 4 then range(1, n - 2) else range(1, n - 1)
	local shifted = range(2, n)
	local last = if n >= 4 then { n - 2, n - 1 } else { math.min(2, n) }
	local boxes = { all, short, shifted, short, last }
	local depths = { 4, 10, 0, 10, 4 }
	local high, waist = 0.176 * U, 0.024 * U
	local y = 84
	for b, columns in boxes do
		local y1 = if b == 5 then T else y + high
		for _, i in columns do
			local mass = add(p, i, {
				y0 = y,
				y1 = y1,
				d = depths[b],
				colour = if b == 2 then "ochre" else "coal",
				slots = if b ~= 3 then { step = 10, high = 3 } else nil,
			})
			if (b == 2 or b == 4) and i == columns[#columns] and i < n then
				groove(mass, -1, y + 3, y1 - 3)
			end
		end
		if b < 5 then
			for i = 1, n do
				add(p, i, { y0 = y1, y1 = y1 + waist, d = -8, colour = "deep" })
			end
		end
		y = y1 + waist
	end
	-- The name runs down the first two boxes, on one deep sign box that stands out as far as the second.
	local at = math.min(2, n)
	local out = math.min(10, p.capIn)
	upright(p, face(p, at, out), 0, 92, 84 + 2 * high + waist - 4, out - math.min(4, p.capIn) + 1.5)
	local third = math.min(3, n)
	mark(p, face(p, third, 0), 0, 84 + 2 * (high + waist) + high / 2, math.min(24, high - 8))
	table.insert(p.signs, function()
		Tops.lattice(put(p, last[1]), p.cols[last[1]], T)
	end)
end

return Types
