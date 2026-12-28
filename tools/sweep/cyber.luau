--!strict
-- Puts the two cyberpunk front kits onto the baked map, from outside the teams' own builders: their plain upper
-- masses are taken off and parts/towers stands in their place, and the ring buildings' street walls are replaced by
-- the street kit. The trial scene reads the faces and openings of the ring buildings from here too.
-- Left as the teams build them: the point halls with floors above y 70 (C, D and twins), the round tower, and the
-- street fronts of the avenue and points lots.
local r = require("@lune/roblox")

local Frame = require("./frame")
local Look = require("./look")
local Picture = require("./street/Picture")
local Street = require("./street")
local Towers = require("./parts/towers")
local Wall = require("./street/Wall")

local V, CF = r.Vector3, r.CFrame

local LOW, MID, HIGH, ROOF = 28, 42, 56, 70
local ROAD = { 92, 108, 124 }

local Cyber = {}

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
			})
		end
	end
	for which = 0, 1 do
		Street.head(k, lot, which)
	end
end

-- Closed bridges between the towers: { own team, circle, radius, from angle, to angle, y0, y1, company }.
local BRIDGES = {
	{ "a", nil, 204, 16.2, 31.6, 92, 106, "ORVANE" },
	{ "a", nil, 204, 72.5, 87.8, 140, 154, "TESSUM" },
	{ "a", nil, 204, 309, 335, 104, 124, "VESKAR" },
}

-- A lot whose plain upper mass the tower kit can stand in for.
local function takes(layout: any, lot: any): boolean
	if not lot.up or lot.kind == "round" or lot.capture or (lot.floors and lot.own == "c") then
		return false
	end
	for _, pad in layout.pads(lot.own) do
		if pad.on == lot.id and pad.y + pad.high > ROOF then
			return false
		end
	end
	return (Look.lots[lot.id] or Look.lots[(lot.id:gsub("t$", ""))]) ~= nil
end

-- `k` is a kit on the team's own model, which `team.build` has filled.
function Cyber.join(k: any, model: any, layout: any, own: string)
	local lots = layout.lots(own)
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
		end
		Towers.build(k, lot, seed)
		if ring and lot.lobby == "in" then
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
	Cyber.road(model)
end

return Cyber
