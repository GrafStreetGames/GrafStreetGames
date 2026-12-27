--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(script.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config.Combat)
local Health = require(script.Health)
local Range = require(script.Range_greybox)
local WeaponState = require(script.WeaponState)

local Combat = {}
type Action = { Name: string, Type: Enum.InputActionType, Keys: { Enum.KeyCode }, Scriptable: boolean? }
local actions: { Action } = {}
local function button(name: string, ...: Enum.KeyCode)
	table.insert(actions, { Name = name, Type = Enum.InputActionType.Bool, Keys = { ... } })
end

button("CombatShoot", Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2)
button("CombatZoom", Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2)
button("CombatReload", Enum.KeyCode.R, Enum.KeyCode.ButtonX)
button("CombatNext", Enum.KeyCode.ButtonY)
for index, key in
	{
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
	}
do
	button("CombatSlot" .. index, key)
end
table.insert(
	actions,
	{ Name = "CombatLook", Type = Enum.InputActionType.Direction3D, Keys = {}, Scriptable = true }
)
Combat.Actions = actions

local function read(context: Instance, name: string): any
	local action = context:FindFirstChild(name)
	return if action and action:IsA("InputAction") then action:GetState() else nil
end

local function selectedSlot(context: Instance): number
	for index = 1, #Config.Weapons do
		if read(context, "CombatSlot" .. index) == true then
			return index
		end
	end
	return 0
end

local function aim(context: Instance): Vector3?
	local value = read(context, "CombatLook")
	if typeof(value) == "Vector3" and value.Magnitude > 0.98 and value.Magnitude < 1.02 then
		return value.Unit
	end
	return nil
end

function Combat.SimulatePlayer(
	player: Player,
	humanoid: Humanoid,
	root: BasePart,
	context: Instance,
	dt: number
)
	local now = time()
	local character = player.Character
	if not character or humanoid.Health <= 0 or not Health.step(root, now, dt) then
		return
	end
	if root:GetAttribute("CombatWeapon") == nil then
		root:SetAttribute("CombatWeapon", Config.StarterIndex)
	end
	local direction = aim(context)
	local fired, shotADS = WeaponState.step(root, Config.Weapons, {
		fire = direction ~= nil and read(context, "CombatShoot") == true,
		ads = read(context, "CombatZoom") == true,
		reload = read(context, "CombatReload") == true,
		slot = selectedSlot(context),
		nextWeapon = read(context, "CombatNext") == true,
	}, now)
	if not fired then
		return
	end
	-- An in-progress burst may finish after the camera binding disappears.
	local previous = root:GetAttribute("CombatShotDirection")
	local ray = direction or (if typeof(previous) == "Vector3" then previous else root.CFrame.LookVector)
	root:SetAttribute("CombatShotDirection", ray)
	if not RunService:IsServer() then
		return
	end
	local head = character:FindFirstChild("Head")
	if
		not head
		or not head:IsA("BasePart")
		or (head.Position - root.Position).Magnitude > Config.MaxDistanceFromHead
	then
		return
	end
	local weapon = Config.Weapons[root:GetAttribute("CombatWeapon") :: number]
	local endpoint, hits = Ballistics.fire(
		character,
		head.Position,
		ray,
		weapon,
		shotADS,
		root:GetAttribute("CombatShot") :: number
	)
	root:SetAttribute("CombatEndpoint", endpoint)
	Health.resolve(player, root, hits, now)
end

function Combat.Simulate(_dt: number)
	if RunService:IsServer() and RunService:IsStudio() then
		Range.Simulate(time())
	end
end

function Combat.Start()
	if RunService:IsServer() then
		Players.RespawnTime = Config.RespawnTime
		RunService.PostSimulation:Connect(Health.mirror)
		if RunService:IsStudio() then
			Range.Start()
		end
	end
end

return Combat
