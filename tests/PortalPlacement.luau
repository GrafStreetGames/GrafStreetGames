--!nocheck
-- Where a portal lands on a gate, with the real Placement in a made-up world of upright boxes.
-- Run with lune run tests/PortalPlacement.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Vector2 = roblox.Vector3, roblox.CFrame, roblox.Vector2

local boxes = {} -- { min, max, instance }
local workspace = {}

-- A box of half size `grow` swept along `displacement`. A cast ignores what it starts inside, as in Roblox.
local function sweep(origin, displacement, grow)
	local best
	for _, box in boxes do
		local enter, leave, axis = -math.huge, math.huge, "X"
		for _, key in { "X", "Y", "Z" } do
			local low, high = box.min[key] - grow[key], box.max[key] + grow[key]
			local o, d = origin[key], displacement[key]
			if math.abs(d) < 1e-9 then
				if o <= low or o >= high then
					enter = math.huge
				end
			else
				local a, b = (low - o) / d, (high - o) / d
				if a > b then
					a, b = b, a
				end
				if a > enter then
					enter, axis = a, key
				end
				leave = math.min(leave, b)
			end
		end
		if enter >= 0 and enter <= 1 and enter < leave and (not best or enter < best.fraction) then
			best = {
				fraction = enter,
				Instance = box.instance,
				Position = origin + displacement * enter,
				Distance = displacement.Magnitude * enter,
				Normal = Vector3.new(
					if axis == "X" then -math.sign(displacement.X) else 0,
					if axis == "Y" then -math.sign(displacement.Y) else 0,
					if axis == "Z" then -math.sign(displacement.Z) else 0
				),
			}
		end
	end
	return best
end
function workspace:Raycast(origin, displacement)
	return sweep(origin, displacement, Vector3.zero)
end
function workspace:Blockcast(cframe, size, displacement)
	local x, y, z = cframe.RightVector, cframe.UpVector, cframe.LookVector
	local half = size / 2
	local grow = Vector3.new(
		math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
		math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
		math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
	)
	return sweep(cframe.Position, displacement, grow)
end

local rules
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
rules = table.clone(load("src/shared/Config/Portals.luau"))
shared.Config.Portals = rules
shared.PortalMath = load("src/shared/PortalMath.luau")
modules.Flat = load("src/simulation/Portals/Flat.luau")
local underside = { on = false, panel = nil }
shared.PortalHosts = {
	isEnabled = function()
		return underside.on
	end,
	get = function()
		return underside.panel
	end,
}
local Placement = load("src/simulation/Portals/Placement.luau")

local function box(min, max, material, pane)
	table.insert(boxes, {
		min = min,
		max = max,
		instance = {
			Anchored = true,
			IsA = function()
				return false
			end,
			HasTag = function(_, tag)
				return tag == rules.WallTag or (pane == true and tag == "BreakablePane")
			end,
			GetAttribute = function(_, name)
				return if name == "Mat" then material else nil
			end,
		},
	})
end
-- A gate panel 14 wide and 12.5 high standing on a floor, facing +Z.
box(Vector3.new(-30, -2, -30), Vector3.new(30, 0, 30))
box(Vector3.new(-7, 0, -2), Vector3.new(7, 12.5, 0))

local function bottomAt(height, across)
	local at = Vector3.new(across or 0, height, 0)
	local from = at + Vector3.new(0, 0, 8)
	local cframe = Placement.find(from, (at - from).Unit, {}, {}, true)
	assert(cframe, `refused at {height} {across}`)
	return cframe.Position.Y - rules.Size.Y / 2, cframe
end
local function near(a, b, message)
	assert(math.abs(a - b) < 0.05, `{message}: expected {b}, got {a}`)
end

-- The middle of the panel, a little higher, and a corner near the floor all end on the floor.
for _, height in { 0.5, 4.5, 6.25, 6.6 } do
	near(bottomAt(height), 0, `aimed {height} up`)
end
-- Higher than the snap distance, the portal stays where it was aimed.
near(bottomAt(8), 3.5, "aimed high")
near(bottomAt(12.4, 6.9), 3.5, "a top corner slides in and stays")
-- A panel that starts 0.4 above its floor: down to its lower edge. The floor is two parts that meet in the middle.
local flat = boxes
boxes = {}
box(Vector3.new(-30, -2, -30), Vector3.new(0, 0, 30))
box(Vector3.new(0, -2, -30), Vector3.new(30, 0, 30))
box(Vector3.new(-7, 0.4, -2), Vector3.new(7, 12.9, 0))
near(bottomAt(6.65), 0.4, "stops at the panel's edge")
boxes = flat
rules.FloorSnap = 0
near(bottomAt(6.25), 1.75, "turned off")
rules.FloorSnap = 2.5
-- Another portal under it keeps it up.
local below = { cframe = CFrame.lookAlong(Vector3.new(0, -2.75, 0), Vector3.new(0, 0, 1)), size = rules.Size }
local at, from = Vector3.new(0, 6.25, 0), Vector3.new(0, 6.25, 8)
local kept = Placement.find(from, (at - from).Unit, { below }, {}, true)
assert(kept and kept.Position.Y > 6, `stays clear of the portal below: {kept}`)

-- Breakable walls and panes take none, even when marked: the portal would stay in the air after they are gone.
for _, kind in { { "concrete", false }, { nil, true } } do
	boxes = {}
	box(Vector3.new(-30, -2, -30), Vector3.new(30, 0, 30))
	box(Vector3.new(-7, 0, -2), Vector3.new(7, 12.5, 0), kind[1], kind[2])
	assert(not Placement.find(from, (at - from).Unit, {}, {}, true), "a breakable wall took a portal")
end
boxes = flat

-- Under a moving panel: two fixed places, the nearer first, then a refusal. Nothing on the sides or the top.
boxes = {}
box(Vector3.new(-7, 20, -7), Vector3.new(7, 20.3, 7))
local panel = boxes[1].instance
panel.Name = "Panel under test"
panel.CFrame = CFrame.new(0, 20.15, 0)
underside.on, underside.panel = true, panel
local function under(others, x)
	local from = Vector3.new(x, 0, 0)
	return Placement.find(from, Vector3.yAxis, others, {}, true)
end
local first, walls, _, host, offset = under({}, 1)
assert(first and next(walls) == nil and host == panel and offset, "no portal under the panel")
near(first.Position.X, 3.5, "the nearer place")
near(first.Position.Y, 20, "on the bottom face")
near(first.LookVector.Y, -1, "faces down")
near(first.UpVector.Z, -1, "up along the nose")
local second = under({ { cframe = first, size = rules.Size } }, 1)
near(second.Position.X, -3.5, "the other place")
local third, _, why =
	under({ { cframe = first, size = rules.Size }, { cframe = second, size = rules.Size } }, 1)
assert(not third and why == Placement.Reason.Taken, "a third portal under one panel")
assert(not Placement.find(Vector3.new(0, 30, 0), -Vector3.yAxis, {}, {}, true), "a portal on the top")
assert(not Placement.find(Vector3.new(20, 20.15, 0), -Vector3.xAxis, {}, {}, true), "a portal on the side")
underside.on = false
assert(not under({}, 1), "switched off, and it still took one")
print("Portal placement checks passed")
