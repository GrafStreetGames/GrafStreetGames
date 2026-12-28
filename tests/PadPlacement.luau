--!nocheck
-- Portals on pads made of turned pieces, with the real Placement and PortalPad in a made-up world of turned boxes.
-- Run with lune run tests/PadPlacement.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Vector2 = roblox.Vector3, roblox.CFrame, roblox.Vector2

local boxes = {} -- the parts in the world
local workspace = {}

local function axesOf(cframe)
	return { cframe.RightVector, cframe.UpVector, cframe.LookVector }
end

-- A turned box swept along `displacement` against a still one: the separating axis test through time, so it is exact.
-- A cast ignores what it starts inside, as in Roblox.
local function sweep(cframe, size, displacement)
	local moving, half = axesOf(cframe), { size.X / 2, size.Y / 2, size.Z / 2 }
	local best
	for _, part in boxes do
		local still = axesOf(part.CFrame)
		local other = { part.Size.X / 2, part.Size.Y / 2, part.Size.Z / 2 }
		local axes = {}
		for i = 1, 3 do
			table.insert(axes, moving[i])
			table.insert(axes, still[i])
			for j = 1, 3 do
				local cross = moving[i]:Cross(still[j])
				if cross.Magnitude > 1e-6 then
					table.insert(axes, cross.Unit)
				end
			end
		end
		local enter, leave, normal = -math.huge, math.huge, Vector3.zero
		for _, axis in axes do
			local reach = 0
			for i = 1, 3 do
				reach += math.abs(axis:Dot(moving[i])) * half[i] + math.abs(axis:Dot(still[i])) * other[i]
			end
			local apart = (cframe.Position - part.CFrame.Position):Dot(axis)
			local speed = displacement:Dot(axis)
			if math.abs(speed) < 1e-9 then
				if math.abs(apart) >= reach - 1e-7 then
					enter = math.huge
				end
			else
				local a, b = (-reach - apart) / speed, (reach - apart) / speed
				if a > b then
					a, b = b, a
				end
				if a > enter then
					enter, normal = a, axis * -math.sign(speed)
				end
				leave = math.min(leave, b)
			end
		end
		if enter >= 0 and enter <= 1 and enter < leave and (not best or enter < best.fraction) then
			best = {
				fraction = enter,
				Instance = part,
				Position = cframe.Position + displacement * enter,
				Distance = displacement.Magnitude * enter,
				Normal = normal,
			}
		end
	end
	return best
end
function workspace:Raycast(origin, displacement)
	return sweep(CFrame.new(origin), Vector3.zero, displacement)
end
function workspace:Blockcast(cframe, size, displacement)
	return sweep(cframe, size, displacement)
end

local shared = { Config = {} }
local modules = {}
local function load(path)
	return luau.load(fs.readFile(path), {
		debugName = path,
		injectGlobals = true,
		environment = {
			game = {
				GetService = function()
					return { Shared = shared }
				end,
			},
			workspace = workspace,
			script = { Parent = modules },
			require = function(module)
				return module
			end,
			Vector3 = Vector3,
			Vector2 = Vector2,
			CFrame = CFrame,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
		},
	})()
end
local rules = load("src/shared/Config/Portals.luau")
shared.Config.Portals = rules
shared.PortalMath = load("src/shared/PortalMath.luau")
shared.PortalPad = load("src/shared/PortalPad.luau")
modules.Flat = load("src/simulation/Portals/Flat.luau")
shared.PortalHosts = {
	isEnabled = function()
		return false
	end,
	get = function() end,
}
local Placement = load("src/simulation/Portals/Placement.luau")
local PortalPad = shared.PortalPad

local folder = {}
function folder:GetChildren()
	local list = {}
	for _, part in boxes do
		if part.Parent == self then
			table.insert(list, part)
		end
	end
	return list
end

local function part(cframe, size, attributes, parent)
	local made =
		{ CFrame = cframe, Position = cframe.Position, Size = size, Anchored = true, Parent = parent }
	function made:IsA(class)
		return class == "BasePart"
	end
	function made:HasTag(tag)
		return attributes ~= nil and tag == rules.WallTag
	end
	function made:GetAttribute(name)
		return if attributes then attributes[name] else nil
	end
	table.insert(boxes, made)
	return made
end

local function pad(name, points, height, up)
	local parts = {}
	for _, blank in PortalPad.layout(points, height, up) do
		local attributes = {
			Pad = name,
			Piece = blank.index,
			Width = blank.width,
			Height = blank.height,
			Front = blank.front,
		}
		table.insert(parts, part(blank.cframe, blank.size, attributes, folder))
	end
	return parts
end

-- Joints of pieces `width` wide that turn by `turn` degrees each, centred before the origin, facing about +Z. A turn
-- above zero bends outward, round something behind the pad.
local function arc(count, width, turn, height)
	local points = { Vector3.new(0, height or 0, 0) }
	for index = 1, count do
		local angle = math.rad(turn * (index - (count + 1) / 2))
		points[index + 1] = points[index] + Vector3.new(math.cos(angle), 0, -math.sin(angle)) * width
	end
	local middle = (points[1] + points[count + 1]) / 2
	for index, point in points do
		points[index] = point - Vector3.new(middle.X, 0, middle.Z)
	end
	return points
end

local function world()
	table.clear(boxes)
	part(CFrame.new(0, -1, 0), Vector3.new(200, 2, 200))
end

local function aimAt(point, out, others)
	local from = point + out * 8
	local cframe, _, why = Placement.find(from, -out, others or {}, {}, true)
	return cframe, why
end

local function near(a, b, message)
	assert(math.abs(a - b) < 0.05, `{message}: expected {b}, got {a}`)
end

local function portal(cframe)
	return { cframe = cframe, size = rules.Size }
end

local halfX = rules.Size.X / 2

-- The opening lies wholly on one piece and faces its way. Returns the piece and the place on it.
local function onOnePiece(parts, cframe, message)
	for index, each in parts do
		local frame, width, height = PortalPad.frameOf(each)
		local at = frame:PointToObjectSpace(cframe.Position)
		if math.abs(at.Z) < 0.05 and cframe.LookVector:Dot(frame.ZVector) > 0.999 then
			if
				math.abs(at.X) <= width / 2 - halfX + 0.05
				and math.abs(at.Y) <= height / 2 - rules.Size.Y / 2 + 0.05
			then
				return index, at
			end
		end
	end
	error(`{message}: not on one piece: {cframe}`)
end

-- Every joint and both outer edges of a pad bent outward, inward and straight.
for _, turn in { 10, -10, 0 } do
	world()
	local parts = pad("bent", arc(3, 14, turn), 16)
	for index, each in parts do
		local frame, width = PortalPad.frameOf(each)
		for _, x in { -width / 2 + 0.2, -2, 0, 2, width / 2 - 0.2 } do
			local point = frame * Vector3.new(x, 0, 0)
			local cframe = aimAt(point, frame.ZVector)
			assert(cframe, `turn {turn}: refused on piece {index} at {x}`)
			local on = onOnePiece(parts, cframe, `turn {turn} piece {index} at {x}`)
			assert(on == index, `turn {turn}: piece {index} at {x} landed on {on}`)
			assert((cframe.Position - point).Magnitude < 5, "slid too far")
		end
	end

	-- Two side by side on one 14 wide piece.
	local frame = PortalPad.frameOf(parts[2])
	local first = aimAt(frame * Vector3.new(-6, 0, 0), frame.ZVector)
	local second = aimAt(frame * Vector3.new(6, 0, 0), frame.ZVector, { portal(first) })
	assert(second, `turn {turn}: no second portal beside the first`)
	assert(
		onOnePiece(parts, first, "first") == 2 and onOnePiece(parts, second, "second") == 2,
		"not both on piece 2"
	)
	assert(math.abs((first.Position - second.Position).Magnitude) >= rules.Size.X, "they overlap")

	-- Pieces in one plane are one flat surface, so a portal may lie over their joint.
	if turn == 0 then
		continue
	end
	-- A portal in the middle of a piece leaves no room on it: the next goes to the neighbour nearer to the aim.
	local middle = aimAt(frame.Position, frame.ZVector)
	for _, side in { -1, 1 } do
		local beside = aimAt(frame * Vector3.new(side * 3, 0, 0), frame.ZVector, { portal(middle) })
		assert(beside, `turn {turn}: nothing beside a middle portal, side {side}`)
		local on = onOnePiece(parts, beside, "neighbour")
		assert(on == 2 + side, `turn {turn}: side {side} went to piece {on}`)
	end
end

-- A wide flat pad: two beside each other anywhere, and the second slides to whichever side has room.
world()
local wide = pad("wide", arc(1, 80, 0), 28)
for _, x in { -39.5, -20, 0, 20, 39.5 } do
	local point = Vector3.new(x, 14, 0)
	local first = aimAt(point, Vector3.zAxis)
	assert(first, `wide: refused at {x}`)
	onOnePiece(wide, first, "wide")
	local second = aimAt(point, Vector3.zAxis, { portal(first) })
	assert(second, `wide: no room for a second at {x}`)
	onOnePiece(wide, second, "wide second")
	near((second.Position - first.Position).Magnitude, rules.Size.X, `wide: side by side at {x}`)
end
-- Aimed low, it is lowered to the floor.
near(aimAt(Vector3.new(10, 3, 0), Vector3.zAxis).Position.Y, rules.Size.Y / 2, "floor snap")

-- A pad with no room left says so.
world()
local small = pad("small", arc(1, 14, 0), 12)
local middle = aimAt(Vector3.new(0, 6, 0), Vector3.zAxis)
local none, why = aimAt(Vector3.new(2, 6, 0), Vector3.zAxis, { portal(middle) })
assert(not none and why == Placement.Reason.Taken, `full pad: {why}`)
assert(small)

-- Ceilings that lean, and flat: only pads take portals there.
for _, lean in { 30, 60, 90 } do
	world()
	-- The surface leans out over the room by `lean` degrees from upright.
	local up = Vector3.new(0, math.cos(math.rad(lean)), math.sin(math.rad(lean)))
	local parts = pad("roof", { Vector3.new(-16, 20, 0), Vector3.new(16, 20, 0) }, 16, up)
	local frame = PortalPad.frameOf(parts[1])
	assert(frame.ZVector.Y < -0.4, `lean {lean}: does not face down`)
	for _, x in { -15.8, 0, 15.8 } do
		local cframe = aimAt(frame * Vector3.new(x, 0, 0), frame.ZVector)
		assert(cframe, `lean {lean}: refused at {x}`)
		onOnePiece(parts, cframe, `lean {lean}`)
		assert(modules.Flat.isDown(cframe), "not taken as facing down")
	end
end
world()
part(CFrame.new(0, 21, 0), Vector3.new(30, 2, 30), {}, folder)
assert(not Placement.find(Vector3.new(0, 5, 0), Vector3.yAxis, {}, {}, true), "a plain ceiling took a portal")

-- The shape of a bent pad: as long as its pieces, and its pieces meet.
world()
local parts = pad("shape", arc(5, 14, 10), 20)
local shape = PortalPad.shape(PortalPad.pieces(parts[3]))
near(shape.width, 70, "length")
for index, piece in PortalPad.pieces(parts[1]) do
	for _, s in { piece.s, piece.s + piece.width / 2, piece.s + piece.width } do
		local x, z = PortalPad.at(shape, s)
		local at = shape.frame * Vector3.new(x, 0, z)
		local on = piece.frame * Vector3.new(s - piece.s - piece.width / 2, 0, 0)
		assert((at - on).Magnitude < 0.01, `shape piece {index} at {s}: {at} against {on}`)
	end
end

-- The map check of a pad's form: a good bend passes; a sharp turn, a narrow piece and a gap do not.
local Pads = require("../tools/city/pads")
local checkPads = require("../tools/city/check/Pads")
local function faults(points, shift)
	local model = roblox.Instance.new("Model")
	for _, blank in Pads.layout(points, 20) do
		local made = roblox.Instance.new("Part")
		made.Size, made.CFrame = blank.size, blank.cframe
		if shift and blank.index == 2 then
			made.CFrame += shift
		end
		made:SetAttribute("Pad", "p")
		made:SetAttribute("Piece", blank.index)
		made:SetAttribute("Width", blank.width)
		made:SetAttribute("Height", blank.height)
		made:SetAttribute("Front", blank.front)
		made.Parent = model
	end
	local count = 0
	checkPads(model, function()
		count += 1
	end)
	return count
end
assert(faults(arc(4, 16, 10)) == 0, "a good outward pad was refused")
assert(faults(arc(4, 16, -10)) == 0, "a good inward pad was refused")
assert(faults(arc(3, 16, 15)) > 0, "a 15 degree turn passed")
assert(faults(arc(3, 12, 5)) > 0, "a 12 wide piece passed")
assert(faults(arc(3, 16, 5), Vector3.new(0, 0, 0.5)) > 0, "a gap passed")

print("Pad placement checks passed")
