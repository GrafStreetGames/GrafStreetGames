--!strict
-- Two-player check: one player goes through the other's portals, then the owner leaves. Does nothing in a normal
-- playtest. From Studio's command bar, in Edit mode:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "portals"))

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

if StudioTestService:GetTestArgs() ~= "portals" then
	return
end

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Drive = require(script.Parent.Drive)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local CENTRE = Config.Size.Y / 2 + 0.02 -- of a portal on the floor
local TIMEOUT = 75
local lines: { string } = {}

local function check(name: string, ok: boolean, detail: string)
	table.insert(lines, `{if ok then "pass" else "FAIL"}  {name}: {detail}`)
end

-- Starting the clients takes a while.
local function waitFor(condition: () -> any): boolean
	local deadline = os.clock() + 40
	while not condition() and os.clock() < deadline do
		task.wait()
	end
	return condition() and true or false
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function run()
	local report = Instance.new("RemoteEvent")
	report.Name = "PortalTwoPlayersReport"
	report.Parent = ReplicatedStorage
	local fromClient: string? = nil
	local fromWatcher: string? = nil
	report.OnServerEvent:Connect(function(_, text: string)
		if text:find("^seen") then
			fromWatcher = text
		else
			fromClient = text
		end
	end)

	local joined = waitFor(function()
		local players = Players:GetPlayers()
		return #players == 2 and rootOf(players[1]) and rootOf(players[2])
	end)
	check("two players join", joined, `{#Players:GetPlayers()} here`)
	if not joined then
		return
	end
	local owner, traveller = Players:GetPlayers()[1], Players:GetPlayers()[2]
	local container = workspace:FindFirstChild("Portals") :: Model
	check("each player gets a pair", #container:GetChildren() == 4, `{#container:GetChildren()} portals`)

	for slot, cframe in
		{
			A = CFrame.lookAlong(Vector3.new(30, CENTRE, -100), Vector3.zAxis),
			B = CFrame.lookAlong(Vector3.new(100, CENTRE, 30), -Vector3.xAxis),
		}
	do
		local part = container:FindFirstChild(`{owner.UserId}{slot}`) :: BasePart
		part.CFrame = cframe
		Drive.hold(cframe)
		part:SetAttribute("Placed", true)
	end
	local root = rootOf(traveller) :: BasePart
	root.CFrame = CFrame.lookAlong(Vector3.new(30, 3.43, -96), -Vector3.zAxis)
	task.wait(1)

	local watcher = script.Watcher:Clone()
	watcher:SetAttribute("UserId", owner.UserId)
	watcher:SetAttribute("Traveller", traveller.UserId)
	watcher:SetAttribute("Entry", Vector3.new(30, CENTRE, -100))
	watcher:SetAttribute("Exit", Vector3.new(100, CENTRE, 30))
	watcher.Parent = ReplicatedStorage
	local client = script.Traveller:Clone()
	client:SetAttribute("UserId", traveller.UserId)
	client.Parent = ReplicatedStorage
	waitFor(function()
		return fromClient
	end)
	local trips = portalState(root):GetAttribute("PortalTrips")
	check("the other player goes through", trips == 1, `{trips} trips, now at {root.Position}`)
	check(
		"their client predicted it",
		fromClient ~= nil and fromClient:find("^ok") ~= nil,
		fromClient or "no answer"
	)
	check(
		"the owner never sees them in between",
		fromWatcher ~= nil and fromWatcher:find("^seen: 0 ") ~= nil,
		fromWatcher or "no answer"
	)
	local ownerRoot = rootOf(owner) :: BasePart
	check(
		"the owner stays put",
		portalState(ownerRoot):GetAttribute("PortalTrips") == 0,
		`at {ownerRoot.Position}`
	)

	-- The owner stands right in the exit. Nobody may end up in a wall or under the floor.
	ownerRoot.CFrame = CFrame.lookAlong(Vector3.new(98.5, 3.43, 30), -Vector3.xAxis)
	root.CFrame = CFrame.lookAlong(Vector3.new(30, 3.43, -93), -Vector3.zAxis)
	task.wait(0.7)
	local tripsBefore = portalState(root):GetAttribute("PortalTrips") :: number
	local pushUntil = os.clock() + 0.6
	local push = RunService.PreSimulation:Connect(function()
		if os.clock() < pushUntil and portalState(root):GetAttribute("PortalTrips") == tripsBefore then
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -40)
		end
	end)
	task.wait(2)
	push:Disconnect()
	local function isInRoom(at: Vector3): boolean
		-- Half in an open portal is fine. The exit is in the wall at x = 100, and Travel lets a body rest up to 0.1
		-- (its REST) past a portal's plane without sending it back.
		return math.abs(at.X) < 100.2 and math.abs(at.Z) < 100 and at.Y > 3
	end
	check(
		"an occupied exit leaves both in the room",
		portalState(root):GetAttribute("PortalTrips") > tripsBefore
			and isInRoom(root.Position)
			and isInRoom(ownerRoot.Position),
		`{portalState(root):GetAttribute("PortalTrips") :: number - tripsBefore} trips, traveller at {root.Position}, owner at {ownerRoot.Position}`
	)

	owner:Kick("test")
	waitFor(function()
		return #Players:GetPlayers() == 1
	end)
	task.wait(0.5)
	local left = {}
	for _, part in container:GetChildren() do
		table.insert(left, part.Name)
	end
	local ok = #left == 2 and container:FindFirstChild(`{traveller.UserId}A`) ~= nil
	check("the owner's portals go when they leave", ok, `left: {table.concat(left, ", ")}`)
end

task.delay(TIMEOUT, function()
	StudioTestService:EndTest(`{table.concat(lines, "\n")}\nFAIL  timed out`)
end)
local ok, problem = pcall(run)
if not ok then
	table.insert(lines, `FAIL  {problem}`)
end
StudioTestService:EndTest(table.concat(lines, "\n"))
