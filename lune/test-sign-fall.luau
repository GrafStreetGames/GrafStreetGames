-- Lays every sign on a breakable wall of the built map as the server does (Destruction/SignFall), against the
-- boxes of the map's solid parts, and checks that it ends flat on the ground, out of the wall and its openings.
-- Outside Roblox: boxes stand for the parts, and the ground under the map for the terrain. Usage: lune run test-sign-fall
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Config = require("../src/shared/Config/Destruction")
local Names = require("../src/shared/Signs/Names")
local Remnants = require("../src/shared/Destruction/Remnants")
local SignFall = require("../src/shared/Destruction/SignFall")

type Box = { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }

-- A part's box in the space of `origin`.
local function boxOf(origin: any, part: any): Box
	local rel = origin:ToObjectSpace(part.CFrame)
	local r, u, b, s = rel.XVector, rel.YVector, rel.ZVector, part.Size
	local sx = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(b.X) * s.Z
	local sy = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(b.Y) * s.Z
	local sz = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(b.Z) * s.Z
	return {
		x0 = rel.X - sx / 2,
		x1 = rel.X + sx / 2,
		y0 = rel.Y - sy / 2,
		y1 = rel.Y + sy / 2,
		z0 = rel.Z - sz / 2,
		z1 = rel.Z + sz / 2,
	}
end

local solid, structures = {}, {}
for _, name in fs.readDir("assets/maps/sweep") do
	if not name:match("%.rbxm$") then
		continue
	end
	for _, root in roblox.deserializeModel(fs.readFile(`assets/maps/sweep/{name}`)) do
		local all = (root :: any):GetDescendants()
		table.insert(all, root)
		for _, item in all do
			if item:IsA("BasePart") and item.CanCollide then
				table.insert(solid, item)
			elseif item.ClassName == "Model" and item:HasTag("MapStructure") then
				table.insert(structures, item)
			end
		end
	end
end

local failures, signs, inClutter, raised, shortOfWall = {}, 0, 0, 0, 0
for _, model in structures do
	local origin = model:GetAttribute("Origin")
	local walls = {}
	for _, piece in model:GetChildren() do
		if (piece:GetAttribute("Role") or "wall") == "wall" and piece:GetAttribute("Unbreakable") ~= true then
			table.insert(walls, piece)
		end
	end
	local wallBoxes, base = {}, math.huge
	for _, piece in walls do
		for _, part in piece:GetDescendants() do
			if part:IsA("Part") and part.CanCollide and part:GetAttribute("Detail") ~= true then
				local box = boxOf(origin, part)
				table.insert(wallBoxes, box)
				base = math.min(base, box.y0)
			end
		end
	end
	local near
	for _, piece in walls do
		local x = nil
		for _, circuit in piece:GetDescendants() do
			if not circuit:HasTag(Names.circuitTag) then
				continue
			end
			local whole: Box? = nil
			for _, part in circuit:GetDescendants() do
				if part:IsA("BasePart") then
					local b = boxOf(origin, part)
					local w = whole or table.clone(b)
					w.x0, w.y0, w.z0 = math.min(w.x0, b.x0), math.min(w.y0, b.y0), math.min(w.z0, b.z0)
					w.x1, w.y1, w.z1 = math.max(w.x1, b.x1), math.max(w.y1, b.y1), math.max(w.z1, b.z1)
					whole = w
				end
			end
			assert(whole, "a sign without parts")
			local w = whole :: Box
			x = (w.z1 - w.z0) <= (w.x1 - w.x0)
			local u0, u1 = if x then w.x0 else w.z0, if x then w.x1 else w.z1
			local d0, d1 = if x then w.z0 else w.x0, if x then w.z1 else w.x1

			local behind: { SignFall.Behind }, faces, fallback = {}, {}, nil
			for _, b in wallBoxes do
				local at = if x then (b.z0 + b.z1) / 2 else (b.x0 + b.x1) / 2
				if math.abs(at - (d0 + d1) / 2) < 3 then
					local face = {
						u0 = if x then b.x0 else b.z0,
						u1 = if x then b.x1 else b.z1,
						y0 = b.y0,
						y1 = b.y1,
						at = at,
					}
					table.insert(behind, face)
					table.insert(faces, face)
					if face.u0 < u1 and face.u1 > u0 and face.y0 < w.y1 and face.y1 > w.y0 then
						fallback = at
					end
				end
			end
			if not fallback then
				continue -- no breakable wall behind it: it never falls
			end
			signs += 1
			local out, plane = SignFall.back(d0, d1, u0, u1, behind, fallback)

			if not near then
				near = {}
				for _, part in solid do
					local b = boxOf(origin, part)
					table.insert(near, b)
				end
			end
			local function span(
				u0_: number,
				u1_: number,
				dNear: number,
				dFar: number
			): (number, number, number, number)
				local a, b = plane + out * dNear, plane + out * dFar
				local low, high = math.min(a, b), math.max(a, b)
				if x then
					return u0_, u1_, low, high
				end
				return low, high, u0_, u1_
			end
			local function hits(u0_, u1_, y0, y1, dNear, dFar): boolean
				local x0, x1, z0, z1 = span(u0_, u1_, dNear, dFar)
				for _, b in near :: { Box } do
					if b.x0 < x1 and b.x1 > x0 and b.y0 < y1 and b.y1 > y0 and b.z0 < z1 and b.z1 > z0 then
						return true
					end
				end
				return false
			end
			local shape = {
				u = (u0 + u1) / 2,
				y = (w.y0 + w.y1) / 2,
				wide = u1 - u0,
				high = w.y1 - w.y0,
				thick = d1 - d0,
			}
			local spot = SignFall.spot(shape, base, {
				ground = function(u, d, from)
					local x0, _, z0, _ = span(u, u, d, d)
					local top = if from > base then base else nil -- the terrain
					for _, b in near :: { Box } do
						if b.x0 <= x0 and b.x1 >= x0 and b.z0 <= z0 and b.z1 >= z0 and b.y1 < from then
							top = math.max(top or b.y1, b.y1)
						end
					end
					return top
				end,
				clear = function(u0_, u1_, y0, y1, dNear, dFar)
					return not hits(u0_ + 0.1, u1_ - 0.1, y0, y1, dNear + 0.1, dFar - 0.1)
				end,
				wall = function(u0_, u1_, y0, y1)
					return Remnants.share({ u0 = u0_, u1 = u1_, y0 = y0, y1 = y1 }, faces)
				end,
			})
			local where = `{model.Name}/{piece.Name}/{circuit.Name} ({shape.wide} x {shape.high})`
			local u0_, u1_ = spot.u - shape.wide / 2, spot.u + shape.wide / 2
			local dNear, dFar = spot.d - shape.high / 2, spot.d + shape.high / 2
			local y0, y1 = spot.y - shape.thick / 2, spot.y + shape.thick / 2
			-- Flat: what it covers on the ground is the sign's face, and it stands only its thickness high.
			if shape.thick > 2 or y1 > shape.y then
				table.insert(failures, `{where}: not flat below where it hung`)
			end
			if dNear < 0.4 then
				table.insert(failures, `{where}: reaches into the wall or its openings ({dNear})`)
			end
			if hits(u0_ + 0.1, u1_ - 0.1, y0 + 0.2, y1 + 0.2, dNear + 0.1, dFar - 0.1) then
				inClutter += 1
			end
			if y0 > base + Config.sign.upStep then
				raised += 1
			end
			if
				Remnants.share({ u0 = u0_, u1 = u1_, y0 = y0 + 1, y1 = y0 + Config.sign.doorHeight }, faces)
				< 0.95
			then
				shortOfWall += 1
			end
		end
	end
end

-- With no ground, or no level ground, it still gets a place in front of where it hung, on the ground there.
local hung = { u = 3, y = 20, wide = 5, high = 5, thick = 0.5 }
local tries = 0
for _, ground in
	{
		function()
			return nil
		end,
		function(u: number, d: number)
			tries += 1
			return (u + d + tries) % 3
		end,
	} :: { any }
do
	local spot = SignFall.spot(hung, 0, {
		ground = ground,
		clear = function()
			return false
		end,
		wall = function()
			return 0
		end,
	})
	if spot.u ~= hung.u or spot.d < hung.high / 2 + 0.4 or spot.y > 3 then
		table.insert(failures, `no level ground: left at {spot.u}, {spot.d}, {spot.y}`)
	end
end

for i, failure in failures do
	if i > 20 then
		break
	end
	print("FAILED " .. failure)
end
print(
	`{signs} signs on breakable walls: {#failures} faults; {inClutter} partly in something, {raised} above the foot of their building, {shortOfWall} not all against standing wall`
)
if signs == 0 or #failures > 0 then
	process.exit(1)
end
