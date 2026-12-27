--!strict
-- Takes the calls of the tower lifts and sends the cars. What it decides goes on the car's floor as attributes;
-- src/simulation/Lifts moves the car from those on both sides.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lifts"))
local LiftMotion = require(Shared:WaitForChild("LiftMotion"))

for _, group in { Config.group, Config.shots } do
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end
PhysicsService:CollisionGroupSetCollidable(Config.group, Config.shots, false)

type Lift = {
	stops: { number },
	floor: BasePart,
	calls: { [number]: number },
	pass: { [number]: boolean }, -- stops it only opens at for a moment
	way: number,
	idleSince: number,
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

local function call(lift: Lift, stop: number)
	local now = time()
	local pose = LiftMotion.pose(lift.stops, state(lift), now, Config)
	-- Already there, with the doors open.
	if pose.stop == stop and pose.arrived then
		return
	end
	lift.calls[stop] = lift.calls[stop] or now
end

local function prompt(host: BasePart, action: string, object: string): ProximityPrompt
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
	local floor: BasePart? = nil
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item:GetAttribute("LiftState") then
			floor = item
		end
	end
	assert(floor, `lift {name} has no floor`)
	floor:SetAttribute("From", Config.street)
	floor:SetAttribute("To", Config.street)
	floor:SetAttribute("LeaveAt", 0)
	local lift: Lift = {
		stops = Config.stops(name),
		floor = floor,
		calls = {},
		pass = {},
		way = 1,
		idleSince = 0,
		labels = {},
	}
	table.insert(lifts, lift)

	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local stop = item:GetAttribute("LiftCall")
		local button = item:GetAttribute("LiftButton")
		if type(stop) == "number" then
			local made = prompt(item, "Call lift", Config.names[stop])
			table.insert(lift.labels, { prompt = made, stop = stop })
			made.Triggered:Connect(function(player)
				if alive(player, item.Position) then
					call(lift, stop)
				end
			end)
		elseif type(button) == "string" then
			local up = button == "up"
			local made =
				prompt(item, if up then "Up" else "Down", if up then "to the roof" else "to the ground")
			made.Triggered:Connect(function(player)
				if not alive(player, item.Position) then
					return
				end
				local at: number = state(lift).to
				if up then
					local gallery, roof = #lift.stops - 1, #lift.stops
					if at < gallery then
						call(lift, gallery)
						lift.pass[gallery] = true
					end
					call(lift, roof)
				else
					call(lift, if at > Config.street then Config.street else 1)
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
		if not pose.arrived then
			-- A call for where it is going anyway is answered by this trip.
			continue
		end
		local at = current.to
		lift.calls[at] = nil
		local dwell = if lift.pass[at] then Config.passDwell else Config.dwell
		if current.from ~= current.to and now < arrive + dwell then
			continue
		end
		lift.pass[at] = nil
		local nextStop = LiftMotion.choose(at, lift.way, lift.calls, now, Config)
		if not nextStop then
			if at ~= Config.street and now > arrive + Config.park then
				nextStop = Config.street
			else
				continue
			end
		end
		local chosen = nextStop :: number
		lift.way = if chosen > (at :: number) then 1 else -1
		lift.floor:SetAttribute("From", at)
		lift.floor:SetAttribute("To", chosen)
		lift.floor:SetAttribute("LeaveAt", now + Config.lead)
	end
end)
