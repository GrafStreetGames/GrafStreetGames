--!strict
-- GREYBOX of the whole curved city, so that a match can be played before the teams finish their parts. Each team's
-- init.luau calls what it needs from here and replaces it lot by lot. Nothing here is finished art.
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local Curves = require("./Curves")
local Frame = require("../frame")
local Glass = require("./Glass")
local Layout = require("../layout")
local RunWall = require("./RunWall")
local SketchDraw = require("./SketchDraw")

local V, CF = r.Vector3, r.CFrame

local Greybox = {}

local PAVE, STREET, PAINT, FLOOR = { 146, 142, 134 }, { 84, 86, 92 }, { 196, 160, 84 }, { 150, 146, 138 }
local TRIM, WALL = { 150, 148, 142 }, { 58, 62, 72 }
local TEAM = { { 62, 118, 180 }, { 190, 104, 58 } }

local STRENGTH: { [string]: string } = {
	["breakable glass"] = "weak",
	["breakable wall"] = "weak",
	parapet = "normal",
	column = "reinforced",
	stair = "reinforced",
	["stair core"] = "reinforced",
}

-- The sketch drawing, made of kit parts. Wide glass is cut into panes.
local function drawing(k: any): any
	local d: any
	local function make(name: string, size: any, at: any, rgb: { number }, o: any)
		local options = {
			class = if o and o.wedge then "WedgePart" else nil,
			solid = if o then o.solid else nil,
			clear = if o then o.clear else nil,
			material = if o and o.glow then "Neon" elseif o and o.clear then "Glass" else nil,
		}
		local part = Frame.part(k, d.group, name, size, at, rgb, options, d.frame)
		part:SetAttribute("Strength", STRENGTH[name] or "unbreakable")
		if name == "breakable glass" then
			part:AddTag("BreakablePane")
		end
	end
	d = SketchDraw.new(function(name, size, at, rgb, o)
		if name ~= "breakable glass" then
			make(name, size, at, rgb, o)
			return
		end
		local alongX = size.X >= size.Z
		local long = if alongX then size.X else size.Z
		local n = math.ceil(long / Glass.MaxWidth - 1e-6)
		local each = long / n
		for i = 1, n do
			local u = -long / 2 + (i - 0.5) * each
			local piece = if alongX then V.new(each, size.Y, size.Z) else V.new(size.X, size.Y, each)
			make(name, piece, at * CF.new(if alongX then u else 0, 0, if alongX then 0 else u), rgb, o)
		end
	end)
	return d
end

-- The hall of one lot that is fought in: an arc of pieces, or a straight hall.
function Greybox.hall(k: any, lot: any)
	local d = drawing(k)
	local tone = if lot.up then lot.up.tone else "slate"
	if lot.kind == "arc" then
		Curves.hall(d, lot, tone)
		return
	end
	d.group = `{lot.id}/1`
	d.frame = Frame.at(lot.c, lot.a) * CF.new(0, 0, lot.r0 + lot.l / 2)
	local rect = { -lot.w / 2, -lot.l / 2, lot.w / 2, lot.l / 2 }
	if lot.capture then
		d.hall({
			rect = rect,
			floors = { 28, 42 },
			top = 56,
			atrium = { -48, -36, 48, 36 },
			bridges = {},
			tone = tone,
			ramps = true,
		})
	else
		local ax, az = lot.w * 0.24, lot.l * 0.2
		d.hall({
			rect = rect,
			floors = { 28, 42, 56 },
			top = 70,
			atrium = { -ax, -az, ax, az },
			bridges = { 56 },
			tone = tone,
			lobby = true,
		})
	end
end

-- The closed mass of a lot: over its hall, or from the street up.
function Greybox.mass(k: any, lot: any, seed: number?)
	local d = drawing(k)
	local n = seed or 1
	if lot.kind == "round" then
		d.group = `{lot.id}/1`
		Curves.round(d, lot.c, lot.r, 28, lot.top, lot.tone)
		return
	end
	local up = lot.up
	if not up then
		return
	end
	local floors = lot.floors or lot.capture
	local roof = if lot.capture then 56 else lot.top or 70
	local foot = if floors then roof + 3 else 28
	if up.top <= foot + 8 then
		return
	end
	if lot.kind == "arc" then
		Curves.mass(d, lot, foot, up, n)
		return
	end
	d.group = `{lot.id}/1`
	d.frame = Frame.at(lot.c, lot.a) * CF.new(0, 0, lot.r0 + lot.l / 2)
	d.mass({
		rect = { -lot.w / 2, -lot.l / 2, lot.w / 2, lot.l / 2 },
		y0 = foot,
		y1 = up.top,
		style = up.style,
		tone = up.tone,
	}, n)
end

function Greybox.lots(k: any, lots: { any })
	for seed, lot in lots do
		if lot.floors or lot.capture then
			Greybox.hall(k, lot)
		end
		Greybox.mass(k, lot, seed)
	end
end

local function radius(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

local function strip(folder: any, keep: (part: any) -> boolean)
	for _, item in folder:GetChildren() do
		if item:IsA("BasePart") then
			if not keep(item) then
				item:Destroy()
			end
		else
			strip(item, keep)
			if #item:GetChildren() == 0 and item.Name ~= "Drones" then
				item:Destroy()
			end
		end
	end
end

-- Today's middle block, roof, inner ring, sunken floor and under layer, out of the baked City.
local function reuse(k: any)
	local city = r.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1] :: any
	-- The crossing shuttles and the drones fly on old paths; only the loop shuttle round the middle stays.
	local motion = city:FindFirstChild("Motion")
	if motion then
		for _, model in motion:GetChildren() do
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") then
					local at = item.CFrame.Position
					if radius(at.X, at.Z) > 108 then
						model:Destroy()
						break
					end
				end
			end
		end
	end
	for _, name in { "PortalGates", "WallRuns", "Labels", "Bases" } do
		local folder = city.Play:FindFirstChild(name)
		if folder then
			folder:Destroy()
		end
	end
	strip(city, function(part: any): boolean
		if part:IsA("SpawnLocation") or part:HasTag("PortalWall") or part:HasTag("WallRun") then
			return false
		end
		local at, size, cf = part.CFrame.Position, part.Size, part.CFrame
		local half = math.abs(cf.RightVector.Y) * size.X / 2
			+ math.abs(cf.UpVector.Y) * size.Y / 2
			+ math.abs(cf.LookVector.Y) * size.Z / 2
		local far = radius(at.X, at.Z)
		if far <= 86 then
			return true
		end
		if far <= 108 then
			-- Nothing that stands on the old rim path.
			return at.Y - half < 27.9
		end
		return far <= 300 and at.Y < 26 and at.Y + half <= 28.5
	end)
	for _, child in city:GetChildren() do
		child.Parent = k.unit
	end
end

-- Stairs down to the under streets, in the holes that the avenue's ground leaves open.
local function wells(k: any)
	for _, well in Layout.wells() do
		local foot, head = V.new(well.foot[1], 0, well.foot[2]), V.new(well.head[1], 0, well.head[2])
		local way = head - foot
		local frame = CF.lookAt(foot, foot - way)
		Frame.stair(k, frame, "wells", 28, way.Magnitude, 14, FLOOR)
		local put = Frame.put(k, frame, "wells")
		put("under floor", -9, -2, -14, 9, 0, 2, STREET)
		for _, side in { -1, 1 } do
			put("parapet", side * 7, 28, 0, side * 8.2, 31.4, way.Magnitude - 12, TRIM)
		end
	end
end

-- Is this spot inside a well? Those stay open in the ground.
local function inWell(list: { any }, x: number, z: number): boolean
	for _, w in list do
		local dx, dz = w.head[1] - w.foot[1], w.head[2] - w.foot[2]
		local long = math.sqrt(dx * dx + dz * dz)
		local u = ((x - w.foot[1]) * dx + (z - w.foot[2]) * dz) / long
		local v = ((z - w.foot[2]) * dx - (x - w.foot[1]) * dz) / long
		if u > 0 and u < long and math.abs(v) < 7 then
			return true
		end
	end
	return false
end

-- Paint and road colour of the streets whose middle lies between `from` and `to` from the middle of the map.
local function streets(k: any, only: { [string]: boolean }?, from: number, to: number)
	local holes = Layout.wells()
	for _, street in Layout.streets() do
		if only and not only[street.id] then
			continue
		end
		local n = math.ceil((street.a1 - street.a0) / 5)
		local step = (street.a1 - street.a0) / n
		local mid = (street.r0 + street.r1) / 2
		for i = 1, n do
			local a = street.a0 + (i - 0.5) * step
			local x = street.c[1] + mid * math.cos(math.rad(a))
			local z = street.c[2] + mid * math.sin(math.rad(a))
			local far = radius(x, z)
			if far < from or far >= to or inWell(holes, x, z) then
				continue
			end
			local put = Frame.put(k, Frame.at(street.c, a), "street")
			local w = Frame.chord(street.r1, step) / 2
			put("street", -w, 27.8, street.r0, w, 28.03, street.r1, STREET)
			put("paint", -w, 28.03, street.r0 + 3, w, 28.05, street.r0 + 3.8, PAINT)
			put("paint", -w, 28.03, street.r1 - 3.8, w, 28.05, street.r1 - 3, PAINT)
		end
	end
end

-- Team a's ground: the plaza's rings out to 264, the wells, the crescents and the closing wall under it.
function Greybox.plaza(k: any)
	reuse(k)
	Frame.deck(k, nil, 107, 264, 0, 5, 72, 28, 28, "ground", PAVE)
	for i = 0, 71 do
		local frame = Frame.at(nil, (i + 0.5) * 5)
		local wide = Frame.chord(314, 5) / 2
		Frame.put(k, frame, "closing wall")("closing wall", -wide, -30, 310, wide, 25, 314, WALL)
	end
	-- The four bridges of the ring walkway.
	for _, a in { 45, 135, 225, 315 } do
		Frame.put(k, Frame.at(nil, a), "walkway")("deck", -5, 34, 61, 5, 36, 89, FLOOR)
	end
	for _, q in Layout.crescents() do
		for i = 1, q.n do
			local frame = Frame.at(nil, q.a0 + (i - 0.5) * q.step)
			local wide = Frame.chord(q.r1, q.step) / 2
			local put = Frame.put(k, frame, "walkway")
			put("crescent", -wide, 28, q.r0, wide, q.y, q.r1, FLOOR)
			if q.wall then
				put("parapet", -wide, q.y, q.r1 - 1.2, wide, q.y + 3.4, q.r1, TRIM)
				RunWall.mark(k, frame * CF.new(0, 28, q.r1) * CF.Angles(0, math.pi, 0), wide * 2 - 0.4, -0)
			end
		end
		local mid = (q.r0 + q.r1) / 2
		for _, ramp in q.ramps do
			-- A ramp 24 long that ends on the crescent's end, coming along the ring.
			local edge = q.a0 + ramp * q.n * q.step
			local way = if ramp == 0 then 1 else -1
			local a = math.rad(edge)
			local top = V.new(mid * math.cos(a), 28, mid * math.sin(a))
			local climb = V.new(-math.sin(a), 0, math.cos(a)) * way
			local frame = CF.lookAt(top - climb * 24, top - climb * 25)
			Frame.wedge(k, frame, "walkway", "ramp", V.new(14, 8, 24), CF.new(0, 4, 12), FLOOR)
		end
	end
	wells(k)
	streets(k, { avenue = true, ["ring street"] = true }, 111, 264)
end

-- Team b's ground from 264 to the edge, its streets, high roads and foot bridges.
function Greybox.avenue(k: any)
	local holes = Layout.wells()
	local edge = Layout.edge + 4
	k.cells(4, -656, -656, 328, 328, function(x, z)
		local far = radius(x, z)
		return far > 262 and far < edge and not inWell(holes, x, z) and "ground"
	end, function(_, x0, z0, x1, z1)
		k.box("ground", "ground", x0, 25, z0, x1, 28, z1, PAVE)
	end)
	streets(k, nil, 264, Layout.edge - 8)
	for _, deck in Layout.decks() do
		local parts = Frame.deck(
			k,
			deck.c,
			deck.r0,
			deck.r1,
			deck.a0,
			deck.step,
			deck.n,
			deck.y0,
			deck.y1,
			"high road_greybox",
			{ 92, 96, 104 }
		)
		for _, part in parts do
			for _, side in { -1, 1 } do
				k.part(
					"high road_greybox",
					"parapet",
					{ part.Size.X, 3.4, 1.2 },
					part.CFrame * CF.new(0, 3.2, side * (part.Size.Z / 2 - 0.6)),
					TRIM
				)
			end
		end
	end
	for _, bridge in Layout.bridges() do
		local frame, from, to
		if bridge.from then
			local a, b = V.new(bridge.from[1], 0, bridge.from[2]), V.new(bridge.to[1], 0, bridge.to[2])
			frame, from, to = CF.lookAt(a, a - (b - a)), 0, (b - a).Magnitude
		else
			frame, from, to = Frame.at(bridge.c, bridge.a), bridge.r0, bridge.r1
		end
		local put = Frame.put(k, frame, "bridges_greybox")
		put("deck", -5, bridge.y - 2, from, 5, bridge.y, to, FLOOR)
		put("parapet", -5, bridge.y, from, -3.8, bridge.y + 3.4, to, TRIM)
		put("parapet", 3.8, bridge.y, from, 5, bridge.y + 3.4, to, TRIM)
	end
end

-- One solid front, 14 high from the lowest floor, a hair behind the facade's own plane.
function Greybox.solid(k: any, frame: any, wide: number)
	Frame.put(k, frame, "walls_greybox")("run wall", -wide / 2, 28, 0.05, wide / 2, 42, 3, WALL)
end

-- The painted rings of the points outside the middle; B's comes with the reused plaza.
function Greybox.rings(k: any)
	for _, mark in Layout.marks do
		if mark.name == "B" then
			continue
		end
		local at = V.new(mark.at[1], mark.at[2], mark.at[3])
		for i = 0, 23 do
			local turn = CF.new(at) * CF.Angles(0, -i * math.pi / 12, 0)
			k.part(
				"Objectives",
				mark.name,
				{ mark.radius * 0.27, 0.05, 1.6 },
				turn * CF.new(0, 0.025, mark.radius),
				{ 240, 236, 220 },
				{ material = "SmoothPlastic", solid = false }
			)
		end
	end
end

-- Both bases: two storeys, three exits behind a solid lobby wall, and the 15 spawn pads of each team.
function Greybox.bases(k: any)
	for half = 1, 2 do
		-- Given for the north base, whose middle is (0, -590); the plaza is towards +z.
		local frame = Layout.half(half)
		local group = `base_greybox{half}`
		local put = Frame.put(k, frame, group)
		local team = TEAM[half]
		put("floor", -72, 27.9, -630, 72, 28.03, -550, FLOOR)
		put("wall", -72, 28, -630, 72, 56, -627, WALL)
		for _, x in { -72, 69 } do
			-- A way out at each side, 10 wide, in front of the lobby wall.
			put("wall", x, 28, -627, x + 3, 56, -570, WALL)
			put("wall", x, 38, -570, x + 3, 56, -560, WALL)
			put("wall", x, 28, -560, x + 3, 56, -550, WALL)
		end
		-- The front, with the way out to the forecourt.
		put("wall", -69, 28, -553, -8, 56, -550, WALL)
		put("wall", -8, 40, -553, 8, 56, -550, WALL)
		put("wall", 8, 28, -553, 69, 56, -550, WALL)
		-- The lobby wall in front of the pads, and a second one behind each way through it.
		put("lobby wall", -56, 28, -581, 56, 56, -579, WALL)
		for _, side in { -1, 1 } do
			put("lobby wall", side * 44, 28, -588.5, side * 69, 56, -586.5, WALL)
		end
		put("roof", -72, 56, -630, 72, 59, -550, WALL)
		-- Lamps under the roof: without them the two storeys are black.
		for _, x in { -40, 0, 40 } do
			for _, z in { -610, -566 } do
				local lamp = put("lamp", x - 3, 55.5, z - 1, x + 3, 56, z + 1, { 255, 226, 180 }, {
					material = "Neon",
					solid = false,
					shadow = false,
				})
				k.light(lamp, { 255, 226, 180 }, 44, 1.4)
			end
		end
		put("team band", -60, 50, -550, 60, 54, -549.6, team, { material = "SmoothPlastic", solid = false })
		for _, x in { -40, -20, 0, 20, 40 } do
			for _, z in { -618, -606, -594 } do
				local at = frame * V.new(x, 28.5, z)
				local towards = frame * V.new(x, 28.5, z + 1)
				local pad = k.part(
					group,
					"spawn",
					{ 6, 1, 6 },
					CF.lookAt(at, towards),
					team,
					{ class = "SpawnLocation", material = "SmoothPlastic", solid = false }
				)
				pad.Neutral, pad.Duration = true, 0
			end
		end
	end
end

-- Three round rows of plain blocks behind the edge, low in the west for the sun.
function Greybox.skyline(k: any)
	local d = drawing(k)
	d.group = "skyline_greybox"
	for row, rr in { 715, 880, 1080 } do
		local n = 40 + row * 4
		for i = 0, n - 1 do
			local a = (i + (row % 2) * 0.5) * 360 / n
			local top = (190 + (i * 97 + row * 31) % 230) * (0.8 + row * 0.25)
			if math.abs(a - 180) < 14 then
				top = math.min(top, 120 + row * 40)
			end
			local w = 40 + (i * 17 + row * 5) % 22
			d.frame = Frame.at(nil, a)
			d.mass({
				rect = { -w, rr - 45, w, rr + 45 },
				y0 = -60,
				y1 = top,
				style = "far",
				tone = if row == 1 then "slate" else "teal",
			}, i + row)
		end
	end
end

return Greybox
