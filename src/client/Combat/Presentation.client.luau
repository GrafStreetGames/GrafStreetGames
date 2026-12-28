--!strict
local weaponAttribute = require(script.Parent.WeaponAttributes)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Combat)
local Effects = require(script.Parent.Effects)
local Hud = require(script.Parent.Hud)
local SoloView = require(script.Parent.Parent.SoloView)
local ViewClock = require(script.Parent.ViewClock)
local Viewmodel = require(script.Parent.Viewmodel)

local player = Players.LocalPlayer
local previousRoot: BasePart? = nil
local previousCameraMode = player.CameraMode
local previousIcon = UserInputService.MouseIconEnabled

-- Roblox's reset button kills only this screen's copy of the body: the server never hears of it, and the gun
-- and HUD go away. Off. The call fails until the core scripts are up.
task.spawn(function()
	for _ = 1, 30 do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) then
			return
		end
		task.wait(1)
	end
	warn("Could not turn off the reset button")
end)

local function clear()
	if previousRoot then
		Hud.clear()
		Viewmodel.clear()
		Effects.clear()
		previousRoot = nil
		player.CameraMode = previousCameraMode
		UserInputService.MouseIconEnabled = previousIcon
	end
end

local function render(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not camera or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		clear()
		if camera then
			Effects.update(nil, nil, nil, dt)
		end
		return
	end
	-- Draw nothing until the server has said what this character carries.
	local slot = weaponAttribute(root, "CombatWeapon")
	if type(slot) ~= "number" then
		clear()
		return
	end
	local weapon = Config.Weapons[slot]
	if root ~= previousRoot then
		clear()
		previousRoot = root
		previousCameraMode = player.CameraMode
		previousIcon = UserInputService.MouseIconEnabled
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		UserInputService.MouseIconEnabled = false
	end
	local now = time()
	local muzzle: Vector3? = nil
	if SoloView.active() then
		Viewmodel.clear()
	else
		muzzle = Viewmodel.update(dt, camera, root, weapon, now)
	end
	local context = player:FindFirstChild("GameplayContext")
	local look = context and context:FindFirstChild("CombatLook")
	local source = look and look:FindFirstChild("Source")
	if source and source:IsA("InputBinding") then
		source:Fire(camera.CFrame.LookVector)
	end
	Hud.update(dt, camera, root, weapon, now)
	Effects.update(root, weapon, muzzle, dt)
	-- After the others are drawn, so the moment reported is the one this frame shows.
	if context then
		ViewClock(context, dt)
	end
end

-- Unwind recoil before wall bank, then apply zoom and recoil after movement.
RunService:BindToRenderStep("CombatRecoilReset", Enum.RenderPriority.Camera.Value - 2, Viewmodel.unwind)
RunService:BindToRenderStep("CombatPresentation", Enum.RenderPriority.Camera.Value + 2, render)
script.Destroying:Connect(function()
	RunService:UnbindFromRenderStep("CombatRecoilReset")
	RunService:UnbindFromRenderStep("CombatPresentation")
	clear()
end)
