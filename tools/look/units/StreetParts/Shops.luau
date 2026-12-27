--!strict
-- Ground floor shop fronts, four studs deep, that stand in front of the Arcade, the corner block and the landmark.
local Kit = require("../../kit")
local Palette = require("../../palette")
local Shapes = require("./Shapes")
local Types = require("../../types")

type Kit = Kit.Kit
type Wall = Shapes.Wall
type Pane = Types.Pane
type Rgb = Types.Rgb

local HIGH, DEEP = 11, 4
local detail, soft = Shapes.detail, Shapes.soft
local gui = Palette.gui

type Front = {
	kind: string,
	w: number,
	wall: string,
	light: string,
	second: string,
	awning: { string }?,
	lamp: boolean?,
}

-- From left to right, seen from the plaza.
local ARCADE: { Front } = {
	{ kind = "shutter", w = 11, wall = "wallBrown", light = "amber", second = "orange" },
	{
		kind = "shop",
		w = 16,
		wall = "wallWarm",
		light = "amber",
		second = "orange",
		awning = { "wallRust", "wallPale" },
		lamp = true,
	},
	{ kind = "door", w = 7, wall = "wallSlate", light = "mint", second = "cyan" },
	{ kind = "windows", w = 19, wall = "wallGrey", light = "coral", second = "orange", lamp = true },
	{ kind = "machines", w = 9, wall = "wallSlate", light = "cyan", second = "blue" },
	{
		kind = "shop",
		w = 13,
		wall = "wallBrown",
		light = "orange",
		second = "amberPale",
		awning = { "wallBlue", "trimLight" },
	},
	{ kind = "service", w = 8, wall = "wallWarm", light = "red", second = "amber" },
	{ kind = "windows", w = 11, wall = "wallRust", light = "amberPale", second = "amber" },
	{ kind = "door", w = 6, wall = "wallBrown", light = "coral", second = "red" },
}
local CORNER: { Front } = {
	{ kind = "windows", w = 9, wall = "wallBrown", light = "amber", second = "orange" },
	{
		kind = "shop",
		w = 14,
		wall = "wallSlate",
		light = "amberPale",
		second = "mint",
		awning = { "wallRust", "trim" },
		lamp = true,
	},
	{ kind = "shutter", w = 9, wall = "wallRust", light = "red", second = "amber" },
}

local GOODS: { Rgb } =
	{ gui.red, gui.orange, gui.mint, gui.cream, gui.lime, gui.cyan, { 120, 52, 34 }, { 86, 40, 40 } }

-- Dark frame around every front: end pillars, plinth, head beam with a stepped cornice, roof.
local function shell(wall: Wall, u: number, front: Front)
	local w = front.w
	local colour = front.wall
	wall:box(u, 0, 0, w, HIGH, 0.5, Shapes.shade(colour, 0.7))
	wall:box(u, 0, 0.5, 1, HIGH - 2.5, DEEP - 0.5, colour)
	wall:box(u + w - 1, 0, 0.5, 1, HIGH - 2.5, DEEP - 0.5, colour)
	wall:box(u, HIGH - 2.5, 0.5, w, 2.5, DEEP - 0.5, Shapes.shade(colour, 1.15))
	wall:box(u, HIGH, 0, w, 0.5, DEEP + 0.6, "trim")
	wall:box(u, HIGH - 0.6, DEEP, w, 0.6, 0.3, "trimLight", detail)
	wall:box(u + 0.3, 0, DEEP, 0.9, 1.2, 0.3, "trim", detail)
	wall:box(u + w - 1.2, 0, DEEP, 0.9, 1.2, 0.3, "trim", detail)
	-- Roof clutter.
	local at = u + 1 + Shapes.hash(u, 1, 1) * (w - 5)
	wall:box(at, HIGH + 0.5, 1, 3, 1.5, 2, "wallGrey", detail)
	wall:box(at + 0.4, HIGH + 0.8, 3, 1.6, 0.9, 0.2, "trim", soft)
end

local function awning(wall: Wall, u: number, w: number, colours: { string })
	for step = 0, 3 do
		local x, index = 0, 0
		while x < w do
			local wide = math.min(if index % 3 == 1 then 1.5 else 2, w - x)
			wall:box(
				u + x,
				HIGH - 2.2 - step * 0.45,
				DEEP - 0.1 + step * 0.8,
				wide,
				0.5,
				if step == 0 then 1.3 else 0.95,
				Shapes.shade(colours[index % 2 + 1], 1.25),
				detail
			)
			x += wide
			index += 1
		end
	end
	wall:glow(u + 1, HIGH - 2.5, DEEP + 0.4, w - 2, 0.35, 0.3, "lampSoft")
end

local function shop(wall: Wall, u: number, front: Front, seed: number)
	local w = front.w
	local random = Kit.random(900 + seed)
	local inner = w - 2
	local high = HIGH - 2.5
	-- Lit back wall: shelves full of goods, darker at the floor.
	local panes: { Pane } = {
		{ u = 0, v = 0, w = inner, h = high, colour = gui[front.light] },
		{ u = 0, v = 0, w = inner, h = 2.6, colour = { 120, 58, 30 } },
	}
	for shelf = 0, 2 do
		local v = 3.4 + shelf * 1.7
		table.insert(panes, { u = 0, v = v - 0.2, w = inner, h = 0.2, colour = { 92, 46, 26 } })
		local x = 0.4
		while x < inner - 0.8 do
			local wide = 0.4 + math.floor(random() * 3) * 0.25
			if random() > 0.22 then
				table.insert(panes, {
					u = x,
					v = v,
					w = wide,
					h = 0.5 + math.floor(random() * 3) * 0.25,
					colour = GOODS[1 + math.floor(random() * #GOODS)],
				})
			end
			x += wide + 0.15
		end
	end
	wall:panel(u + 1, 0, 0.5, inner, high, panes, { mirror = false })
	-- Door gap on the right, counter and goods on the left.
	local counter = inner - 4
	wall:box(u + 1, 0, 2.6, counter, 3, 1.2, Shapes.shade(front.wall, 0.9))
	wall:box(u + 1, 3, 2.4, counter + 0.3, 0.35, 1.8, "wood")
	wall:glow(u + 1.2, 0.5, 3.8, counter - 0.4, 0.2, 0.15, "ember")
	local x = 0.4
	while x < counter - 1.2 do
		local wide = 0.6 + random() * 0.8
		wall:box(
			u + 1 + x,
			3.35,
			2.7,
			wide,
			0.5 + random() * 1.1,
			0.8,
			({ "steelRed", "brass", "wallPale", "wallBlue" })[1 + math.floor(random() * 4)],
			detail
		)
		x += wide + 0.3 + random() * 0.9
	end
	wall:box(u + 1 + counter, 0, 3.4, 0.4, high, 0.4, "steel", detail)
	wall:box(u + 1 + counter * 0.45, 3.3, 3.5, 0.3, high - 3.3, 0.3, "steel", detail)
	wall:box(u + 1, high - 1.6, 3.5, inner, 0.3, 0.3, "steel", detail)
	-- Hanging lanterns and a header strip.
	for lantern = 0, 2 do
		local spot = u + 2 + lantern * (inner - 3) / 2 + random() * 0.6
		wall:box(spot + 0.3, high - 1, 2.2, 0.15, 1, 0.15, "steel", soft)
		wall:glow(spot, high - 2, 1.9, 0.8, 1, 0.8, if lantern == 1 then "lamp" else "orange", true)
	end
	wall:light(u + w / 2, 6.5, DEEP + 1.5, "lamp", 20, 0.9)
	wall:haze(u + 1, 1, DEEP, w - 2, 5, 3, "lamp", 0.94)
end

local function shutter(wall: Wall, u: number, front: Front)
	local inner = front.w - 2
	for slat = 0, 15 do
		wall:box(
			u + 1,
			slat * 0.53,
			DEEP - (if slat % 2 == 0 then 1.4 else 1.2),
			inner,
			0.53,
			0.5,
			Shapes.shade(if slat % 5 == 3 then "wallRust" else "wallGrey", if slat % 2 == 0 then 1 else 1.3),
			{ detail = slat % 4 ~= 0 }
		)
	end
	-- Stepped mark painted on the slats, a half-open slit of light at the floor.
	wall:glow(u + 1.3, 0.05, DEEP - 0.7, inner - 0.6, 0.3, 0.12, "amber", true)
	wall:box(u + inner * 0.3, 2.6, DEEP - 0.68, 2.4, 0.5, 0.12, "steelRed", soft)
	wall:box(u + inner * 0.3 + 1, 3.1, DEEP - 0.68, 2.4, 0.5, 0.12, "steelRed", soft)
	wall:box(u + inner * 0.3 + 2, 3.6, DEEP - 0.68, 2.4, 0.5, 0.12, "steelRed", soft)
	wall:box(u + front.w * 0.4, HIGH - 2, DEEP, 2.4, 0.5, 1.4, "steel", detail)
	wall:glow(u + front.w * 0.4 + 0.2, HIGH - 2.3, DEEP + 0.2, 2, 0.3, 1, "lamp")
end

local function door(wall: Wall, u: number, front: Front)
	local inner = front.w - 2
	-- Stepped arch, three layers deep.
	for layer = 0, 2 do
		local inset = 1 + layer * 0.4
		local out = DEEP - 0.5 - layer * 0.9
		wall:box(u + inset, 0, out - 0.4, 0.4, 7.8 - layer * 0.5, 0.9, "trimLight", detail)
		wall:box(u + front.w - inset - 0.4, 0, out - 0.4, 0.4, 7.8 - layer * 0.5, 0.9, "trimLight", detail)
		wall:box(
			u + inset,
			7.8 - layer * 0.5,
			out - 0.4,
			front.w - inset * 2,
			0.7,
			0.9,
			if layer == 1 then "trim" else "wallGrey",
			detail
		)
	end
	wall:box(u + 1, 0, 0.5, inner, 0.3, DEEP - 0.5, "kerb")
	wall:box(u + 1, 0, 0.5, inner, 7, 0.8, "trim")
	local mid = front.w / 2
	wall:panel(u + mid - 1.1, 3.8, 1.3, 2.2, 2.4, {
		{ u = 0, v = 0, w = 1, h = 1, colour = gui[front.light] },
		{ u = 1.2, v = 0, w = 1, h = 1, colour = gui[front.second] },
		{ u = 0, v = 1.2, w = 1, h = 1.2, colour = gui[front.light] },
		{ u = 1.2, v = 1.2, w = 1, h = 1.2, colour = gui[front.light] },
	})
	wall:box(u + mid + 0.9, 2.6, 1.3, 0.3, 0.7, 0.3, "brass", detail)
	wall:glow(
		u + mid - 1.2,
		HIGH - 2.2,
		DEEP,
		2.4,
		0.4,
		0.6,
		if front.light == "mint" then "teal" else "orange"
	)
	wall:box(u + mid - 1.5, HIGH - 1.8, DEEP, 3, 0.35, 1.2, "steel", detail)
end

local function windows(wall: Wall, u: number, front: Front, seed: number)
	local inner = front.w - 2
	local random = Kit.random(300 + seed)
	local panes: { Pane } = {}
	local x = 0.3
	while x < inner - 1.4 do
		local wide = if random() > 0.7 then 2.6 else 1.7
		wide = math.min(wide, inner - x - 0.3)
		if random() > 0.14 then
			local colour = gui[if random() > 0.85 then front.second else front.light]
			table.insert(panes, { u = x, v = 0, w = wide, h = 4.4, colour = colour })
			-- Furniture and people-sized shadows behind the glass, in the same hue.
			table.insert(panes, {
				u = x + random() * wide * 0.4,
				v = 0,
				w = wide * 0.5,
				h = 0.6 + math.floor(random() * 5) * 0.4,
				colour = { colour[1] * 0.72, colour[2] * 0.6, colour[3] * 0.55 },
			})
		end
		x += wide + 0.6 + (if random() > 0.8 then 0.8 else 0)
	end
	wall:panel(u + 1, 3, 1.6, inner, 4.6, panes, { back = { 26, 20, 26 } })
	wall:box(u + 1, 0, 0.5, inner, 2.8, 2.6, Shapes.shade(front.wall, 1.25))
	wall:box(u + 0.6, 2.6, 0.5, front.w - 1.2, 0.4, 3.4, Shapes.shade(front.wall, 1.5))
	wall:box(u + 1, 7.7, 0.5, inner, 0.8, 1.3, "trim", detail)
	-- Thin bars in front of some panes, an air unit below.
	for bar = 0, math.floor(inner / 3.4) do
		wall:box(u + 1.6 + bar * 3.4, 3, 2.6, 0.35, 5.5, 0.4, "trim", soft)
	end
	wall:box(u + 2, 0.5, 3.1, 3, 1.8, 0.8, "wallPale", detail)
	wall:box(u + 2.4, 0.8, 3.9, 1.2, 1.2, 0.15, "trim", soft)
	wall:box(u + 4, 0.8, 3.9, 0.6, 0.3, 0.15, "steel", soft)
	if front.lamp then
		local tint = if front.light == "coral" then "coral" else "lamp"
		wall:light(u + front.w / 2, 5.5, DEEP + 0.8, tint, 18, 0.8)
		wall:haze(u + 1, 1, DEEP, front.w - 2, 6, 2, tint, 0.93)
	end
end

local function machines(wall: Wall, u: number, front: Front, seed: number)
	local random = Kit.random(500 + seed)
	for index, machine in { { 1.2, "wallBlue", front.light }, { 4.8, "wallRust", front.second } } do
		local at, colour, light = u + machine[1] :: number, machine[2] :: string, machine[3] :: string
		wall:box(at, 0, 1, 3, 7.4, 2.4, colour)
		wall:box(at - 0.15, 7.4, 0.9, 3.3, 0.4, 2.7, "trimLight", detail)
		wall:box(at + 0.2, 0.7, 3.4, 1.6, 0.8, 0.15, "black", soft)
		local panes: { Pane } = {}
		for row = 0, 4 do
			for column = 0, 2 do
				local kind = random()
				table.insert(panes, {
					u = 0.2 + column * 0.65,
					v = 0.2 + row * 0.9,
					w = 0.5,
					h = 0.65,
					colour = if kind > 0.6 then gui.cream elseif kind > 0.25 then gui[light] else gui.orange,
				})
			end
		end
		wall:panel(at + 0.25, 2.1, 3.4, 2.1, 4.8, panes, { back = { 18, 30, 44 } })
		wall:glow(at + 2.55, 3.6, 3.4, 0.25, 1.6, 0.12, if index == 1 then "teal" else "red", true)
	end
	wall:light(u + front.w / 2, 4, DEEP + 1, "cyan", 13, 1)
end

-- Square housing with a stepped cross as fan blades.
local function fan(wall: Wall, u: number, v: number)
	wall:box(u, v, 1.3, 3.4, 3.4, 0.4, "trim", detail)
	wall:box(u, v, 1.7, 3.4, 0.4, 0.5, "trimLight", soft)
	wall:box(u, v + 3, 1.7, 3.4, 0.4, 0.5, "trimLight", soft)
	wall:box(u, v + 0.4, 1.7, 0.4, 2.6, 0.5, "trimLight", soft)
	wall:box(u + 3, v + 0.4, 1.7, 0.4, 2.6, 0.5, "trimLight", soft)
	for step = 0, 4 do
		local at = 0.6 + step * 0.45
		wall:box(u + at, v + at, 1.7, 0.45, 0.45, 0.25, "wallPale", soft)
		if step ~= 2 then
			wall:box(u + at, v + 2.4 - step * 0.45, 1.7, 0.45, 0.45, 0.25, "wallPale", soft)
		end
	end
end

local function service(wall: Wall, u: number, front: Front)
	-- Back-of-house wall: ducts, pipes, a big stepped fan and meters.
	wall:box(u + 1, 0, 0.5, front.w - 2, HIGH - 2.5, 0.8, Shapes.shade(front.wall, 1.2))
	fan(wall, u + 1.5, 3.2)
	for index, x in { 5.3, 6.1 } do
		wall:box(
			u + x,
			0,
			1.3 + index * 0.2,
			0.5,
			HIGH - 2.5,
			0.5,
			if index == 1 then "steelRed" else "brass",
			detail
		)
		wall:box(u + x - 0.15, 4 + index, 1.2 + index * 0.2, 0.8, 0.5, 0.8, "trimLight", soft)
	end
	wall:box(u + 1.4, 0, 1.3, 2.6, 2.4, 1.4, "wallPale")
	wall:box(u + 1.7, 0.4, 2.7, 0.9, 1.6, 0.15, "trim", soft)
	wall:glow(u + 3.2, 1.6, 2.7, 0.4, 0.3, 0.12, "red")
end

local function row(wall: Wall, fronts: { Front }, seed: number)
	local u = 0
	for index, front in fronts do
		shell(wall, u, front)
		if front.kind == "shop" then
			shop(wall, u, front, seed + index)
		elseif front.kind == "shutter" then
			shutter(wall, u, front)
		elseif front.kind == "door" then
			door(wall, u, front)
		elseif front.kind == "windows" then
			windows(wall, u, front, seed + index)
		elseif front.kind == "machines" then
			machines(wall, u, front, seed + index)
		else
			service(wall, u, front)
		end
		if front.awning then
			awning(wall, u, front.w, front.awning)
		end
		u += front.w
	end
end

-- Tall entrance of the landmark: stepped frames around a bright door, light columns left and right.
local function entrance(kit: Kit)
	kit:group("Entrance")
	local wall = Shapes.wall(kit, "+z", 3, 0.5, -142)
	local wide = 24
	for layer = 0, 3 do
		local inset, high, out = layer * 1.5, 22 - layer * 2.2, 5 - layer
		local colour = if layer % 2 == 0 then "wallGrey" else "trim"
		wall:box(inset, 0, 0, 1.5, high, out, colour)
		wall:box(wide - inset - 1.5, 0, 0, 1.5, high, out, colour)
		wall:box(inset, high, 0, wide - inset * 2, 2.2, out, if layer == 1 then "trimLight" else colour)
	end
	local cyan: { Pane }, warm: { Pane } = {}, {}
	local random = Kit.random(66)
	for v = 0.4, 13, 1.1 do
		for column = 0, 1 do
			if random() > 0.3 then
				table.insert(cyan, {
					u = 0.2 + column * 0.65,
					v = v,
					w = 0.45,
					h = 0.7,
					colour = if random() > 0.3 then gui.cyan else gui.cream,
				})
			end
		end
	end
	for _, u in { 0, wide - 1.5 } do
		wall:panel(u, 3, 5, 1.5, 14, cyan)
	end
	-- Glowing doors: pale core, amber blocks towards the edges.
	table.insert(warm, { u = 0, v = 0, w = 12, h = 15, colour = gui.amber })
	table.insert(warm, { u = 3.6, v = 0, w = 4.8, h = 13, colour = gui.amberPale })
	table.insert(warm, { u = 4.8, v = 0, w = 2.4, h = 11, colour = gui.cream })
	for _ = 1, 34 do
		local side = if random() > 0.5 then 0 else 8.4
		table.insert(warm, {
			u = side + math.floor(random() * 6) * 0.6,
			v = math.floor(random() * 24) * 0.6,
			w = 0.6,
			h = 0.6 + math.floor(random() * 4) * 0.6,
			colour = if random() > 0.5 then gui.orange else gui.amberPale,
		})
	end
	wall:panel(6, 0, 0.3, 12, 15, warm, { bright = 1.25 })
	for _, u in { 6, 7.9, 9.3, 14.3, 15.7, 17.6 } do
		wall:box(u, 0, 0.7, 0.4, 15, 0.5, "trim")
	end
	wall:box(6, 9, 0.7, 12, 0.4, 0.5, "trim", detail)
	wall:glow(5.6, 0, 1.1, 0.3, 15.2, 1.2, "teal")
	wall:glow(18.1, 0, 1.1, 0.3, 15.2, 1.2, "teal")
	wall:glow(1.6, 24.1, 4.8, wide - 3.2, 0.4, 0.4, "teal")
	for step = 0, 2 do
		wall:box(4 - step, -0.5, 5, 16 + step * 2, 0.5 + (2 - step) * 0.35, 1.4 * (step + 1), "kerb")
	end
	wall:light(12, 7, 7, "lamp", 34, 1.5)
	wall:haze(4, 1, 3, 16, 12, 6, "lamp", 0.92)
end

return function(kit: Kit)
	kit:group("ArcadeShops")
	row(Shapes.wall(kit, "+x", -60, 0.5, 28), ARCADE, 0)
	kit:group("CornerShops")
	row(Shapes.wall(kit, "+z", -42, 0.5, -112), CORNER, 40)
	entrance(kit)
end
