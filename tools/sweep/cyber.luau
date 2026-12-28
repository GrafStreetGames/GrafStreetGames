--!strict
-- Puts the two cyberpunk front kits onto the baked map, from outside the teams' own builders: their plain upper
-- masses are taken off and parts/towers stands in their place, and the ring buildings' street walls are replaced by
-- the street kit. The trial scene reads the faces and openings of the ring buildings from here too.
-- Left as the teams build them: the point halls with floors above y 70 (C, D and twins), the round tower, and the
-- street fronts of the avenue and points lots.
local r = require("@lune/roblox")

local Check = require("./check")
local Frame = require("./frame")
local Look = require("./look")
local Picture = require("./street/Picture")
local Plan = require("./breakable/plan")
local Shape = require("./avenue/shape")
local Street = require("./street")
local Towers = require("./parts/towers")
local Wall = require("./street/Wall")

local V, CF = r.Vector3, r.CFrame

local LOW, MID, HIGH, ROOF = 28, 42, 56, 70
local ROAD = { 92, 108, 124 }

local Cyber = {}

-- Walls of the avenue's lots kept plain for running, as tools/sweep/avenue/lots.luau has them: side, first and last
-- piece.
local RUN: { [string]: { any } } =
	{ N4 = { "out", 1, 3 }, V1 = { "out", 1, 4 }, V2 = { "out", 1, 3 }, S3 = { "in", 1, 4 } }
-- Real lights the kit may add to one closed lot.
local LOT_LIGHTS = 7

local function half(lot: any, side: string): number
	return Frame.chord(if side == "in" then lot.r0 else lot.r1, lot.step) / 2
end

-- The front of piece i: the middle of its face and the face's width. End pieces reach to the end of the arc.
function Cyber.face(lot: any, i: number, side: string): (any, number)
	local w = half(lot, side)
	local w1 = Frame.chord(lot.r1, lot.step) / 2
	local x0, x1 = -w, w
	local e = (if i == 1 then 1 elseif i == lot.n then -1 else 0) * (if side == "in" then 1 else -1)
	if e == 1 then
		x1 = math.max(w, w1)
	elseif e == -1 then
		x0 = -math.max(w, w1)
	end
	return Frame.piece(lot, i, side, 0) * CF.new((x0 + x1) / 2, 0, 0), x1 - x0
end

-- The pad of a lot's side on this piece, in the face's frame.
local function padKeep(layout: any, lot: any, i: number, side: string, frame: any): any
	for _, pad in layout.pads("a") do
		if pad.on ~= lot.id then
			continue
		end
		local a, b = pad.points[1], pad.points[#pad.points]
		local outer = math.sqrt(a[1] * a[1] + a[2] * a[2]) > 200
		if outer ~= (side == "out") or (#pad.points == 2 and i ~= 3) or i == 1 or i == lot.n then
			continue
		end
		local p = frame:PointToObjectSpace(V.new(a[1], pad.y, a[2]))
		local q = frame:PointToObjectSpace(V.new(b[1], pad.y, b[2]))
		return {
			x0 = math.min(p.X, q.X),
			x1 = math.max(p.X, q.X),
			y0 = pad.y,
			y1 = pad.y + pad.high,
			kind = "pad",
		}
	end
	return nil
end

-- The openings of the plan on one face, as tools/sweep/plaza/Ring.luau has them. `panes`: where Ring puts breakable
-- glass, say so, so that the street kit adds no second sheet there.
function Cyber.keeps(
	layout: any,
	lot: any,
	i: number,
	side: string,
	frame: any,
	width: number,
	panes: boolean?
): { any }
	local list: { any } = {}
	local function keep(kind: string, x: number, wide: number, y0: number, y1: number)
		table.insert(list, { kind = kind, x0 = x - wide / 2, x1 = x + wide / 2, y0 = y0, y1 = y1 })
	end
	local ending = i == 1 or i == lot.n
	local pad = padKeep(layout, lot, i, side, frame)
	local function window(y: number, pane: boolean?)
		keep(if pane and panes then "pane" else "window", 0, math.min(14, width - 8), y, y + 8)
	end
	if ending then
		local s = if i == 1 then 1 else -1
		-- Positions are from the piece's middle; the face's middle is off it by the slant of the end.
		local middle = Frame.piece(lot, i, side, 0)
		local at = if side == "in" then -3 * s else s
		keep("door", frame:PointToObjectSpace(middle * V.new(at, 0, 0)).X, 10, LOW, LOW + 10)
		window(MID + 3, side == "in")
		window(HIGH + 3)
	elseif side == lot.lobby then
		keep("lobby", 0, width, LOW, HIGH)
	else
		if pad then
			table.insert(list, pad)
		elseif i == 4 then
			keep("door", 0, 10, LOW, LOW + 10)
		end
		if not pad then
			if lot.id:sub(1, 2) == "R2" and i == 2 then
				keep("bridge", 0, 10, MID, MID + 10)
			else
				window(MID + 3, side == "out")
			end
		end
		if not pad or pad.y1 <= HIGH then
			window(HIGH + 3)
		end
	end
	return list
end

-- The road in a mid grey-blue: a figure in dark clothes is lost against black.
function Cyber.road(model: any)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Material == r.Enum.Material.Asphalt then
			part.Color = r.Color3.fromRGB(ROAD[1], ROAD[2], ROAD[3])
		end
	end
end

-- Signs on long arms out over the ring street, well above run height.
function Cyber.hung(k: any, layout: any, lot: any, company: string)
	-- None over a portal pad on that side.
	for _, pad in layout.pads("a") do
		local p = pad.points[1]
		if pad.on == lot.id and math.sqrt(p[1] * p[1] + p[2] * p[2]) > 200 then
			return
		end
	end
	local frame, width = Cyber.face(lot, 3, "out")
	local c = Wall.context(k, frame, `{lot.id}/signs`, width, 3)
	Picture.blade(c, 0, 57, 11, 12, Look.companies[company].tube)
end

local function lowest(part: any): (number, number)
	local cf, size = part.CFrame, part.Size
	local h = math.abs(cf.RightVector.Y) * size.X / 2
		+ math.abs(cf.UpVector.Y) * size.Y / 2
		+ math.abs(cf.LookVector.Y) * size.Z / 2
	return cf.Position.Y - h, cf.Position.Y + h
end

-- Takes off what stands above `from`; a box that crosses it is cut there.
local function clip(model: any, from: number)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part:HasTag("PortalSurface") or part:HasTag("WallRun") then
			continue
		end
		local y0, y1 = lowest(part)
		if y0 >= from - 0.2 then
			part:Destroy()
		elseif y1 > from + 2 and part.ClassName == "Part" and math.abs(part.CFrame.UpVector.Y) > 0.999 then
			local size = part.Size
			part.Size = V.new(size.X, from - y0, size.Z)
			part.CFrame = part.CFrame + V.new(0, (from + y0) / 2 - part.CFrame.Position.Y, 0)
		end
	end
end

local FRONT =
	{ wall = true, window = true, ["room back"] = true, ["room lamp"] = true, ["room thing"] = true }

-- The team's lot groups (`<lot>/<i>` models), listed before anything is destroyed.
local function groups(model: any): { any }
	local list = {}
	for _, item in model:GetDescendants() do
		if item.ClassName == "Model" and item.Name:find("/") then
			table.insert(list, item)
		end
	end
	return list
end

-- The ring building's own flat fronts give way to the street kit; its rooms, floors, stairs and glass panes stay.
local function street(k: any, model: any, layout: any, lot: any, seed: number)
	local low = not lot.up
	local company = Look.lots[lot.id].company :: string
	local all = groups(model)
	for i = 1, lot.n do
		local faces = {}
		for _, side in { "in", "out" } do
			local frame, width = Cyber.face(lot, i, side)
			table.insert(faces, { side = side, frame = frame, width = width })
		end
		for _, group in all do
			if group.Name ~= `{lot.id}/{i}` then
				continue
			end
			for _, part in group:GetChildren() do
				if part.Name == "end wall" or part.Name == "groove" then
					part:Destroy()
				elseif FRONT[part.Name] then
					for _, f in faces do
						local at = f.frame:PointToObjectSpace(part.CFrame.Position)
						if at.Z > -0.5 and at.Z < 4.2 and math.abs(at.X) <= f.width / 2 + 0.5 then
							part:Destroy()
							break
						end
					end
				end
			end
		end
		for _, f in faces do
			if Plan.open(lot.id, i, f.side) then
				continue
			end
			local lobbySide = f.side == lot.lobby
			local keeps = Cyber.keeps(layout, lot, i, f.side, f.frame, f.width, true)
			Street.front(k, f.frame, {
				group = `{lot.id}/{i}`,
				width = f.width,
				seed = seed * 10 + i,
				use = if f.side == "in" then "plaza" else "street",
				company = company,
				floors = true,
				shell = not (lobbySide and i > 1 and i < lot.n),
				keep = keeps,
				canopy = if lobbySide then false else nil,
				mark = lobbySide and i == 3,
				low = low,
				-- One warm block on each street: an end piece on the hall's side, the second piece on the other.
				block = low and i == (if lobbySide then lot.n else 2),
				niche = low and lobbySide and i == 1,
			})
		end
	end
	for which = 0, 1 do
		Street.head(k, lot, which)
	end
end

-- Every face of a lot of the avenue or the points, long ones cut into parts of at most 34.
local function faces(lot: any): { any }
	local list = {}
	for _, face in Shape.faces(lot) do
		local n = math.ceil(face.w / 34)
		local each = face.w / n
		for j = 1, n do
			table.insert(list, {
				f = face.f * CF.new(-face.w / 2 + (j - 0.5) * each, 0, 0),
				w = each,
				side = face.side,
				i = face.i,
			})
		end
	end
	return list
end

-- The pads of a lot on one flat face, as openings in the face's frame.
local function pads(layout: any, lot: any, face: any): { any }
	local list = {}
	for _, pad in layout.pads(lot.own) do
		if pad.on ~= lot.id then
			continue
		end
		local low, high = math.huge, -math.huge
		local near = false
		for _, point in pad.points do
			local at = face.f:PointToObjectSpace(V.new(point[1], pad.y, point[2]))
			low, high = math.min(low, at.X), math.max(high, at.X)
			near = near or math.abs(at.Z) < 3 and math.abs(at.X) < face.w / 2
		end
		if near then
			table.insert(list, { kind = "pad", x0 = low, x1 = high, y0 = pad.y, y1 = pad.y + pad.high })
		end
	end
	return list
end

-- How much a face gets, by what lies before it: the avenue and point C's street are the ones walked and judged.
local function weight(layout: any, face: any): string
	local p = face.f:PointToWorldSpace(V.new(0, 0, -7))
	for _, street in layout.streetData do
		if street.own == "b" then
			local dx, dz = p.X - street.c[1], p.Z - street.c[2]
			-- The south half is the north turned by 180 degrees.
			local mx, mz = -p.X - street.c[1], -p.Z - street.c[2]
			for _, d in { math.sqrt(dx * dx + dz * dz), math.sqrt(mx * mx + mz * mz) } do
				if d > street.r0 - 3 and d < street.r1 + 3 then
					return if street.id == "avenue" or street.id == "C street" then "shops" else "quiet"
				end
			end
		end
	end
	return "plain"
end

-- The fronts of an avenue or points lot. A closed lot's own street front gives way to the street kit: flush dark wall,
-- shops, canopies, blades, tube pictures. A lot with floors keeps its walls and openings and is only dressed above run
-- height.
local function dress(k: any, model: any, layout: any, lot: any, seed: number)
	local company = Look.lots[lot.id] or Look.lots[(lot.id:gsub("t$", ""))]
	local name = company.company or "PALUDE"
	local closed = not lot.floors and not lot.capture
	if closed then
		for _, group in groups(model) do
			if group.Name:match("^(.-)/") ~= lot.id and group.Name:match("^(.-)_greybox/") ~= lot.id then
				continue
			end
			for _, part in group:GetChildren() do
				if
					part:IsA("BasePart")
					and part.Name ~= "roof"
					and not part.Name:find("pad")
					and not part:HasTag("PortalSurface")
					and not part:HasTag("WallRun")
					and lowest(part) < ROOF - 0.2
				then
					part:Destroy()
				end
			end
		end
	end
	local add, lights = k.light, 0
	k.light = function(...)
		lights += 1
		if lights <= LOT_LIGHTS then
			add(...)
		end
	end
	local run = RUN[(lot.id:gsub("t$", ""))]
	for n, face in faces(lot) do
		local keeps = pads(layout, lot, face)
		if not closed then
			-- Its windows: nothing of the kit's may stand before them.
			for _, y in { MID, HIGH } do
				table.insert(
					keeps,
					{ kind = "window", x0 = -face.w / 2, x1 = face.w / 2, y0 = y, y1 = y + 12 }
				)
			end
		end
		Street.front(k, face.f, {
			group = `{lot.id}_street/{face.i}`,
			width = face.w,
			seed = seed * 10 + n,
			use = "avenue",
			company = name,
			floors = if closed then nil else true,
			run = run ~= nil and face.side == run[1] and face.i >= run[2] and face.i <= run[3],
			shell = closed,
			keep = keeps,
			-- Shops on every other face of the two main streets.
			lean = if not closed
				then "quiet"
				else (function()
					local w = weight(layout, face)
					return if w == "shops" and (seed + n) % 2 == 0 then "quiet" else w
				end)(),
		})
	end
	k.light = add
end

-- The teams' greybox is pale concrete: matte dark teal-grey instead, lighter where it was lighter. Their glass is
-- darkened so that it does not burn out in the sun.
function Cyber.retone(model: any)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part:HasTag("PortalSurface") or part:HasTag("WallRun") then
			continue
		end
		local c = part.Color
		local light = (c.R + c.G + c.B) / 3 * 255
		if part.Material == r.Enum.Material.Concrete and light > 80 then
			-- Yellow road paint stays.
			if c.R - c.B > 0.3 and part.Size.Y < 0.4 then
				continue
			end
			local f = math.clamp(light / 190, 0, 1)
			part.Color = r.Color3.fromRGB(30 + f * 52, 48 + f * 70, 62 + f * 84)
			part.Material = r.Enum.Material.Plaster
		elseif part.Material == r.Enum.Material.Glass and part.Transparency > 0.6 then
			part.Color = r.Color3.fromRGB(96, 124, 144)
			part.Reflectance = 0
		end
	end
end

-- Closed bridges between the towers: { own team, circle, radius, from angle, to angle, y0, y1, company }.
local BRIDGES = {
	{ "a", nil, 178, 16.2, 31.6, 80, 94, "ORVANE" },
	{ "a", nil, 204, 72.5, 87.8, 140, 154, "TESSUM" },
	{ "a", nil, 204, 309, 335, 104, 124, "VESKAR" },
}

-- Closed bridges over the ring street, at odd heights above run height, so that the sky over it is a slot:
-- { angle, from radius, to radius, y0, y1, company }. Each has its twin half a turn round.
local ACROSS = {
	{ 43, 237, 288, 62, 70, "TESSUM" },
	{ 53, 237, 288, 84, 94, "PALUDE" },
}

-- A lot whose plain upper mass the tower kit can stand in for.
local function takes(layout: any, lot: any): boolean
	-- The low ring buildings get the street kit and the DECK roof, and stay low: the sun comes in over them.
	local entry = Look.lots[lot.id]
	if lot.own == "a" and not lot.up and entry and entry.type == "DECK" then
		return true
	end
	if not lot.up or lot.kind == "round" or lot.capture or (lot.floors and lot.own == "c") then
		return false
	end
	return (Look.lots[lot.id] or Look.lots[(lot.id:gsub("t$", ""))]) ~= nil
end

local CLEAR = 12

-- Portal pads and the air in front of them stay free: what the kits put there is cut back to the pad's back face (a
-- whole mass of a tower) or taken off (a tube, a sign, a canopy). A dark slab stands behind each pad. Run once all
-- teams are joined, since a pad and the building it is on may belong to different teams. `teams`: the finished models,
-- with a kit for each one that was built now.
local added: { any } = {}

function Cyber.clearPads(teams: { { model: any, k: any? } })
	local pads = {}
	for _, team in teams do
		for _, part in team.model:GetDescendants() do
			if part:IsA("BasePart") and part:HasTag("PortalSurface") then
				table.insert(pads, { part = part, k = team.k })
			end
		end
	end
	for i = #added, 1, -1 do
		if not added[i].Parent then
			table.remove(added, i)
		end
	end
	for _, pad in pads do
		local face, wide, high, thick = Check.face(pad.part)
		for i = #added, 1, -1 do
			local part = added[i]
			local cf, size = face:ToObjectSpace(part.CFrame), part.Size
			local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
			local half = { size.X / 2, size.Y / 2, size.Z / 2 }
			local function reach(n: string): number
				return math.abs(axes[1][n]) * half[1]
					+ math.abs(axes[2][n]) * half[2]
					+ math.abs(axes[3][n]) * half[3]
			end
			local at = cf.Position
			-- `out` grows towards the air in front of the pad.
			local out, deep = -at.Z, reach("Z")
			if
				math.abs(at.X) - reach("X") > wide / 2 + 0.3
				or math.abs(at.Y) - reach("Y") > high / 2 + 0.3
				or out + deep <= -thick + 0.02
				or out - deep >= CLEAR
			then
				continue
			end
			local axis = nil
			for n, v in axes do
				if math.abs(v.Z) > 0.96 then
					axis = n
				end
			end
			local cut = out + deep + thick + 0.05
			if part.ClassName == "Part" and axis and out - deep < -thick - 1 then
				local sizes = { size.X, size.Y, size.Z }
				sizes[axis] -= cut
				if sizes[axis] > 0.1 then
					local towards = face:VectorToWorldSpace(V.new(0, 0, 1))
					part.Size = V.new(sizes[1], sizes[2], sizes[3])
					part.CFrame = part.CFrame + towards * (cut / 2)
					continue
				end
			end
			part:Destroy()
			table.remove(added, i)
		end
		local slab = face * CF.new(0, 0, thick + 0.55)
		local deepTone = Look.colours.deep
		local kit: any = pad.k
		if kit then
			local tone = { material = deepTone.material }
			kit.part("pad backing", "pad backing", { wide, high, 1 }, slab, deepTone.rgb, tone)
		end
	end
end

-- `k` is a kit on the team's own model, which `team.build` has filled.
function Cyber.join(k: any, model: any, layout: any, own: string)
	local lots = layout.lots(own)
	local old: { [any]: boolean } = {}
	for _, part in model:GetDescendants() do
		old[part] = true
	end
	-- The plaza's own two names hang where the tower kit puts its names: they give way.
	local boards = {}
	for _, item in model:GetDescendants() do
		if own == "a" and item.Name == "signs" then
			table.insert(boards, item)
		end
	end
	for _, item in boards do
		item:Destroy()
	end
	for seed, lot in lots do
		if not takes(layout, lot) then
			if own == "c" and (lot.floors or lot.capture) then
				dress(k, model, layout, lot, seed)
			end
			continue
		end
		local ring = own == "a"
		-- Only this lot's own groups.
		for _, group in groups(model) do
			local id = group.Name:match("^(.-)/")
			if id == lot.id or id == `{lot.id}_greybox` then
				clip(group, ROOF)
			end
		end
		if ring then
			street(k, model, layout, lot, seed)
		else
			dress(k, model, layout, lot, seed)
		end
		Towers.build(k, lot, seed)
		if ring and lot.up and lot.lobby == "in" then
			Cyber.hung(k, layout, lot, Look.lots[lot.id].company :: string)
		end
	end
	for _, b in BRIDGES do
		if b[1] ~= own then
			continue
		end
		local function polar(degrees: number): any
			return CF.new(b[3] * math.cos(math.rad(degrees)), 0, b[3] * math.sin(math.rad(degrees)))
		end
		Towers.bridge(k, {
			from = polar(b[4] :: number),
			to = polar(b[5] :: number),
			y0 = b[6] :: number,
			y1 = b[7] :: number,
			wide = 16,
			kind = "closed",
			tint = Look.companies[b[8] :: string].tube,
		})
	end
	for _, b in if own == "a" then ACROSS else {} do
		for _, turn in { 0, 180 } do
			local a = math.rad((b[1] :: number) + turn)
			local out = V.new(math.cos(a), 0, math.sin(a))
			Towers.bridge(k, {
				from = CF.new(out * b[2] :: number),
				to = CF.new(out * b[3] :: number),
				y0 = b[4] :: number,
				y1 = b[5] :: number,
				wide = 10,
				kind = "closed",
				tint = Look.companies[b[6] :: string].tube,
			})
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not old[part] then
			table.insert(added, part)
		end
	end
	Cyber.retone(model)
	Cyber.road(model)
end

return Cyber
