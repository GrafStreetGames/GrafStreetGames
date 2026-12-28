-- The reinforced test building (44 x 44, three storeys, six pillars, a core of four panels, one control room) and
-- the shooting targets used to time the strength classes. Greybox. Lune instances; only for the test place.
local roblox = require("@lune/roblox") :: any

local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local STOREY, CLEAR, STOREYS = 14, 11, 3

-- name = { Mat, Color, Material }
local LOOKS: { [string]: { any } } = {
	steel = { "steel", { 86, 138, 156 }, "Metal" }, -- a mid tone, unlike the dark frame and the pale walls
	armour = { "concrete", { 72, 104, 120 }, "Concrete" }, -- the faces of reinforced pieces
	bare = { "steel", { 188, 190, 196 }, "Metal" }, -- inside them: what shows when the faces are gone
	wall = { "concrete", { 204, 196, 180 }, "Concrete" },
	floor = { "concrete", { 128, 126, 124 }, "Concrete" },
	pale = { "cladding", { 234, 226, 208 }, "SmoothPlastic" },
	glass = { "glass", { 120, 180, 200 }, "Glass" },
	frame = { "concrete", { 46, 48, 56 }, "Slate" }, -- the ring girder: looks like, and is, nothing to shoot
	deck = { "concrete", { 46, 48, 56 }, "Slate" }, -- unbreakable: seamless dark stone
}

local Strongblock = {}

type Box = { number } -- low x, y, z, high x, y, z

local function box(piece: any, origin: any, look: string, b: Box): any
	local mat, color, material = table.unpack(LOOKS[look])
	local part = Instance.new("Part")
	part.Name = look
	part.Anchored = true
	part.TopSurface = roblox.Enum.SurfaceType.Smooth -- the default studs join touching parts
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part.Size = Vector3.new(b[4] - b[1], b[5] - b[2], b[6] - b[3])
	part.CFrame = origin * CFrame.new((b[1] + b[4]) / 2, (b[2] + b[5]) / 2, (b[3] + b[6]) / 2)
	part.Color = Color3.fromRGB(color[1], color[2], color[3])
	part.Material = roblox.Enum.Material[material]
	part.Transparency = if mat == "glass" then 0.4 else 0
	part:SetAttribute("Mat", mat)
	part.Parent = piece
	return part
end

local function structure(id: string, origin: any): any
	local model = Instance.new("Model")
	model.Name = id
	model:AddTag("MapStructure")
	model:SetAttribute("StructureId", id)
	model:SetAttribute("Kind", "building")
	model:SetAttribute("Origin", origin)
	return model
end

local function piece(
	model: any,
	id: string,
	role: string,
	storey: number,
	restsOn: { string },
	strength: string?
): any
	local made = Instance.new("Model")
	made.Name = id
	made:SetAttribute("PieceId", id)
	made:SetAttribute("Role", role)
	made:SetAttribute("Storey", storey)
	local joined = table.concat(restsOn, ",")
	assert(#joined <= 50, `RestsOn too long: {joined}`)
	made:SetAttribute("RestsOn", joined)
	if strength then
		made:SetAttribute("Strength", strength)
	end
	made.Parent = model
	return made
end

local function foundation(model: any, origin: any, width: number, depth: number)
	local ground = piece(model, "f", "foundation", 1, {}, "unbreakable")
	ground:SetAttribute("Unbreakable", true)
	for x = 0, width - 1, 16 do
		for z = 0, depth - 1, 16 do
			box(ground, origin, "deck", { x, 0, z, math.min(x + 16, width), 1, math.min(z + 16, depth) })
		end
	end
end

-- A 5 x 5 reinforced pillar, all flush: a foot and a head of steel 2 high, steel corners the full height, a
-- 3 x 3 steel core, and eight dark blocks between the corners that fall off as it is worn.
local function pillar(made: any, origin: any, x: number, y: number, z: number, height: number)
	local low, high = y + 2, y + height - 2
	box(made, origin, "steel", { x, y, z, x + 5, low, z + 5 })
	box(made, origin, "steel", { x, high, z, x + 5, y + height, z + 5 })
	box(made, origin, "bare", { x + 1, low, z + 1, x + 4, high, z + 4 })
	for _, at in { { 0, 0 }, { 4, 0 }, { 0, 4 }, { 4, 4 } } do
		box(made, origin, "steel", { x + at[1], low, z + at[2], x + at[1] + 1, high, z + at[2] + 1 })
	end
	local middle = low + math.floor((high - low) / 2)
	for _, tier in { { low, middle }, { middle, high } } do
		for _, side in
			{
				{ 1, 0, 4, 1 },
				{ 1, 4, 4, 5 },
				{ 0, 1, 1, 4 },
				{ 4, 1, 5, 4 },
			}
		do
			local block = box(
				made,
				origin,
				"armour",
				{ x + side[1], tier[1], z + side[2], x + side[3], tier[2], z + side[4] }
			)
			block:SetAttribute("Cladding", true)
		end
	end
end

-- A 3 stud thick panel framed in steel (2 high at foot and head when upright, 1 elsewhere): a steel plate in the
-- middle, dark blocks on both faces.
-- `thin` is the axis through the panel (1 x, 2 y, 3 z), `long` the axis its two blocks a face are split along.
local function panel(made: any, origin: any, low: { number }, high: { number }, thin: number, long: number)
	local short = 6 - thin - long
	local function part(
		look: string,
		t0: number,
		t1: number,
		l0: number,
		l1: number,
		s0: number,
		s1: number
	): any
		local b = { 0, 0, 0, 0, 0, 0 }
		b[thin], b[thin + 3] = t0, t1
		b[long], b[long + 3] = l0, l1
		b[short], b[short + 3] = s0, s1
		return box(made, origin, look, b)
	end
	local t0, t1 = low[thin], high[thin]
	local l0, l1 = low[long], high[long]
	local s0, s1 = low[short], high[short]
	local edge = if short == 2 then 2 else 1
	part("steel", t0, t1, l0, l1, s0, s0 + edge)
	part("steel", t0, t1, l0, l1, s1 - edge, s1)
	part("steel", t0, t1, l0, l0 + 1, s0 + edge, s1 - edge)
	part("steel", t0, t1, l1 - 1, l1, s0 + edge, s1 - edge)
	part("bare", t0 + 1, t1 - 1, l0 + 1, l1 - 1, s0 + edge, s1 - edge)
	local middle = math.floor((l0 + l1) / 2)
	for _, face in { { t0, t0 + 1 }, { t1 - 1, t1 } } do
		for _, half in { { l0 + 1, middle }, { middle, l1 - 1 } } do
			part("armour", face[1], face[2], half[1], half[2], s0 + edge, s1 - edge):SetAttribute(
				"Cladding",
				true
			)
		end
	end
end

-- A wall between `from` and `to` along x (axis 1) or z (axis 3) in big blocks, with an optional gap.
local function wall(
	made: any,
	origin: any,
	look: string,
	axis: number,
	at: number,
	thick: number,
	from: number,
	to: number,
	y: number,
	gap: { number }? -- { from, to, height }
)
	local function put(u0: number, u1: number, y0: number, y1: number, mat: string)
		local step = math.max(1, math.ceil((u1 - u0) / 9))
		for i = 0, step - 1 do
			local a = math.floor(u0 + (u1 - u0) * i / step)
			local b = math.floor(u0 + (u1 - u0) * (i + 1) / step)
			if i == 0 then
				a = u0
			end
			if i == step - 1 then
				b = u1
			end
			local made_: Box = if axis == 1
				then { a, y0, at, b, y1, at + thick }
				else { at, y0, a, at + thick, y1, b }
			box(made, origin, mat, made_)
		end
	end
	if gap then
		put(from, gap[1], y, y + CLEAR, look)
		put(gap[2], to, y, y + CLEAR, look)
		if gap[3] < CLEAR then
			put(gap[1], gap[2], y + gap[3], y + CLEAR, look)
		end
	else
		put(from, to, y, y + CLEAR, look)
	end
end

local PILLARS = { { 0, 0 }, { 19.5, 0 }, { 39, 0 }, { 0, 39 }, { 19.5, 39 }, { 39, 39 } }
-- Floor bays: low x, z, high x, z; the two pillars and the core panel each rests on.
local BAYS = {
	{ 5, 5, 22, 16, 1, 2, 1 },
	{ 22, 5, 39, 16, 2, 3, 1 },
	{ 5, 28, 22, 39, 4, 5, 2 },
	{ 22, 28, 39, 39, 5, 6, 2 },
	{ 5, 16, 16, 28, 1, 4, 3 },
	{ 28, 16, 39, 28, 3, 6, 4 },
}

-- Returns the building and a folder with its control room box, entries and rubble-free boxes.
function Strongblock.build(options: { id: string, origin: any, objective: boolean? }): (any, any)
	local origin = options.origin
	local model = structure(options.id, origin)
	model:SetAttribute("Reinforced", true)
	if options.objective then
		model:SetAttribute("CanFall", false)
	end
	foundation(model, origin, 44, 44)

	for storey = 1, STOREYS do
		local y = 1 + (storey - 1) * STOREY
		local deck, top = y + CLEAR, y + STOREY
		local role = if storey == STOREYS then "roof" else "slab"
		local below = storey - 1
		for i, at in PILLARS do
			local under = if storey == 1 then { "f" } else { `p{below}{i}`, `r{below}` }
			pillar(piece(model, `p{storey}{i}`, "pier", storey, under), origin, at[1], y, at[2], CLEAR)
		end
		-- The core: north, south, west, east.
		for i, c in { { 16, 16, 28, 19 }, { 16, 25, 28, 28 }, { 16, 19, 19, 25 }, { 25, 19, 28, 25 } } do
			local under = if storey == 1 then { "f" } else { `c{below}{i}`, `r{below}` }
			local made = piece(
				model,
				`c{storey}{i}`,
				"core",
				storey,
				under,
				if options.objective then "unbreakable" else nil
			)
			local along = if i <= 2 then 1 else 3
			panel(made, origin, { c[1], y, c[2] }, { c[3], deck, c[4] }, 4 - along, along)
		end

		-- The ring girder, the frame on the core and the pillars, with a tile over every pillar.
		local holds = {}
		for i = 1, 4 do
			table.insert(holds, `c{storey}{i}`)
		end
		for i = 1, #PILLARS do
			table.insert(holds, `p{storey}{i}`)
		end
		local ring = piece(model, `r{storey}`, "ring", storey, holds)
		for i, at in PILLARS do
			box(ring, origin, "frame", { at[1], deck, at[2], at[1] + 5, top, at[2] + 5 }):SetAttribute(
				"SagsWith",
				`p{storey}{i}`
			)
		end
		for _, z in { 0, 39 } do
			box(ring, origin, "frame", { 5, deck, z, 19.5, top, z + 5 })
			box(ring, origin, "frame", { 24.5, deck, z, 39, top, z + 5 })
		end
		for _, x in { 0, 39 } do
			box(ring, origin, "frame", { x, deck, 5, x + 5, top, 39 })
		end
		box(ring, origin, "frame", { 16, deck, 16, 28, top, 28 })
		if storey == 1 then
			-- The landing under the upper stair and the two beams under the control room's reinforced floor:
			-- on the frame, so no pillar or floor bay takes them away.
			box(ring, origin, "frame", { 24, deck, 8, 39, top, 14 })
			box(ring, origin, "frame", { 28, deck, 16, 39, top, 18 })
			box(ring, origin, "frame", { 28, deck, 26, 39, top, 28 })
		end

		for i, b in BAYS do
			local under = { `p{storey}{b[5]}`, `p{storey}{b[6]}`, `c{storey}{b[7]}` }
			local made = piece(model, `b{storey}{i}`, role, storey, under)
			local function floor(x0: number, z0: number, x1: number, z1: number)
				box(made, origin, "floor", { x0, deck + 1, z0, x1, top, z1 })
			end
			if storey == 2 and i == 2 then
				-- The hatch to the top storey, over the head of the stair.
				floor(22, 5, 30, 16)
				floor(38, 5, 39, 16)
				floor(30, 5, 38, 8)
				floor(30, 14, 38, 16)
			elseif storey == 1 and i == 2 then
				-- Round the landing of the upper stair.
				floor(22, 5, 39, 8)
				floor(22, 14, 39, 16)
				floor(22, 8, 24, 14)
			elseif storey == 1 and i == 5 then
				-- The way into the control room from below: a 6 x 8 hatch.
				floor(5, 16, 8, 28)
				floor(14, 16, 16, 28)
				floor(8, 16, 14, 18)
				floor(8, 26, 14, 28)
			elseif storey == 1 and i == 6 then
				-- Round the reinforced floor of the control room.
				floor(28, 18, 29, 26)
				floor(37, 18, 39, 26)
				local plate = piece(model, "v1", "slab", 1, { "r1" }, "reinforced")
				panel(plate, origin, { 29, deck, 18 }, { 37, top, 26 }, 2, 1)
			else
				floor(b[1], b[2], b[3], b[4])
			end
		end

		-- The outer walls stand on the frame of the storey below.
		local function span(i: number): any
			local under = if storey == 1 then { "f" } else { `r{below}` }
			return piece(model, `w{storey}{i}`, "wall", storey, under)
		end
		local door = function(from: number)
			return if storey <= 2 then { from, from + 6, 9 } else nil
		end
		local north = span(1)
		wall(north, origin, "wall", 1, 0, 2, 5, 19.5, y, door(9))
		wall(span(2), origin, "wall", 1, 0, 2, 24.5, 39, y, nil)
		for i, x in { { 5, 19.5 }, { 24.5, 39 } } do
			local made = span(2 + i)
			if storey == 1 then
				-- A shop front: one stud of glass between pale panels.
				made:SetAttribute("Strength", "weak")
				wall(made, origin, "glass", 1, 43, 1, x[1] + 3, x[2] - 3, y, nil)
				wall(made, origin, "pale", 1, 43, 1, x[1], x[1] + 3, y, nil)
				wall(made, origin, "pale", 1, 43, 1, x[2] - 3, x[2], y, nil)
			else
				wall(made, origin, "wall", 1, 42, 2, x[1], x[2], y, nil)
			end
		end
		wall(span(5), origin, "wall", 3, 0, 2, 5, 39, y, if storey == 2 then { 19, 25, 9 } else nil)
		local east = span(6)
		if storey == 1 then
			east:SetAttribute("Strength", "weak")
			wall(east, origin, "pale", 3, 43, 1, 5, 39, y, nil)
		else
			wall(east, origin, "wall", 3, 42, 2, 5, 39, y, nil)
		end
	end

	-- Two chunky stairs of seven 2-high steps, each up into a hatch: into the control room and on to the top.
	local function stair(id: string, storey: number, under: string, step: (number) -> { number })
		-- Reinforced, so that the way up is not shot away for next to nothing.
		local made = piece(model, id, "stair", storey, { under }, "reinforced")
		local y = 1 + (storey - 1) * STOREY
		for k = 1, 7 do
			local at = step(k)
			box(made, origin, "steel", { at[1], y, at[2], at[3], y + 2 * k, at[4] })
		end
	end
	stair("t1", 1, "f", function(k)
		return { 8, 10 + 2 * k, 14, 12 + 2 * k }
	end)
	stair("t2", 2, "r1", function(k)
		return { 22 + 2 * k, 8, 24 + 2 * k, 14 }
	end)

	-- The control room is the second storey.
	local room = Instance.new("Folder")
	room.Name = `{options.id}_room`
	local function marker(name: string, tags: { string }, b: Box)
		local part = box(room, origin, "pale", b)
		part.Name = name
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part:SetAttribute("Mat", nil)
		part:SetAttribute("RoomId", options.id)
		for _, tag in tags do
			part:AddTag(tag)
		end
	end
	local y = 1 + STOREY
	marker("ControlRoom", { "ControlRoom" }, { 2, y, 2, 42, y + CLEAR, 42 })
	marker("EntryNorth", { "RoomEntry", "RubbleFree" }, { 9, y, 0, 15, y + 9, 5 })
	marker("EntryWest", { "RoomEntry", "RubbleFree" }, { 0, y, 19, 5, y + 9, 25 })
	marker("EntryBelow", { "RoomEntry", "RubbleFree" }, { 8, y - 4, 18, 14, y + 1, 26 })
	marker("EntryAbove", { "RoomEntry", "RubbleFree" }, { 30, y + CLEAR, 8, 38, y + STOREY + 2, 14 })
	return model, room
end

-- One target of each class for one gun: a weak wall, a normal wall, a pillar and (if asked) a floor bay stood up.
-- Each is its own structure, so losing one changes nothing else. `origin` is the low corner of the row.
function Strongblock.range(id: string, origin: any, floorBay: boolean): { any }
	local out = {}
	local function target(name: string, x: number, width: number, build: (any, any) -> ())
		local at = origin * CFrame.new(x, 0, 0)
		local model = structure(`{id}_{name}`, at)
		foundation(model, at, width, 5)
		build(model, at)
		table.insert(out, model)
	end
	target("weak", 0, 10, function(model, at)
		wall(piece(model, "w", "wall", 1, { "f" }, "weak"), at, "pale", 1, 0, 1, 0, 10, 1, nil)
	end)
	target("normal", 14, 10, function(model, at)
		wall(piece(model, "w", "wall", 1, { "f" }), at, "wall", 1, 0, 2, 0, 10, 1, nil)
	end)
	target("pillar", 28, 5, function(model, at)
		pillar(piece(model, "p", "pier", 1, { "f" }), at, 0, 1, 0, CLEAR)
	end)
	if floorBay then
		target("floor", 38, 8, function(model, at)
			panel(piece(model, "v", "slab", 1, { "f" }, "reinforced"), at, { 0, 1, 0 }, { 8, 9, 3 }, 3, 1)
		end)
	end
	return out
end

return Strongblock
