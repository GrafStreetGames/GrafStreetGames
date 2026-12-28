--!strict
-- Takes the calls of the tower lifts and sends the cars. What it decides goes on the car's floor as attributes;
-- src/simulation/Lifts moves the car from those on both sides.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lifts"))
local LiftMotion = require(Shared:WaitForChild("LiftMotion"))

-- The rubble guard may or may not be there yet (src/server/DestructionGuards); shots and lift glass both pass it.
local GUARD = "RubbleGuard"
for _, group in { Config.group, Config.shots, GUARD } do
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end
PhysicsService:CollisionGroupSetCollidable(Config.group, Config.shots, false)
PhysicsService:CollisionGroupSetCollidable(GUARD, Config.shots, false)
PhysicsService:CollisionGroupSetCollidable(GUARD, Config.group, false)

type Lift = {
	stops: { number },
	names: { string },
	home: number,
	floor: BasePart,
	calls: { [number]: number },
	pass: { [number]: boolean }, -- stops it only opens at for a moment
	way: number,
	usedAt: number, -- the last moment someone stood in the car
	chosenAt: number,
	doorways: { { stop: number, at: CFrame } },
	labels: { { prompt: ProximityPrompt, stop: number } },
}

local lifts: { Lift } = {}

local function state(lift: Lift)
	return {
		from = lift.floor:GetAttribute("From") :: number,
		to = lift.floor:GetAttribute("To") :: number,
		leaveAt = lift.floor:GetAttribute("LeaveAt") :: number,
	}
end

local function alive(player: any, at: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root ~= nil
		and root:IsA("BasePart")
		and humanoid ~= nil
		and humanoid.Health > 0
		and (root.Position - at).Magnitude <= Config.reach + 4
end

-- Whether any living body stands where `test` says.
local function anyone(test: (root: BasePart, sole: number) -> boolean): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			if test(root, humanoid.HipHeight + root.Size.Y / 2) then
				return true
			end
		end
	end
	return false
end

local function aboard(lift: Lift, root: BasePart, sole: number, y: number): boolean
	local home = lift.floor:GetAttribute("Home") :: CFrame
	local over = home:PointToObjectSpace(root.Position)
	return LiftMotion.aboard(over, root.Position.Y - sole - y, Config.half, Config.height)
end

-- A lift whose building is coming down (src/server/TowerCollapse) is out of service until it stands again.
local function down(lift: Lift): boolean
	local model = lift.floor:FindFirstAncestorWhichIsA("Model")
	while model and not model:GetAttribute("Lift") do
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return model ~= nil and model:GetAttribute("Down") == true
end

local function call(lift: Lift, stop: number)
	if down(lift) then
		return
	end
	local now = time()
	local pose = LiftMotion.pose(lift.stops, state(lift), now, Config)
	-- Already there, with the doors open.
	if pose.stop == stop and pose.arrived then
		return
	end
	lift.calls[stop] = lift.calls[stop] or now
end

local function prompt(host: Instance, action: string, object: string): ProximityPrompt
	local made = Instance.new("ProximityPrompt")
	made.ActionText, made.ObjectText = action, object
	made.KeyboardKeyCode, made.GamepadKeyCode = Config.key, Config.pad
	made.HoldDuration, made.MaxActivationDistance = 0, Config.reach
	made.RequiresLineOfSight = false
	made.Parent = host
	return made
end

local function add(model: Instance)
	local name = model:GetAttribute("Lift")
	if type(name) ~= "string" then
		return
	end
	local stops, names, home = Config.read(model)
	local floor: BasePart? = nil
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item:GetAttribute("LiftState") then
			floor = item
		end
	end
	assert(floor, `lift {name} has no floor`)
	floor:SetAttribute("From", home)
	floor:SetAttribute("To", home)
	floor:SetAttribute("LeaveAt", 0)
	local lift: Lift = {
		stops = stops,
		names = names,
		home = home,
		floor = floor,
		calls = {},
		pass = {},
		way = 1,
		usedAt = 0,
		chosenAt = 0,
		doorways = {},
		labels = {},
	}
	table.insert(lifts, lift)

	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local door, doorway = item:GetAttribute("LiftStop"), item:GetAttribute("Doorway")
		if type(door) == "number" and typeof(doorway) == "CFrame" then
			table.insert(lift.doorways, { stop = door, at = doorway })
		end
		local stop = item:GetAttribute("LiftCall")
		local button = item:GetAttribute("LiftButton")
		if type(stop) == "number" then
			local made = prompt(item, "Call lift", names[stop])
			made.RequiresLineOfSight = true
			table.insert(lift.labels, { prompt = made, stop = stop })
			made.Triggered:Connect(function(player)
				if alive(player, item.Position) then
					call(lift, stop)
				end
			end)
		elseif type(button) == "string" then
			-- In an attachment, which each client moves in front of its own eyes (src/client/Lifts).
			local up = button == "up"
			local hold = Instance.new("Attachment")
			hold.Name = "control"
			hold.Parent = item
			local made = prompt(hold, if up then "Up" else "Down", "")
			if not up then
				made.KeyboardKeyCode, made.GamepadKeyCode = Config.downKey, Config.downPad
			end
			made.UIOffset = Vector2.new(if up then -90 else 90, 0)
			made.Triggered:Connect(function(player)
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local y = LiftMotion.pose(lift.stops, state(lift), time(), Config).y
				if
					not root
					or not root:IsA("BasePart")
					or not humanoid
					or humanoid.Health <= 0
					or not aboard(lift, root, humanoid.HipHeight + root.Size.Y / 2, y)
				then
					return
				end
				local at: number = state(lift).to
				if up then
					local top = #lift.stops
					local others = false
					for other in lift.calls do
						if other ~= top and not (other > lift.home and other < top) then
							others = true
						end
					end
					if not others then
						for _, pass in LiftMotion.passes(at, lift.home, top) do
							call(lift, pass)
							lift.pass[pass] = true
						end
					end
					call(lift, top)
				else
					call(lift, LiftMotion.down(at, lift.home))
				end
			end)
		end
	end
end

for _, model in CollectionService:GetTagged(Config.tag) do
	add(model)
end
CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)

RunService.PostSimulation:Connect(function()
	local now = time()
	for _, lift in lifts do
		if down(lift) then
			-- Back at the street with no calls, so the rebuilt tower has it there.
			table.clear(lift.calls)
			table.clear(lift.pass)
			lift.floor:SetAttribute("From", Config.street)
			lift.floor:SetAttribute("To", Config.street)
			lift.floor:SetAttribute("LeaveAt", 0)
			continue
		end
		local current = state(lift)
		local pose = LiftMotion.pose(lift.stops, current, now, Config)
		local arrive = if current.from == current.to
			then current.leaveAt
			else LiftMotion.arrival(lift.stops, current, Config)
		for _, label in lift.labels do
			local text = if lift.calls[label.stop] or (current.to == label.stop and not pose.arrived)
				then "Coming"
				else "Call lift"
			if label.prompt.ActionText ~= text then
				label.prompt.ActionText = text
			end
		end
		if anyone(function(root, sole)
			return aboard(lift, root, sole, pose.y)
		end) then
			lift.usedAt = now
		end
		-- A body in the doorway of a car about to leave holds it, for a while.
		if current.from ~= current.to and now < current.leaveAt and now - lift.chosenAt < Config.holdCap then
			local held = anyone(function(root)
				for _, door in lift.doorways do
					local at = door.at:PointToObjectSpace(root.Position)
					if
						door.stop == current.from
						and math.abs(at.X) < 1.2
						and math.abs(at.Z) < Config.doorHalf
						and math.abs(at.Y) < Config.height / 2
					then
						return true
					end
				end
				return false
			end)
			if held then
				lift.floor:SetAttribute("LeaveAt", now + Config.lead)
			end
		end
		if not pose.arrived then
			-- A call for where it is going anyway is answered by this trip.
			continue
		end
		local at = current.to
		lift.calls[at] = nil
		-- Someone waiting elsewhere shortens the stand. Where the trip only passes, its own end is not waiting.
		local waiting = false
		for stop in lift.calls do
			if not (lift.pass[at] and (stop == #lift.stops or lift.pass[stop])) then
				waiting = true
			end
		end
		local dwell = if lift.pass[at]
			then if waiting then Config.passHurry else Config.passDwell
			else if waiting then Config.hurry else Config.dwell
		if current.from ~= current.to and now < arrive + dwell then
			continue
		end
		lift.pass[at] = nil
		local nextStop = LiftMotion.choose(at, lift.way, lift.calls, now, Config)
		if not nextStop then
			if at ~= lift.home and now > math.max(arrive, lift.usedAt) + Config.park then
				nextStop = lift.home
			else
				continue
			end
		end
		local chosen = nextStop :: number
		lift.way = if chosen > (at :: number) then 1 else -1
		lift.floor:SetAttribute("From", at)
		lift.floor:SetAttribute("To", chosen)
		lift.floor:SetAttribute("LeaveAt", now + Config.lead)
		lift.chosenAt = now
	end
end)
