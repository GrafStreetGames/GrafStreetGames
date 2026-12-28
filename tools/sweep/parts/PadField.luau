--!strict
-- A calm, plain field of wall round a portal pad, with a thin frame: whatever a front put there (windows, piers, bands,
-- signs) is cut away, and a flat plate takes its place, flush with the pad. Runs over a whole team's finished parts, so
-- it works on any front without the front knowing about the pad. For pads marked `field` in Layout.
local r = require("@lune/roblox")

local V, CF = r.Vector3, r.CFrame

local MARGIN = 3 -- plain wall round the pad
local TRIM = 0.7 -- the frame's width, at the field's outer edge
local DEEP, PROUD = 3, 9 -- the cut reaches this far behind and before the wall's front plane
local SLIVER = 0.06
local KERB = 0.45 -- a pad at street level keeps the ground: the cut starts over the paving

local PadField = {}

-- The field of each flat piece of a pad: its frame on the wall (+z towards the viewer) and its extent.
local function fields(pad: any): { any }
	local up = V.new(0, 1, 0)
	local out = {}
	local n = #pad.points - 1
	for i = 1, n do
		local a, b = pad.points[i], pad.points[i + 1]
		local from, to = V.new(a[1], pad.y, a[2]), V.new(b[1], pad.y, b[2])
		local right = (to - from).Unit
		local front = right:Cross(up).Unit
		local width = (to - from).Magnitude
		-- Outer ends get the margin; joints overlap a little, so that no wedge of the old front shows between.
		local left = width / 2 + if i == 1 then MARGIN else 0.3
		local rightEnd = width / 2 + if i == n then MARGIN else 0.3
		table.insert(out, {
			frame = CF.fromMatrix((from + to) / 2 + up * pad.high / 2, right, up, front),
			x0 = -left,
			x1 = rightEnd,
			y0 = -pad.high / 2 + if pad.on == "under" then KERB else -MARGIN,
			y1 = pad.high / 2 + MARGIN,
			first = i == 1,
			last = i == n,
		})
	end
	return out
end

local function kept(part: any): boolean
	-- Pads and their backing, and run walls, are never cut.
	return part.Parent.Name:match("^P%d+t?$") ~= nil or part:HasTag("WallRun") or part.Name == "Run"
end

-- Cuts the field's box out of one part. Returns the front area removed.
local function cut(part: any, f: any): number
	local cf, size = part.CFrame, part.Size
	local rel = cf:Inverse() * f.frame
	-- The field's box, in the part's own frame.
	local lo, hi = V.new(math.huge, math.huge, math.huge), V.new(-math.huge, -math.huge, -math.huge)
	for _, x in { f.x0, f.x1 } do
		for _, y in { f.y0, f.y1 } do
			for _, z in { -DEEP, PROUD } do
				local p = rel * V.new(x, y, z)
				lo, hi = lo:Min(p), hi:Max(p)
			end
		end
	end
	local half = size / 2
	local a, b = (-half):Max(lo), half:Min(hi)
	if b.X - a.X <= SLIVER or b.Y - a.Y <= SLIVER or b.Z - a.Z <= SLIVER then
		return 0
	end
	local area = (b.X - a.X) * (b.Y - a.Y)
	local plain = part.ClassName == "Part"
		and tostring(part.Shape) == "Enum.PartType.Block"
		and cf.UpVector.Y > 0.999
	if not plain then
		-- A slope, a round or a tilted part cannot be cut: it goes if its middle is inside, else it stays.
		local m = f.frame:PointToObjectSpace(cf.Position)
		if m.X > f.x0 and m.X < f.x1 and m.Y > f.y0 and m.Y < f.y1 and m.Z > -DEEP and m.Z < PROUD then
			part:Destroy()
			return area
		end
		return 0
	end
	local function piece(p0: any, p1: any)
		local s = p1 - p0
		if s.X <= SLIVER or s.Y <= SLIVER or s.Z <= SLIVER then
			return
		end
		local copy = part:Clone()
		copy.Size = s
		copy.CFrame = cf * CF.new((p0 + p1) / 2)
		copy.Parent = part.Parent
	end
	local h0, h1 = -half, half
	piece(h0, V.new(a.X, h1.Y, h1.Z))
	piece(V.new(b.X, h0.Y, h0.Z), h1)
	piece(V.new(a.X, h0.Y, h0.Z), V.new(b.X, a.Y, h1.Z))
	piece(V.new(a.X, b.Y, h0.Z), V.new(b.X, h1.Y, h1.Z))
	piece(V.new(a.X, a.Y, h0.Z), V.new(b.X, b.Y, a.Z))
	piece(V.new(a.X, a.Y, b.Z), V.new(b.X, b.Y, h1.Z))
	part:Destroy()
	return area
end

-- A shop's sign hung just under a field goes whole, with its letters, and so does a canopy in front of or beside it.
-- A neon sign with any part in the field goes whole: one with parts missing would stay dark for good after a round.
local function unsign(model: any, f: any)
	local gone = {}
	for _, item in model:GetDescendants() do
		if not item:HasTag("SignCircuit") then
			continue
		end
		for _, part in item:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local m = f.frame:PointToObjectSpace(part.CFrame.Position)
			local half = part.Size.Magnitude / 2
			if m.X > f.x0 and m.X < f.x1 and m.Y > f.y0 and m.Y < f.y1 and m.Z + half > 0 and m.Z < PROUD then
				table.insert(gone, item)
				break
			end
		end
	end
	for _, item in gone do
		item:Destroy()
	end
end

local function unhang(model: any, f: any)
	local parts, signs = {}, {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		table.insert(parts, part)
		local m = f.frame:PointToObjectSpace(part.CFrame.Position)
		if part.Name == "sign box" and m.X > f.x0 and m.X < f.x1 and m.Y < f.y0 and m.Y > f.y0 - 12 then
			if m.Z > -DEEP and m.Z < PROUD then
				table.insert(signs, { box = part.CFrame, reach = part.Size / 2 + V.new(0.5, 0.5, 2) })
			end
		end
	end
	-- A canopy beside a pad still hangs in front of it from along the street, so it goes too.
	for i = #parts, 1, -1 do
		local part = parts[i]
		if part.Name:sub(1, 6) == "canopy" then
			local m, half = f.frame:PointToObjectSpace(part.CFrame.Position), part.Size.X / 2
			if
				m.X + half > f.x0 - 10
				and m.X - half < f.x1 + 10
				and m.Y > f.y0
				and m.Y < f.y1 + 8
				and m.Z > -DEEP
				and m.Z < 14
			then
				part:Destroy()
				table.remove(parts, i)
			end
		end
	end
	for _, part in parts do
		for _, sign in signs do
			local p = sign.box:PointToObjectSpace(part.CFrame.Position)
			if
				math.abs(p.X) < sign.reach.X
				and math.abs(p.Y) < sign.reach.Y
				and math.abs(p.Z) < sign.reach.Z
			then
				part:Destroy()
				break
			end
		end
	end
end

function PadField.clear(k: any, model: any, pads: { any })
	for _, pad in pads do
		if not pad.field then
			continue
		end
		for _, f in fields(pad) do
			unsign(model, f)
			unhang(model, f)
			local removed = 0
			local colours: { [string]: { any } } = {}
			for _, part in model:GetDescendants() do
				if not part:IsA("BasePart") or kept(part) then
					continue
				end
				local at = f.frame:PointToObjectSpace(part.CFrame.Position)
				local reach = part.Size.Magnitude / 2 + 60
				if at.Magnitude > reach then
					continue
				end
				local colour, material = part.Color, part.Material
				local area = cut(part, f)
				removed += area
				local name = tostring(material)
				if area > 0 and not name:find("Glass") and not name:find("Neon") then
					local key = `{math.round(colour.R * 255)},{math.round(colour.G * 255)},{math.round(
						colour.B * 255
					)}`
					colours[key] = colours[key] or { 0, colour, material }
					colours[key][1] += area
				end
			end
			-- Only the team whose front stood here builds the plate.
			if removed < (f.x1 - f.x0) * (f.y1 - f.y0) * 0.3 then
				continue
			end
			local best: any = nil
			local keys = {}
			for key in colours do
				table.insert(keys, key)
			end
			table.sort(keys)
			for _, key in keys do
				if not best or colours[key][1] > best[1] then
					best = colours[key]
				end
			end
			if not best then
				continue
			end
			local c = best[2]
			local rgb = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
			local trim = { math.round(rgb[1] * 0.55), math.round(rgb[2] * 0.55), math.round(rgb[3] * 0.55) }
			local material = tostring(best[3]):match("%w+$")
			local function slab(
				name: string,
				x0: number,
				x1: number,
				y0: number,
				y1: number,
				z0: number,
				z1: number,
				colour: any
			)
				local part = k.part(
					"pads",
					name,
					{ x1 - x0, y1 - y0, z1 - z0 },
					f.frame * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
					colour,
					{ material = material }
				)
				part:SetAttribute("Strength", "unbreakable")
			end
			slab("pad field", f.x0, f.x1, f.y0, f.y1, -DEEP, 0, rgb)
			slab("pad frame", f.x0, f.x1, f.y1 - TRIM, f.y1, 0, 0.25, trim)
			slab("pad frame", f.x0, f.x1, f.y0, f.y0 + TRIM, 0, 0.25, trim)
			if f.first then
				slab("pad frame", f.x0, f.x0 + TRIM, f.y0 + TRIM, f.y1 - TRIM, 0, 0.25, trim)
			end
			if f.last then
				slab("pad frame", f.x1 - TRIM, f.x1, f.y0 + TRIM, f.y1 - TRIM, 0, 0.25, trim)
			end
		end
	end
end

return PadField
