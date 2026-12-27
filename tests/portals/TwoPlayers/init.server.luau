--!strict
-- Two-player check: one player goes through the other's portals, then the owner leaves. Does nothing in a normal
-- playtest. From Studio's command bar, in Edit mode:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "portals"))

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")

if StudioTestService:GetTestArgs() ~= "portals" then
	return
end

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Drive = require(script.Parent.Drive)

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
	report.OnServerEvent:Connect(function(_, text: string)
		fromClient = text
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
	root.CFrame = CFrame.lookAlong(Vector3.new(30, 3.43, -93), -Vector3.zAxis)
	task.wait(1)

	local client = script.Traveller:Clone()
	client:SetAttribute("UserId", traveller.UserId)
	client.Parent = ReplicatedStorage
	waitFor(function()
		return fromClient
	end)
	local trips = root:GetAttribute("PortalTrips")
	check("the other player goes through", trips == 1, `{trips} trips, now at {root.Position}`)
	check(
		"their client predicted it",
		fromClient ~= nil and fromClient:find("^ok") ~= nil,
		fromClient or "no answer"
	)
	local ownerRoot = rootOf(owner) :: BasePart
	check("the owner stays put", ownerRoot:GetAttribute("PortalTrips") == 0, `at {ownerRoot.Position}`)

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
