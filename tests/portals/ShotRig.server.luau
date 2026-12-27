--!strict
-- The server's half of ShotChecks: targets to hit, every gun in hand, and what the server made of each shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local ShotLog = require(script.Parent.ShotChecks.ShotLog)

script.Parent.ShotChecks:Clone().Parent = ReplicatedStorage
require(ReplicatedStorage.Shared.Config.Loadout).AllWeapons = true

-- The scripts can hold the trigger without a mouse: the same actions, one more binding.
local function join(player: Player)
	local context = player:WaitForChild("GameplayContext")
	for _, name in { "CombatShoot", "CombatZoom", "CombatReload", "CombatNext" } do
		local binding = Instance.new("InputBinding")
		binding.Name = "Test"
		binding.Type = Enum.InputBindingType.Scriptable
		binding.Parent = context:WaitForChild(name)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

local folder = Instance.new("Folder")
folder.Name = "ShotTargets"
folder.Parent = workspace

-- Anchored, with a body only, 2 wide, 4 high and 1 deep.
local function target(name: string, at: CFrame)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("CombatTarget", true)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.CanCollide = false
	root.Size = Vector3.new(2, 4, 1)
	root.CFrame = at
	root:SetAttribute("CombatHealth", 100)
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	model.Parent = folder
end

local function wall(name: string, at: CFrame, size: Vector3)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = at
	part.Parent = folder
end

local logs: { [Player]: ShotLog.Log } = {}
local rig = Instance.new("RemoteFunction")
rig.Name = "ShotRig"
rig.OnServerInvoke = function(player: Player, action: string, extra: any): any
	local character = player.Character :: Model
	if action == "stage" then
		folder:ClearAllChildren()
		for name, at in extra.targets or {} do
			target(name, at)
		end
		for name, at in extra.walls or {} do
			wall(name, at, Vector3.new(20, 20, 2))
		end
		if logs[player] then
			logs[player].stop()
		end
		logs[player] = ShotLog.start(character)
		return nil
	end
	local health: { [string]: number } = {}
	for _, model in folder:GetChildren() do
		if model:IsA("Model") then
			health[model.Name] = (model.PrimaryPart :: BasePart):GetAttribute("CombatHealth") :: number
		end
	end
	return { health = health, shots = logs[player].shots }
end
rig.Parent = ReplicatedStorage

if StudioTestService:GetTestArgs() ~= "shots" then
	return
end

-- Two players shoot each other through one pair. From Studio's command bar, in Edit mode:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "shots"))
local lines: { string } = {}
local function check(name: string, ok: boolean, detail: string)
	table.insert(lines, `{if ok then "pass" else "FAIL"}  {name}: {detail}`)
end
local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function duel()
	local deadline = os.clock() + 40
	local players: { Player } = {}
	while os.clock() < deadline do
		players = Players:GetPlayers()
		if #players == 2 and rootOf(players[1]) and rootOf(players[2]) then
			break
		end
		task.wait()
	end
	check("two players join", #players == 2, `{#players} here`)
	local report = Instance.new("RemoteEvent")
	report.Name = "ShotReport"
	report.Parent = ReplicatedStorage
	local entry = CFrame.lookAlong(Vector3.new(30, 4.52, -100), Vector3.zAxis)
	local exit = CFrame.lookAlong(Vector3.new(100, 4.52, 30), -Vector3.xAxis)
	local container = workspace:WaitForChild("Portals")
	task.wait(12) -- fresh test clients run far ahead of the server at first, and lose what it writes then
	for slot, cframe in { A = entry, B = exit } do
		local part = container:FindFirstChild(`{players[1].UserId}{slot}`) :: BasePart
		part.CFrame = cframe
		part:SetAttribute("Placed", true)
	end
	-- One in front of each opening, looking in. They only see each other through the portals.
	local places = {
		CFrame.lookAlong(Vector3.new(30, 3.43, -85), -Vector3.zAxis),
		CFrame.lookAlong(Vector3.new(85, 3.43, 30), Vector3.xAxis),
	}
	for index, player in players do
		local root = rootOf(player) :: BasePart
		root.CFrame = places[index]
	end
	-- A round without a shooter, so both screens show the scene before the first shot.
	local ready = 0
	local settled = report.OnServerEvent:Connect(function()
		ready += 1
	end)
	report:FireAllClients(nil, players[2], entry, exit)
	local latest = os.clock() + 20
	while ready < 2 and os.clock() < latest do
		task.wait()
	end
	settled:Disconnect()
	for index, shooter in players do
		local victim = players[3 - index]
		local root, body = rootOf(shooter) :: BasePart, rootOf(victim) :: BasePart
		local ends = if index == 1 then { entry, exit } else { exit, entry }
		-- Still, then strafing across the opening.
		for _, way in { "still", "strafing" } do
			body:SetAttribute("CombatHealth", 100)
			body.CFrame = places[3 - index]
			task.wait(0.5)
			local humanoid = (shooter.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
			local before = (humanoid:GetAttribute("CombatHitCount") :: number?) or 0
			local side = places[3 - index].RightVector
			local began = os.clock()
			local moving = RunService.PreSimulation:Connect(function()
				if way == "strafing" then
					local wave = if (os.clock() - began) % 0.6 < 0.3 then 1 else -1
					body.AssemblyLinearVelocity = side * wave * 14
				end
			end)
			local answer: string?, watched: string? = nil, nil
			local heard = report.OnServerEvent:Connect(function(from: Player, text: string)
				if from == shooter then
					answer = text
				else
					watched = text
				end
			end)
			local log = ShotLog.start(shooter.Character :: Model)
			report:FireAllClients(shooter, victim, ends[1], ends[2])
			local limit = os.clock() + 20
			while not (answer and watched) and os.clock() < limit do
				task.wait()
			end
			task.wait(0.3)
			moving:Disconnect()
			heard:Disconnect()
			local hits = ((humanoid:GetAttribute("CombatHitCount") :: number?) or 0) - before
			local hurt = (victim.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
			local from = hurt:GetAttribute("CombatHurtDirection") :: Vector3?
			log.stop()
			local shot = log.shots[#log.shots]
			local last = if shot then `last from {shot.origin} along {shot.direction}` else "no shots here"
			local seen = `shooter {answer}; other {watched}`
			check(
				`player {index} shoots the other through the portals, {way}`,
				hits >= 3
					and from ~= nil
					and from:Dot(ends[2].LookVector) < -0.9
					and not seen:find("bad")
					and not seen:find("nil"),
				`{hits} hits, hurt from {from}, ping {math.round(shooter:GetNetworkPing() * 1000)} ms, {seen}, {#log.shots} on the server, {last}, at {root.Position} and {body.Position}`
			)
		end
	end
end

task.delay(110, function()
	StudioTestService:EndTest(`{table.concat(lines, "\n")}\nFAIL  timed out`)
end)
local ok, problem = pcall(duel)
if not ok then
	table.insert(lines, `FAIL  {problem}`)
end
StudioTestService:EndTest(table.concat(lines, "\n"))
