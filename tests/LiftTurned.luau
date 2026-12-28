--!nocheck
-- Lifts in turned shafts: the real builder (tools/sweep/parts/Lift) and the real ride code (src/simulation/Lifts) in a
-- made-up world, at several yaws. Run with lune run tests/LiftTurned.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Kit = require("../tools/city/kit")
local Lift = require("../tools/sweep/parts/Lift")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local YAWS = { 0, 30, 47, 90, 180 }
local STOPS = {
	{ y = 28, name = "Hall", doors = { "front" } },
	{ y = 42, name = "Gallery", doors = { "front", "back" } },
	{ y = 98, name = "Crown", doors = { "back" }, slim = true },
}

local function near(a, b, what, slack)
	assert(math.abs(a - b) <= (slack or 1e-3), `{what}: {a} is not {b}`)
end

local function frameAt(yaw)
	return CFrame.new(310, 6, -125) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function build(yaw)
	local root = roblox.Instance.new("Model")
	local kit = Kit.new("Test", root)
	local model = Lift.put(kit, frameAt(yaw), { name = "Test", stops = STOPS })
	return model, root
end

-- ---- the source files, with made-up services
local now = 0
local players = {}
local tagged = {}
local function signal()
	return { Connect = function() end }
end
local services = {
	Players = {
		GetPlayers = function()
			return players
		end,
	},
	CollectionService = {
		GetTagged = function()
			return tagged
		end,
		GetInstanceAddedSignal = signal,
		GetInstanceRemovedSignal = signal,
	},
	RunService = {
		IsClient = function()
			return false
		end,
		GetPredictionStatus = function()
			return "Predicted"
		end,
	},
}

local workspace = {}
-- Turned boxes: the ray is taken into each part's own space. Only the parts on the include list are met.
function workspace:Raycast(origin, displacement, params)
	local best
	for _, part in params.FilterDescendantsInstances do
		local at = part.CFrame:PointToObjectSpace(origin)
		local way = part.CFrame:VectorToObjectSpace(displacement)
		local half = part.Size / 2
		local enter, leave = -math.huge, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local o, d = at[axis], way[axis]
			if math.abs(d) < 1e-9 then
				if math.abs(o) > half[axis] then
					enter = math.huge
				end
			else
				local a, b = (-half[axis] - o) / d, (half[axis] - o) / d
				enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
			end
		end
		if
			enter >= 0
			and enter <= 1
			and enter <= leave
			and (not best or enter * displacement.Magnitude < best.Distance)
		then
			best = {
				Instance = part,
				Position = origin + displacement * enter,
				Distance = enter * displacement.Magnitude,
			}
		end
	end
	return best
end

local shared = { Config = {} }
local folder
folder = {
	WaitForChild = function(_, name)
		return if name == "Shared" then shared else folder
	end,
}
local function node(value)
	return setmetatable({
		WaitForChild = function(_, name)
			return value[name]
		end,
	}, { __index = value })
end

local function load(path)
	return luau.load(fs.readFile(path), {
		debugName = path,
		injectGlobals = true,
		environment = {
			game = {
				GetService = function(_, name)
					return services[name]
						or {
							WaitForChild = function()
								return node(shared)
							end,
						}
				end,
			},
			require = function(module)
				return module
			end,
			time = function()
				return now
			end,
			workspace = workspace,
			Vector3 = Vector3,
			CFrame = CFrame,
			Enum = {
				KeyCode = setmetatable({}, {
					__index = function(_, key)
						return key
					end,
				}),
				PredictionStatus = { None = "None" },
				PredictionMode = { On = "On" },
				RaycastFilterType = { Include = "Include" },
			},
			RaycastParams = {
				new = function()
					return {}
				end,
			},
		},
	})()
end

local Config = load("src/shared/Config/Lifts.luau")
local LiftMotion = load("src/shared/LiftMotion.luau")
shared.Config = node({ Lifts = Config })
shared.LiftMotion = LiftMotion

local HIP, ROOT = 2, Vector3.new(2, 2, 1)
local SOLE = HIP + ROOT.Y / 2

-- A player whose feet are at `at` (world).
local function body(at)
	local root = setmetatable({
		Size = ROOT,
		CFrame = CFrame.new(at + Vector3.yAxis * SOLE),
		IsA = function()
			return true
		end,
	}, {
		__index = function(self, key)
			return if key == "Position" then self.CFrame.Position else nil
		end,
	})
	local humanoid = { HipHeight = HIP, Health = 100 }
	local character = {
		FindFirstChild = function()
			return root
		end,
		FindFirstChildOfClass = function()
			return humanoid
		end,
	}
	table.insert(players, { Character = character })
	return root
end

-- ---- the cases
local flat, flatAll = build(0)

-- Every part and attribute of a turned lift, taken back into its frame, is the straight one's.
local function sameAsStraight(model, all, yaw)
	local frame, zero = frameAt(yaw), frameAt(0)
	local a, b = flatAll:GetDescendants(), all:GetDescendants()
	assert(#a == #b and #a > 150, `{#b} parts, {#a} straight`)
	local function close(u, v, what)
		near((u - v).Magnitude, 0, what, 2e-3)
	end
	local function sameCFrame(u, v, what)
		local p, q = zero:ToObjectSpace(u), frame:ToObjectSpace(v)
		close(p.Position, q.Position, what)
		close(p.XVector, q.XVector, what)
		close(p.ZVector, q.ZVector, what)
	end
	for index, part in a do
		local other = b[index]
		assert(part.Name == other.Name and part.ClassName == other.ClassName, "different parts")
		if not part:IsA("BasePart") then
			continue
		end
		close(part.Size, other.Size, part.Name .. " size")
		sameCFrame(part.CFrame, other.CFrame, part.Name)
		assert(not other:HasTag("PortalWall"), "a lift takes no portals: only tagged walls do")
		local mine, theirs = part:GetAttributes(), other:GetAttributes()
		for key, value in mine do
			local turned = theirs[key]
			if key == "Slide" then
				close(zero:VectorToObjectSpace(value), frame:VectorToObjectSpace(turned), "Slide")
				-- A leaf is narrowed along its own z, so that must be the way it slides.
				near(math.abs(other.CFrame.ZVector:Dot(turned)), 1, "Slide along the leaf")
			elseif key == "Home" or key == "Doorway" then
				sameCFrame(value, turned, key)
			else
				assert(value == turned, `{key} differs`)
			end
		end
		for key in theirs do
			assert(mine[key] ~= nil, `{key} only on the turned one`)
		end
	end
	for _, key in { "Lift", "Stops", "Names", "Home" } do
		assert(flat:GetAttribute(key) == model:GetAttribute(key), key)
	end
end

local function rides(yaw)
	local model, all = build(yaw)
	sameAsStraight(model, all, yaw)
	local frame = frameAt(yaw)
	-- The middle of the shaft at world height y, moved by x and z in the frame.
	local function spot(x, y, z)
		return (frame * CFrame.new(x, 0, 5.5 + z)).Position * Vector3.new(1, 0, 1) + Vector3.yAxis * y
	end

	table.clear(players)
	tagged = {
		{
			GetAttribute = function(_, name)
				return model:GetAttribute(name)
			end,
			GetDescendants = function()
				return model:GetDescendants()
			end,
			DescendantAdded = signal(),
		},
	}
	local stops = Config.read(model)
	near(stops[1], 34, "stops are world heights")
	local floor
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			-- The model is used again for every trip, from its built pose.
			if item:GetAttribute("LiftState") then
				floor = item
			end
		end
	end
	local Lifts = load("src/simulation/Lifts.luau")
	Lifts.Setup()

	local function send(from, to, leaveAt)
		floor:SetAttribute("From", from)
		floor:SetAttribute("To", to)
		floor:SetAttribute("LeaveAt", leaveAt)
	end

	-- Riders in all four corners, each way between every two stops.
	for from = 1, #stops do
		for to = 1, #stops do
			if from == to then
				continue
			end
			table.clear(players)
			local riders = {}
			for _, x in { -4.5, 4.5 } do
				for _, z in { -4.5, 4.5 } do
					table.insert(riders, { root = body(spot(x, stops[from], z)), x = x, z = z })
				end
			end
			local beside = body(spot(6.5, stops[from] - 4, 0))
			local before = beside.Position
			send(from, to, 1)
			now = 1
			local ends = LiftMotion.arrival(stops, { from = from, to = to, leaveAt = 1 }, Config) + 1
			while now < ends do
				now += 1 / 60
				Lifts.Step(1 / 60)
			end
			for _, rider in riders do
				local at = rider.root.Position
				near(at.Y - SOLE, stops[to], `yaw {yaw}, {from} to {to}: feet`, 0.06)
				near((at - spot(rider.x, at.Y, rider.z)).Magnitude, 0, "a rider stays over its spot", 0.01)
			end
			near((beside.Position - before).Magnitude, 0, "a body beside the shaft")
			near(floor.CFrame.Position.Y + 0.5, stops[to], "the floor", 0.01)
			near(
				(floor.CFrame.Position - spot(0, floor.CFrame.Position.Y, 0)).Magnitude,
				0,
				"the floor in its shaft",
				0.01
			)
		end
	end

	-- A body in the shaft under the car is put on its floor, in a corner as in the middle.
	table.clear(players)
	send(2, 2, 0)
	local under, over = body(spot(4.8, stops[2] - 7, -4.8)), body(spot(-4.8, stops[2] + 30, 4.8))
	Lifts.Step(1 / 60)
	near(under.Position.Y - SOLE, stops[2] + 0.05, "rescued from under", 0.01)
	near(over.Position.Y - SOLE, stops[2] + 0.05, "rescued from above", 0.01)

	-- A body in a closing door is moved along the way through it, to the side it is nearer: front and back.
	for _, z in { -5.4, 5.4 } do
		for _, offset in { -0.3, 0.3 } do
			table.clear(players)
			-- The doors stand at z = -5.35 and 5.35 from the shaft's middle, and reach 4 to each side along x.
			local start = spot(3.5, stops[2], math.sign(z) * 5.35 + offset)
			local root = body(start)
			send(2, 3, 10)
			now = 10 - Config.doorTime / 2
			Lifts.Step(1 / 60)
			local moved = frame:VectorToObjectSpace(root.Position - (start + Vector3.yAxis * SOLE))
			near(moved.X, 0, "not along the doorway", 1e-3)
			near(moved.Z, math.sign(offset) * Config.easeSpeed / 60, "out of the door", 1e-3)
		end
	end

	-- The doors of the stop the car stands at draw back into their jambs; the others stay shut.
	send(2, 2, 0)
	now = 20
	Lifts.Step(1 / 60)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item:GetAttribute("LiftStop") and not item:GetAttribute("Stile") then
			local open = item:GetAttribute("LiftStop") == 2
			near(item.Size.Z, if open then 0.05 else 4, "a leaf", 1e-3)
			assert(item.CanCollide == not open)
			local home = item:GetAttribute("Home")
			local moved = frame:VectorToObjectSpace(item.CFrame.Position - home.Position)
			near(moved.Z, 0, "a leaf stays in its wall", 1e-3)
			near(math.abs(moved.X), if open then 3.95 / 2 else 0, "a leaf draws aside", 1e-3)
		end
	end

	-- A shot judged in the past meets the car where it was, near a corner.
	send(1, 3, 1)
	now = 2.8
	Lifts.Step(1 / 60)
	local past = LiftMotion.pose(stops, { from = 1, to = 3, leaveAt = 1 }, now - 0.2, Config).y
	local from = spot(4.4, past - 0.5, -20)
	local way = spot(4.4, past - 0.5, 0) - from
	local hit, shift = Lifts.cast(from, way, 0.2)
	assert(hit, `yaw {yaw}: the shot missed the car's floor`)
	assert(shift.Y > 1 and math.abs(shift.X) + math.abs(shift.Z) < 1e-6)
end

local failed = 0
for _, yaw in YAWS do
	local ok, problem = pcall(rides, yaw)
	if ok then
		print(`turned lifts: {yaw} degrees passed`)
	else
		failed += 1
		print(`FAILED at {yaw} degrees: {problem}`)
	end
	-- The same questions about who is in the car or the shaft, asked in the shaft's frame.
	local frame = frameAt(yaw)
	local function over(x, z)
		return frame:PointToObjectSpace((frame * CFrame.new(x, 3, z)).Position)
	end
	assert(LiftMotion.aboard(over(4.9, -4.9), 3, 5, 9) and not LiftMotion.aboard(over(5.5, 0), 0, 5, 9))
	assert(
		LiftMotion.rescue(over(4.9, 4.9), -5, 5, 9, 300) and not LiftMotion.rescue(over(8, 0), -5, 5, 9, 300)
	)
end
process.exit(if failed == 0 then 0 else 1)
