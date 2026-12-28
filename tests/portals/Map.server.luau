--!strict
-- Greybox test range for the portals lane. Only in portals-test.project.json, never in the game.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Drive = require(script.Parent.Drive)

local map = Instance.new("Model")
map.Name = "PortalTestMap_greybox"
map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, marked: boolean?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	if marked then
		CollectionService:AddTag(part, "PortalWall")
	end
	part.Parent = map
end

local GREY = Color3.fromRGB(150, 155, 165)
-- Each wall has its own colour so a screenshot shows which way a portal looks.
block("Floor", Vector3.new(208, 2, 208), CFrame.new(0, -1, 0), GREY)
block("North_red", Vector3.new(200, 60, 4), CFrame.new(0, 30, -102), Color3.fromRGB(200, 80, 80), true)
block("South_blue", Vector3.new(200, 60, 4), CFrame.new(0, 30, 102), Color3.fromRGB(80, 110, 200), true)
block("East_green", Vector3.new(4, 60, 200), CFrame.new(102, 30, 0), Color3.fromRGB(80, 170, 100), true)
block("West_yellow", Vector3.new(4, 60, 200), CFrame.new(-102, 30, 0), Color3.fromRGB(210, 180, 80), true)
block("Narrow", Vector3.new(4, 20, 1), CFrame.new(-40, 10, -40), GREY, true) -- too narrow for a portal
block("Unmarked", Vector3.new(20, 20, 2), CFrame.new(40, 10, -40), GREY) -- refused once walls must be marked
block(
	"Leaning",
	Vector3.new(20, 20, 2),
	CFrame.new(40, 9, 40) * CFrame.Angles(math.rad(-10), 0, 0),
	GREY,
	true
)
block(
	"Slope",
	Vector3.new(20, 20, 2),
	CFrame.new(-40, 6, 40) * CFrame.Angles(math.rad(-45), 0, 0),
	GREY,
	true
) -- too flat
block("Ledge", Vector3.new(30, 2, 20), CFrame.new(0, 39, -90), GREY) -- high exit, above North_red's middle
for i = 0, 7 do -- landmarks for judging the view through a portal
	local angle = i * math.pi / 4
	local at = Vector3.new(math.cos(angle) * 60, 5, math.sin(angle) * 60)
	block(`Pillar{i}`, Vector3.new(4, 10, 4), CFrame.new(at), Color3.fromHSV(i / 8, 0.7, 0.9))
end

local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Neutral = true
spawn.Parent = map

map.Parent = workspace

-- Portals are made for first person. The real camera belongs to the movement lane.
local function lockFirstPerson(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end
Players.PlayerAdded:Connect(lockFirstPerson)
for _, player in Players:GetPlayers() do
	lockFirstPerson(player)
end

-- Clients can't see ServerScriptService, so copy what they need. A client script starts running once it is there.
local forClients = { KeyChecks = true, MoveChecks = true, ViewChecks = true, SeamChecks = true, Drive = true }
for _, child in script.Parent:GetChildren() do
	if forClients[child.Name] or (child:IsA("Script") and child.RunContext == Enum.RunContext.Client) then
		child:Clone().Parent = ReplicatedStorage
	end
end

-- Lets KeyChecks set up its cases from the client: put the player somewhere, or put down one of their portals.
local setup = Instance.new("RemoteFunction")
setup.Name = "PortalTestSetup"
setup.OnServerInvoke = function(player: Player, root: CFrame?, a: CFrame?, b: CFrame?)
	for slot, cframe in { A = a or false, B = b or false } :: { [string]: any } do
		local part = (workspace:FindFirstChild("Portals") :: Instance):FindFirstChild(
				`{player.UserId}{slot}`
			) :: BasePart
		if cframe then
			part.CFrame = cframe
			Drive.hold(cframe)
		end
		part:SetAttribute("Placed", cframe ~= false)
	end
	local body = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	if root then
		body.CFrame = root
		body.AssemblyLinearVelocity = Vector3.zero
	end
end
setup.Parent = ReplicatedStorage

-- Gives ViewChecks something on the player's character that comes and goes.
local prop: BasePart? = nil
local propSetup = Instance.new("RemoteFunction")
propSetup.Name = "PortalTestProp"
propSetup.OnServerInvoke = function(player: Player, action: string)
	local character = player.Character :: Model
	local tool = if prop then prop:FindFirstAncestorOfClass("Tool") else nil
	if action == "equip" and tool then
		tool.Parent = character
	elseif action == "unequip" and tool then
		tool.Parent = player:FindFirstChildOfClass("Backpack")
	elseif action == "drop" and tool then
		tool.Parent = workspace
	elseif action == "recolour" and prop then
		prop.Color = Color3.new(1, 0, 0)
		prop.Transparency = 0.5
	elseif action == "destroy" and prop then
		(tool or prop):Destroy()
		prop = nil
	elseif action == "equip" or action == "weld" then
		local part = Instance.new("Part")
		part.Name = "PortalTestProp"
		part.Size = Vector3.one
		part.CanCollide = false
		part.Massless = true
		local head = character:FindFirstChild("Head") :: BasePart
		part.CFrame = head.CFrame * CFrame.new(0, 2, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = part, head, part
		if action == "equip" then
			local newTool = Instance.new("Tool")
			newTool.RequiresHandle = false
			newTool.CanBeDropped = true
			part.Parent = newTool
			newTool.Parent = character
		else
			part.Parent = character
		end
		prop = part
	end
end
propSetup.Parent = ReplicatedStorage

-- Gives the player a speed a second from now, and returns the step. KeyChecks does the same on the client in that
-- step, so the push itself is predicted and only the portal can cause a correction.
local kickStep, kickVelocity, kicked = 0, Vector3.zero, nil :: BasePart?
RunService:BindToSimulation(function()
	if kicked and math.round(time() * 60) == kickStep then
		kicked.AssemblyLinearVelocity = kickVelocity
	end
end, Enum.StepFrequency.Hz60, 1999)
local kick = Instance.new("RemoteFunction")
kick.Name = "PortalTestKick"
kick.OnServerInvoke = function(player: Player, velocity: Vector3): number
	kicked = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	kickStep, kickVelocity = math.round(time() * 60) + 60, velocity
	return kickStep
end
kick.Parent = ReplicatedStorage

-- The server's half of Drive, for SeamChecks. Returns the step it starts in, half a second from now.
local driving: RBXScriptConnection? = nil
local drive = Instance.new("RemoteFunction")
drive.Name = "PortalTestDrive"
drive.OnServerInvoke = function(player: Player, plan: any): number
	if driving then
		driving:Disconnect()
	end
	plan.step = Drive.now() + 45
	driving = Drive.bind((player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart, plan)
	return plan.step
end
drive.Parent = ReplicatedStorage
