--!strict
local weaponAttribute = require(script.Parent.WeaponAttributes)
-- Local presentation only. Shots and their direction belong to the simulation.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
type Weapon = Combat.Weapon

local Viewmodel = {}
local tuning = Combat.Viewmodel
local hip = CFrame.new(tuning.hipX, tuning.hipY, tuning.hipZ) * CFrame.Angles(0, math.rad(tuning.hipYaw), 0)

type Parts = { [BasePart]: CFrame }
type Rig = {
	model: Model,
	camera: Camera,
	root: BasePart,
	name: string,
	aimPose: CFrame,
	muzzle: Attachment,
	magazine: Parts,
	action: Parts,
	pump: boolean,
	baseFov: number,
	lastFov: number,
	shot: number,
	firedAt: number,
	aim: number,
	stride: number,
	speed: number,
	follow: CFrame,
}

local active: Rig? = nil

function Viewmodel.clear()
	local rig = active
	if rig then
		if rig.camera.FieldOfView == rig.lastFov then
			rig.camera.FieldOfView = rig.baseFov
		end
		rig.model:Destroy()
		active = nil
	end
end

local function equip(camera: Camera, root: BasePart, weapon: Weapon): Rig?
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(weapon.name .. "_greybox")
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
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		local name = part.Name
		if name == "Magazine" or name == "Floor" then
			magazine[part] = pivot:ToObjectSpace(part.CFrame)
		elseif
			name == "Bolt"
			or name == "Pump"
			or name == "Slide"
			or name:match("^Ridge%d+$")
			or name:match("^Serration%d+$")
		then
			action[part] = pivot:ToObjectSpace(part.CFrame)
		end
	end
	model.Name = "CombatViewmodel"
	model.Parent = camera
	return {
		model = model,
		camera = camera,
		root = root,
		name = weapon.name,
		aimPose = CFrame.new(0, 0, -tuning.eyeRelief) * sight.WorldCFrame:ToObjectSpace(pivot),
		muzzle = muzzle,
		magazine = magazine,
		action = action,
		pump = model:FindFirstChild("Pump") ~= nil,
		baseFov = camera.FieldOfView,
		lastFov = camera.FieldOfView,
		shot = (weaponAttribute(root, "CombatShot") :: number?) or 0,
		firedAt = -math.huge,
		aim = 0,
		stride = 0,
		speed = 0,
		follow = camera:GetRenderCFrame().Rotation,
	}
end

local function ease(start: number, finish: number, t: number): number
	local x = math.clamp((t - start) / (finish - start), 0, 1)
	return x * x * (3 - 2 * x)
end

local function updateAim(rig: Rig, target: number, zoom: number, dt: number)
	rig.aim += (target - rig.aim) * (1 - math.exp(-tuning.aimSpeed * dt))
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
end

local function motion(rig: Rig, view: CFrame, dt: number): CFrame
	local blend = 1 - math.exp(-tuning.swaySpeed * dt)
	rig.follow = rig.follow:Lerp(view.Rotation, blend)
	local lag = view:VectorToObjectSpace(rig.follow.LookVector)
	local velocity = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	rig.speed += (math.min(speed / 16, 1) - rig.speed) * blend
	rig.stride += math.min(speed, 24) * dt * 0.65
	local bob = tuning.bob * rig.speed
	local x = math.sin(rig.stride) * bob + math.clamp(lag.X, -0.25, 0.25) * 0.22
	local y = math.cos(rig.stride * 2) * bob * 0.6 + math.clamp(lag.Y, -0.25, 0.25) * 0.15
	return CFrame.new(x, y, 0) * CFrame.Angles(y * 0.2, -x * 0.25, -x * 0.5)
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
	if shot ~= rig.shot then
		rig.firedAt = if shot > rig.shot then now else -math.huge
		rig.shot = shot
	end
	local age = now - rig.firedAt
	local kick = weapon.kick * math.exp(-tuning.recovery * age)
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
	local pose = (motion(rig, view, dt) * hip):Lerp(rig.aimPose, rig.aim)
	local pivot = view
		* pose
		* CFrame.new(-0.18 * tilt, 0.18 * tilt - draw, kick * tuning.kickTravel + 0.2 * draw)
		* CFrame.Angles(math.rad(kick) + 0.28 * tilt - 0.65 * draw, 0.24 * tilt, -0.65 * tilt + 0.4 * draw)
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
		travel = tuning.pumpTravel * (ease(0.2, 0.46, cycle) - ease(0.5, 0.78, cycle))
	end
	local action = pivot * CFrame.new(0, 0, travel)
	for part, rest in rig.action do
		part.CFrame = action * rest
	end
	return rig.muzzle.WorldPosition
end

return Viewmodel
