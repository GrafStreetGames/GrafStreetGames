--!strict
local weaponAttribute = require(script.Parent.WeaponAttributes)
-- Local presentation only. Shots and their direction belong to the simulation.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
type Weapon = Combat.Weapon

local Sculta = require(script.Parent.Sculta)
for _, weapon in Combat.Weapons do
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name)
	if template and template:IsA("Model") then
		Sculta.prepare(template)
	end
end
local Arms = require(script.Parent.Arms)
local Lean = require(ReplicatedStorage.Simulation.Combat.Lean)
local Recoil = require(script.Parent.Recoil)
local WeaponMotion = require(script.Parent.WeaponMotion)
local handling = require(ReplicatedStorage.Shared.Config.Recoil)
local leanConfig = require(ReplicatedStorage.Shared.Config.Lean)
local motionConfig = require(ReplicatedStorage.Shared.Config.WeaponMotion)
local Viewmodel = {}
local tuning = Combat.Viewmodel
local hip = CFrame.new(tuning.hipX, tuning.hipY, tuning.hipZ)
	* CFrame.Angles(math.rad(tuning.hipPitch), math.rad(tuning.hipYaw), 0)

type Parts = { [BasePart]: CFrame }
type Rig = {
	model: Model,
	arms: Arms.Pair,
	gait: typeof(WeaponMotion.new()),
	camera: Camera,
	root: BasePart,
	name: string,
	aimPose: CFrame,
	muzzle: Attachment,
	magazine: Parts,
	action: Parts,
	cells: { BasePart },
	charge: number,
	lamp: Color3,
	pump: boolean,
	baseFov: number,
	lastFov: number,
	baseSensitivity: number,
	lastSensitivity: number,
	recoil: Recoil.State,
	profile: handling.Profile,
	original: CFrame?,
	applied: CFrame?,
	strafe: number,
	heave: number,
	aim: number,
	follow: CFrame,
}

local active: Rig? = nil

-- Restore the input camera before Roblox reads last frame's rotation.
-- Otherwise every frame would add the whole climb again, even during recovery.
function Viewmodel.unwind()
	local rig = active
	if rig and rig.camera.FieldOfView == rig.lastFov then
		rig.camera.FieldOfView = rig.baseFov
		rig.lastFov = rig.camera.FieldOfView
	end
	if rig and rig.original then
		if rig.camera.CFrame == rig.applied then
			rig.camera.CFrame = rig.original
		end
		rig.original, rig.applied = nil, nil
	end
end

function Viewmodel.clear()
	Viewmodel.unwind()
	local rig = active
	if rig then
		if rig.camera.FieldOfView == rig.lastFov then
			rig.camera.FieldOfView = rig.baseFov
		end
		if UserInputService.MouseDeltaSensitivity == rig.lastSensitivity then
			UserInputService.MouseDeltaSensitivity = rig.baseSensitivity
		end
		rig.model:Destroy()
		active = nil
	end
end

local function equip(camera: Camera, root: BasePart, weapon: Weapon): Rig?
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name)
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	local pivot = model:GetPivot()
	local grip = model.PrimaryPart
	local sight = grip and grip:FindFirstChild("Sight")
	local muzzle = grip and grip:FindFirstChild("Muzzle")
	if not sight or not sight:IsA("Attachment") or not muzzle or not muzzle:IsA("Attachment") then
		model:Destroy()
		return nil
	end
	local magazine: Parts = {}
	local action: Parts = {}
	local cells: { BasePart } = {}
	local pump = model:FindFirstChild("Pump") ~= nil
	Sculta.attach(template, model, function()
		-- If the initial equip preceded mesh creation, retain the current aim and recoil.
		for _, group in { magazine, action } do
			for part in group do
				if not part.Parent then
					group[part] = nil
				end
			end
		end
		for _, part in model:GetChildren() do
			if part:IsA("MeshPart") then
				local motion = part:GetAttribute("Motion")
				local rest = model:GetPivot():ToObjectSpace(part.CFrame)
				if motion == "Magazine" then
					magazine[part] = rest
				elseif motion == "Action" then
					action[part] = rest
				end
			end
		end
	end)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		local motion = part:GetAttribute("Motion")
		local index = tonumber(part.Name:match("^Cell(%d)$") or "")
		if index then
			cells[index] = part
		elseif motion == "Magazine" then
			magazine[part] = pivot:ToObjectSpace(part.CFrame)
		elseif motion == "Action" then
			action[part] = pivot:ToObjectSpace(part.CFrame)
		end
	end
	model.Name = "CombatViewmodel"
	model.Parent = camera
	return {
		model = model,
		arms = Arms.new(model),
		gait = WeaponMotion.new(),
		camera = camera,
		root = root,
		name = weapon.name,
		aimPose = CFrame.new(0, 0, -tuning.eyeRelief) * sight.WorldCFrame:ToObjectSpace(pivot),
		muzzle = muzzle,
		magazine = magazine,
		action = action,
		cells = cells,
		charge = -1,
		lamp = cells[1].Color,
		pump = pump,
		baseFov = camera.FieldOfView,
		lastFov = camera.FieldOfView,
		baseSensitivity = UserInputService.MouseDeltaSensitivity,
		lastSensitivity = UserInputService.MouseDeltaSensitivity,
		recoil = Recoil.new((weaponAttribute(root, "CombatShot") :: number?) or 0),
		profile = handling.profiles[weapon.name],
		original = nil,
		applied = nil,
		strafe = 0,
		heave = 0,
		aim = 0,
		follow = camera:GetRenderCFrame().Rotation,
	}
end

local function ease(start: number, finish: number, t: number): number
	local x = math.clamp((t - start) / (finish - start), 0, 1)
	return x * x * (3 - 2 * x)
end

local function updateAim(rig: Rig, target: number, zoom: number, dt: number)
	rig.aim += (target - rig.aim) * (1 - math.exp(-rig.profile.raiseSpeed * dt))
	if math.abs(target - rig.aim) < 0.001 then
		rig.aim = target
	end
	-- Follow changes from other camera systems without compounding our own zoom.
	local camera = rig.camera
	if camera.FieldOfView ~= rig.lastFov then
		rig.baseFov = camera.FieldOfView
	end
	local fov = rig.baseFov * (1 + (zoom - 1) * rig.aim)
	if camera.FieldOfView ~= fov then
		camera.FieldOfView = fov
	end
	rig.lastFov = camera.FieldOfView

	-- Preserve the client multiplier and slow down further for high magnification.
	local sensitivity = Combat.MouseSensitivity
	if UserInputService.MouseDeltaSensitivity ~= rig.lastSensitivity then
		rig.baseSensitivity = UserInputService.MouseDeltaSensitivity
	end
	local aimed = sensitivity.aimed * math.min(1, zoom / sensitivity.referenceZoom)
	local scale = sensitivity.hip + (aimed - sensitivity.hip) * rig.aim
	UserInputService.MouseDeltaSensitivity = rig.baseSensitivity * scale
	rig.lastSensitivity = UserInputService.MouseDeltaSensitivity
end

local function motion(rig: Rig, view: CFrame, dt: number): CFrame
	local blend = 1 - math.exp(-tuning.swaySpeed * dt / rig.profile.weight)
	rig.follow = rig.follow:Lerp(view.Rotation, blend)
	local lag = view:VectorToObjectSpace(rig.follow.LookVector)
	local velocity = rig.root.AssemblyLinearVelocity
	-- Roll around the grip. A steady strafe has one attitude, independent of
	-- stride phase, and vertical movement cannot introduce a lateral tilt.
	local lateral = Vector3.new(velocity.X, 0, velocity.Z):Dot(view.RightVector)
	local target = math.clamp(lateral / handling.walkSpeed, -1, 1)
	rig.strafe += (target - rig.strafe) * blend
	rig.heave += (math.clamp(-velocity.Y / handling.walkSpeed, -1, 1) - rig.heave) * blend
	local pitch = math.clamp(lag.Y, -0.25, 0.25) * 0.15
	local yaw = math.clamp(lag.X, -0.25, 0.25) * 0.22
	local offset = CFrame.new(0, handling.airTravel * rig.heave, 0)
		* CFrame.Angles(pitch, -yaw, -math.rad(handling.strafeRoll * rig.strafe))
	return offset:Lerp(CFrame.identity, rig.aim * (1 - handling.adsSway))
end

function Viewmodel.update(dt: number, camera: Camera, root: BasePart, weapon: Weapon, now: number): Vector3?
	local rig = active
	if not rig or rig.root ~= root or rig.name ~= weapon.name or rig.camera ~= camera then
		Viewmodel.clear()
		rig = equip(camera, root, weapon)
		active = rig
	end
	if not rig then
		return nil
	end

	local shot: number = (weaponAttribute(root, "CombatShot") :: number?) or 0
	local ammo = (weaponAttribute(root, "CombatAmmo") :: number?) or weapon.magazine
	local charge = math.ceil(#rig.cells * ammo / weapon.magazine)
	if charge ~= rig.charge then
		rig.charge = charge
		for i, cell in rig.cells do
			cell.Material = if i <= charge then Enum.Material.Neon else Enum.Material.SmoothPlastic
			cell.Color = if i > charge
				then Color3.fromRGB(35, 49, 60)
				elseif charge == 1 then Color3.fromRGB(255, 75, 41)
				else rig.lamp
		end
	end
	local ads = weaponAttribute(root, "CombatShotADS") == true
	local climb, stock = Recoil.step(rig.recoil, rig.profile, shot, weapon.kick, ads, now, dt)
	local age = now - rig.recoil.firedAt
	-- Apply before CombatLook samples the camera. Subsequent rounds follow
	-- the sight and the player can pull down against sustained fire.
	local base = camera.CFrame
	local limit = math.max(0, math.rad(handling.maxPitch) - math.asin(math.clamp(base.LookVector.Y, -1, 1)))
	rig.original = base
	local amount = (weaponAttribute(root, "CombatLean") :: number?) or 0
	local aimedView = base * CFrame.Angles(math.min(math.rad(climb.X), limit), math.rad(climb.Y), 0)
	camera.CFrame = (aimedView + Lean.offset(aimedView.LookVector, amount))
		* CFrame.Angles(0, 0, -math.rad(leanConfig.roll) * amount)
	rig.applied = camera.CFrame
	local reloadEnd: number = (weaponAttribute(root, "CombatReloadUntil") :: number?) or 0
	local equipEnd: number = (weaponAttribute(root, "CombatEquipUntil") :: number?) or 0
	local aiming = weaponAttribute(root, "CombatADS") and reloadEnd <= now and equipEnd <= now
	updateAim(rig, if aiming then 1 else 0, weapon.zoom, dt)

	-- Pose directly from replicated deadlines so cancellation and rollback undo the animation.
	local reload = 1 - math.clamp((reloadEnd - now) / weapon.reloadTime, 0, 1)
	local tilt = ease(0, 0.2, reload) - ease(0.76, 1, reload)
	local drop = ease(0.14, 0.4, reload) - ease(0.49, 0.74, reload)
	local draw = ease(0, 1, (equipEnd - now) / weapon.equipTime)
	local view = camera:GetRenderCFrame()
	local restPose = if weapon.name == "Beacon" then tuning.sidearmPose else hip
	local normal = root:GetAttribute("MoveRunNormal")
	local side = if typeof(normal) == "Vector3" then normal:Dot(view.RightVector) else 0
	local velocity = root.AssemblyLinearVelocity
	local mode = root:GetAttribute("MoveState")
	-- Ease back into the ready pose for hip fire, and leave the reload path unobstructed.
	local firing = 1 - ease(0.07, 0.24, age)
	local gait = WeaponMotion.step(
		rig.gait,
		motionConfig,
		dt,
		if typeof(mode) == "string" then mode else "Idle",
		Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
		velocity.Y,
		side,
		rig.aim,
		math.max(tilt, draw, 0.75 * firing),
		rig.profile.weight
	)
	local pose = CFrame.new(gait.x, gait.y, gait.z)
		* restPose:Lerp(rig.aimPose, rig.aim)
		* CFrame.Angles(math.rad(gait.pitch), math.rad(gait.yaw), math.rad(gait.roll))
		* motion(rig, view, dt)
	local lift = math.rad(stock.X * rig.profile.lift * (1 - rig.aim * (1 - handling.adsLift)))
	local twist = math.rad(stock.Y * rig.profile.lift)
	local travelBack = stock.X * tuning.kickTravel
	local pivot = view
		* pose
		* CFrame.new(-0.18 * tilt, 0.18 * tilt - draw, travelBack + 0.2 * draw)
		* CFrame.Angles(
			lift + 0.28 * tilt - 0.65 * draw,
			twist + 0.24 * tilt,
			-twist - 0.65 * tilt + 0.4 * draw
		)
	rig.model:PivotTo(pivot)

	-- Apply offsets in grip space. Mesh axes can differ between moving pieces.
	local mag = pivot
		* CFrame.new(-0.14 * drop, -1.05 * drop, 0.16 * drop)
		* CFrame.Angles(-0.25 * drop, 0, 0)
	for part, rest in rig.magazine do
		part.CFrame = mag * rest
	end
	local travel = tuning.boltTravel * (1 - ease(0, math.min(0.11, 60 / weapon.rpm), age))
	if rig.pump then
		local cycle = age * weapon.rpm / 60
		travel = tuning.pumpTravel
			* (
				ease(handling.pumpStart, handling.pumpBack, cycle)
				- ease(handling.pumpReturn, handling.pumpEnd, cycle)
			)
	end
	local action = pivot * CFrame.new(0, 0, travel)
	for part, rest in rig.action do
		part.CFrame = action * rest
	end
	local reach = ease(0.02, 0.20, reload) - ease(0.71, 0.92, reload)
	Arms.update(rig.arms, view, pivot, if rig.pump then action else pivot, mag, reach, gait)
	return rig.muzzle.WorldPosition
end

return Viewmodel
