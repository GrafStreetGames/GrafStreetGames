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
local GadgetGesture = require(script.Parent.GadgetGesture)
local KatanaPose = require(script.Parent.KatanaPose)
local Lean = require(ReplicatedStorage.Simulation.Combat.Lean)
local Motion = require(script.Parent.Motion)
local RPGPose = require(script.Parent.RPGPose)
local SpecialEffects = require(script.Parent.SpecialEffects)
local Traversal = require(ReplicatedStorage.Simulation.Traversal)
local tracks = script.Parent.Flair
local sample = require(tracks.Sample)
type Track = { { number } }
local profiles: { [string]: { draw: Track, reload: Track, magazine: Track } } = {
	Relay = require(tracks.Relay),
	Zip = require(tracks.Zip),
	Breaker = require(tracks.Breaker),
	Vesper = require(tracks.Vesper),
	Cadence = require(tracks.Cadence),
	Beacon = require(tracks.Beacon),
	Katana = require(tracks.Katana),
	RPG = require(tracks.RPG),
}
local Recoil = require(script.Parent.Recoil)
local WeaponFocus = require(script.Parent.WeaponFocus)
local WeaponMotion = require(script.Parent.WeaponMotion)
local feel = require(ReplicatedStorage.Shared.Config.WallRunEffects)
local handling = require(ReplicatedStorage.Shared.Config.Recoil)
local leanConfig = require(ReplicatedStorage.Shared.Config.Lean)
local motionConfig = require(ReplicatedStorage.Shared.Config.WeaponMotion)
local Viewmodel = {}
local tuning = Combat.Viewmodel
local OpticalDisplay = require(script.Parent.OpticalDisplay)

type Parts = { [BasePart]: CFrame }
type Rig = {
	model: Model,
	arms: Arms.Pair,
	gait: typeof(WeaponMotion.new()),
	camera: Camera,
	root: BasePart,
	name: string,
	aimPose: CFrame,
	display: TextLabel?,
	lens: { BasePart },
	drawPhase: number,
	switched: boolean,
	pitchLag: number,
	pitchRate: number,
	yawLag: number,
	yawRate: number,
	ready: number,
	guard: number,
	swingInterval: number,
	swingStart: CFrame?,
	lastPose: CFrame?,
	inspection: number,
	inspectRate: number,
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
	strafeRate: number,
	aimRate: number,
	heaveRate: number,
	speed: number,
	carryFov: number?,
	carrySensitivity: number,
	touch: number,
	slid: number,
	brushed: number,
	onRight: boolean,
	touchPose: CFrame?,
	outgoing: Model?,
	outgoingPose: CFrame,
	heave: number,
	tuck: number,
	tuckUntil: number,
	tuckSide: number,
	-- The wall being run on and how far the eye is from what stands out of it.
	wallNormal: Vector3?,
	wallReach: number,
	aim: number,
	follow: CFrame,
}

local active: Rig? = nil

function Viewmodel.aimFraction(): number
	return if active then active.aim else 0
end

-- Restore the input camera before Roblox reads last frame's rotation.
-- Otherwise every frame would add the whole climb again, even during recovery.
function Viewmodel.unwind()
	local rig = active
	if rig and rig.camera.FieldOfView == rig.lastFov then
		-- Leave lastFov intact for a scoped weapon swap.
		rig.camera.FieldOfView = rig.baseFov
	end
	if rig and rig.original then
		if rig.camera.CFrame == rig.applied then
			rig.camera.CFrame = rig.original
		end
		rig.original, rig.applied = nil, nil
	end
end

local function release(keepModel: boolean)
	Viewmodel.unwind()
	local rig = active
	if rig then
		if rig.camera.FieldOfView == rig.lastFov then
			rig.camera.FieldOfView = rig.baseFov
		end
		if UserInputService.MouseDeltaSensitivity == rig.lastSensitivity then
			UserInputService.MouseDeltaSensitivity = rig.baseSensitivity
		end
		if rig.outgoing then
			rig.outgoing:Destroy()
		end
		if not keepModel then
			rig.model:Destroy()
		end
		active = nil
	end
end

function Viewmodel.clear()
	WeaponFocus.clear()
	release(false)
end

-- Vesper's scope from the hip: a blue octagon tucked into the rear ring with one
-- lighter facet. It fades out as the eye comes up to the aimed glass.
local function hipLens(model: Model, sight: CFrame): { BasePart }
	local lens: { BasePart } = {}
	local unit = 1 / 40
	local blue, pale = Color3.fromRGB(46, 104, 150), Color3.fromRGB(130, 196, 224)
	-- Width, height, offset across and up, depth, roll and colour, in art units.
	-- Narrower strips above and below step the corners in to follow the ring.
	local pieces: { { any } } = {
		{ 16, 10, 0, 0, 3.5, 0, blue },
		{ 2.4, 9, -3.5, 0.5, 3.1, -40, pale },
	}
	for step, width in { 15.2, 14.4, 13.6 } do
		for _, side in { -1, 1 } do
			table.insert(pieces, { width, 0.4, 0, side * (4.8 + 0.4 * step), 3.5, 0, blue })
		end
	end
	for _, piece in pieces do
		local part = Instance.new("Part")
		part.Name = "HipLens"
		part.Size = Vector3.new(piece[1], piece[2], 0.2) * unit
		part.CFrame = sight
			* CFrame.new(piece[3] * unit, piece[4] * unit, -piece[5] * unit)
			* CFrame.Angles(0, 0, math.rad(piece[6]))
		part.Color = piece[7]
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		table.insert(lens, part)
	end
	return lens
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
	local display = if weapon.name == "Vesper"
		then OpticalDisplay.mount(model, sight, camera.FieldOfView, weapon.zoom)
		else nil
	-- A faint pane fills each open sight. Vesper has its own glass.
	if weapon.name ~= "Vesper" and weapon.name ~= "Katana" then
		local pane = Instance.new("Part")
		pane.Name = "SightPane"
		pane.Size = if weapon.name == "Beacon"
			then Vector3.new(0.17, 0.155, 0.004)
			else Vector3.new(0.265, 0.265, 0.004)
		pane.CFrame = sight.WorldCFrame * CFrame.new(0, 0, -0.03)
		pane.Color = Color3.fromRGB(150, 210, 225)
		pane.Material = Enum.Material.SmoothPlastic
		pane.Transparency = 0.9
		-- Slide sights ride the slide.
		if weapon.name == "Beacon" then
			pane:SetAttribute("Motion", "Action")
		end
		pane.Parent = model
	end
	local lens = if weapon.name == "Vesper" then hipLens(model, sight.WorldCFrame) else {}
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
		arms = Arms.new(model, weapon.name),
		gait = WeaponMotion.new(),
		display = display,
		lens = lens,
		drawPhase = 0,
		switched = false,
		pitchLag = 0,
		pitchRate = 0,
		yawLag = 0,
		yawRate = 0,
		ready = 0,
		guard = 0,
		swingInterval = math.huge,
		swingStart = nil,
		lastPose = nil,
		inspection = 0,
		inspectRate = 0,
		camera = camera,
		root = root,
		name = weapon.name,
		aimPose = CFrame.new(0, 0, -tuning.eyeRelief) * sight.WorldCFrame:ToObjectSpace(pivot),
		muzzle = muzzle,
		magazine = magazine,
		action = action,
		cells = cells,
		charge = -1,
		lamp = if cells[1] then cells[1].Color else Color3.new(),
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
		strafeRate = 0,
		aimRate = 0,
		heaveRate = 0,
		speed = 0,
		carryFov = nil,
		carrySensitivity = 0,
		touch = 0,
		slid = 0,
		brushed = math.huge,
		onRight = false,
		touchPose = nil,
		outgoing = nil,
		outgoingPose = CFrame.identity,
		heave = 0,
		aim = 0,
		tuck = 0,
		tuckUntil = 0,
		tuckSide = 1,
		wallNormal = nil,
		wallReach = 0,
		follow = camera:GetRenderCFrame().Rotation,
	}
end

local ease = Motion.ease

local function updateAim(rig: Rig, target: number, zoom: number, dt: number, swap: number)
	rig.aim, rig.aimRate = Motion.follow(
		rig.aim,
		rig.aimRate,
		target,
		Motion.raiseFrequency(rig.profile.raiseSpeed, handling.raiseGain, rig.profile.weight),
		dt
	)
	if math.abs(target - rig.aim) < 0.001 then
		rig.aim, rig.aimRate = target, 0
	end
	-- Follow changes from other camera systems without compounding our own zoom.
	local camera = rig.camera
	if camera.FieldOfView ~= rig.lastFov then
		rig.baseFov = camera.FieldOfView
	end
	local fov = rig.baseFov * (1 + (zoom - 1) * rig.aim)
	if rig.carryFov then
		fov += (rig.carryFov - fov) * (1 - ease(0, 0.82, swap))
		if swap >= 0.82 then
			rig.carryFov = nil
		end
	end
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
	local delta = rig.baseSensitivity * scale
	if rig.carryFov then
		delta += (rig.carrySensitivity - delta) * (1 - ease(0, 0.82, swap))
	end
	UserInputService.MouseDeltaSensitivity = delta
	rig.lastSensitivity = UserInputService.MouseDeltaSensitivity
end

-- The wall beside the runner, as far out as anything on it gets between just behind the eye and past
-- the muzzle. Comes in at once and goes back slowly.
local function beside(rig: Rig, view: CFrame, normal: Vector3, dt: number): Arms.Wall?
	local flat = view.LookVector - Vector3.yAxis * view.LookVector.Y
	local along = flat - normal * flat:Dot(normal)
	along = if along.Magnitude > 0.1 then along.Unit else normal:Cross(Vector3.yAxis)
	local exclude: { Instance } = { rig.root.Parent :: Instance, rig.camera :: Instance }
	local nearest = 3
	for _, ahead in { -0.2, 0.8, 1.8, 2.8 } do
		for _, below in { 0.2, 1.1 } do
			local from = view.Position + along * ahead - Vector3.yAxis * below
			local hit = Traversal.Surface(from, -normal * 3, exclude)
			if hit then
				nearest = math.min(nearest, hit.Distance)
			end
		end
	end
	rig.wallReach = math.min(nearest, rig.wallReach + 6 * dt)
	return { normal = normal, plane = view.Position:Dot(normal) - rig.wallReach + 0.02 }
end

-- How far the gun has to move out of the wall.
local function sunk(rig: Rig, wall: Arms.Wall): number
	local low = math.huge
	for _, part in rig.model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 1
			and part.Name ~= "Sleeve"
			and part.Name ~= "Cuff"
			and part.Parent
			and part.Parent.Name ~= "SupportHand"
			and part.Parent.Name ~= "TriggerHand"
		then
			low = math.min(low, Arms.lowest(part.CFrame, part.Size, wall.normal))
		end
	end
	return math.clamp(wall.plane - low, 0, 1.2)
end

-- Where the free hand rests on a wall to the left, palm to it.
local function wallTouch(rig: Rig, view: CFrame, normal: Vector3): CFrame?
	local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
	local along = flat - normal * flat:Dot(normal)
	if along.Magnitude < 0.3 then
		return nil
	end
	along = along.Unit
	local from = view.Position + along * feel.HandAhead - Vector3.yAxis * feel.HandBelowEye
	local hit =
		Traversal.Surface(from, -normal * feel.ContactRay, { rig.root.Parent :: Instance, rig.camera })
	if not hit then
		return nil
	end
	local turn = CFrame.lookAlong(Vector3.zero, along + Vector3.yAxis * 0.35, -Vector3.yAxis)
	return Arms.rest(rig.arms, turn, hit.Position, normal)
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
	local response = Motion.bankFrequency(rig.profile.weight, handling.bankGain)
	rig.strafe, rig.strafeRate = Motion.follow(rig.strafe, rig.strafeRate, target, response, dt)
	rig.heave, rig.heaveRate = Motion.follow(
		rig.heave,
		rig.heaveRate,
		math.clamp(-velocity.Y / handling.walkSpeed, -1, 1),
		response,
		dt
	)
	-- WeaponMotion supplies the shared stride for the gun and hands. Only add posture here.
	local speed = math.min(Vector3.new(velocity.X, 0, velocity.Z).Magnitude / handling.walkSpeed, 1)
	local ground = 1 - math.min(math.abs(velocity.Y) / 6, 1)
	rig.speed += (speed * ground - rig.speed) * blend
	-- WeaponMotion supplies the shared stride for the gun and hands.
	-- A second, faster response at the wrists takes the edge off mouse reversals.
	local frequency = tuning.turnResponse / math.sqrt(rig.profile.weight)
	rig.pitchLag, rig.pitchRate = Motion.follow(
		rig.pitchLag,
		rig.pitchRate,
		math.clamp(lag.Y, -tuning.maxTurn, tuning.maxTurn),
		frequency,
		dt
	)
	rig.yawLag, rig.yawRate = Motion.follow(
		rig.yawLag,
		rig.yawRate,
		math.clamp(lag.X, -tuning.maxTurn, tuning.maxTurn),
		frequency,
		dt
	)
	local pitch = rig.pitchLag * 0.20
	local yaw = rig.yawLag * 0.22
	local offset = CFrame.new(yaw * 0.46, handling.airTravel * rig.heave + pitch * 0.31, rig.speed * 0.032)
		* CFrame.Angles(pitch - 0.018 * rig.speed, -yaw, -math.rad(handling.strafeRoll * rig.strafe))
	return offset:Lerp(CFrame.identity, 1 - (1 - rig.aim) ^ 2)
end

-- How far the gun has to come in for the muzzle and the right elbow to stay clear of the wall
-- and what sticks out of it: 0 none, 1 all the way.
local function crowded(rig: Rig, view: CFrame, pivot: CFrame): (number, Vector3?)
	local muzzle = rig.model:GetPivot():ToObjectSpace(rig.muzzle.WorldCFrame).Position
	local exclude: { Instance } = { rig.root.Parent :: Instance, rig.camera :: Instance }
	local least = 1
	-- The face of whatever is nearest in the way.
	local face: Vector3? = nil
	for _, target in { pivot:PointToWorldSpace(muzzle), view:PointToWorldSpace(rig.arms.arm.elbow) } do
		local line = target - view.Position
		if line.Magnitude > 0.01 then
			local long = line.Magnitude + 0.2
			local hit = Traversal.Surface(view.Position, line.Unit * long, exclude)
			if hit and hit.Distance / long < least then
				least = hit.Distance / long
				face = hit.Normal
			end
		end
	end
	return math.clamp((1 - least) / 0.6, 0, 1), face
end

function Viewmodel.update(dt: number, camera: Camera, root: BasePart, weapon: Weapon, now: number): Vector3?
	local rig = active
	if not rig or rig.root ~= root or rig.name ~= weapon.name or rig.camera ~= camera then
		local previous: Model? = nil
		local carry = if rig then rig.lastFov else camera.FieldOfView
		local sensitivity = UserInputService.MouseDeltaSensitivity
		if rig and rig.root == root and rig.camera == camera then
			previous = rig.model
			previous.Name = "Holstering"
		end
		release(previous ~= nil)
		rig = equip(camera, root, weapon)
		if previous then
			if rig then
				rig.switched = true
				rig.outgoing = previous
				rig.outgoingPose = camera:GetRenderCFrame():ToObjectSpace(previous:GetPivot())
				rig.carryFov = carry
				rig.carrySensitivity = sensitivity
			else
				previous:Destroy()
			end
		end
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
		if rig.display then
			rig.display.Text = string.format("%02d / %02d", ammo, weapon.magazine)
		end
		for i, cell in rig.cells do
			cell.Material = if i <= charge then Enum.Material.Neon else Enum.Material.SmoothPlastic
			cell.Color = if i > charge
				then Color3.fromRGB(35, 49, 60)
				elseif charge == 1 then Color3.fromRGB(255, 75, 41)
				else rig.lamp
		end
	end
	local ads = weaponAttribute(root, "CombatShotADS") == true
	if weapon.name == "Katana" and shot > rig.recoil.shot then
		rig.swingInterval = now - rig.recoil.firedAt
		-- When cancelling inspection or a sprint, start at the visible pose.
		-- Buffered chains instead inherit their predecessor's angular velocity.
		rig.swingStart = if rig.swingInterval >= KatanaPose.duration then rig.lastPose else nil
	end
	local climb, stock, travelBack = Recoil.step(rig.recoil, rig.profile, shot, weapon.kick, ads, now, dt)
	local age = now - rig.recoil.firedAt
	local blade = weapon.name == "Katana"
	local guarding = blade and weaponAttribute(root, "CombatGuard") == true
	local combo = if blade then (weaponAttribute(root, "CombatCombo") :: number?) or 1 else 1
	rig.guard += math.clamp((if guarding then 1 else 0) - rig.guard, -dt / 0.14, dt / 0.085)
	local guard = ease(0, 1, rig.guard)
	local reaction, elapsed, strike = SpecialEffects.reaction(root.Parent)
	-- An impact briefly rolls the view about the sight line. Pitch and yaw
	-- stay under player control, even on the receiving end of a cut.
	local roll = 0
	if elapsed >= 0 and elapsed < 0.23 then
		local weight = if reaction == "Slash"
			then 1.8
			elseif reaction == "Parry" then 1.05
			elseif reaction == "Landed" then 0.58
			else 0
		roll = math.rad(weight)
			* (if strike == 2 then -1 else 1)
			* (1 - math.exp(-95 * elapsed))
			* (1 - ease(0.02, 0.23, elapsed))
	end
	-- Apply before CombatLook samples the camera. Subsequent rounds follow
	-- the sight and the player can pull down against sustained fire.
	local base = camera.CFrame
	local limit = math.max(0, math.rad(handling.maxPitch) - math.asin(math.clamp(base.LookVector.Y, -1, 1)))
	rig.original = base
	local amount = (weaponAttribute(root, "CombatLean") :: number?) or 0
	local aimedView = base * CFrame.Angles(math.min(math.rad(climb.X), limit), math.rad(climb.Y), 0)
	camera.CFrame = (aimedView + Lean.offset(aimedView.LookVector, amount))
		* CFrame.Angles(0, 0, roll - math.rad(leanConfig.roll) * amount)
	rig.applied = camera.CFrame
	local reloadEnd: number = (weaponAttribute(root, "CombatReloadUntil") :: number?) or 0
	local equipEnd: number = (weaponAttribute(root, "CombatEquipUntil") :: number?) or 0
	local aiming = weaponAttribute(root, "CombatADS") == true and reloadEnd <= now and equipEnd <= now
	local swap = 1 - math.clamp((equipEnd - now) / weapon.equipTime, 0, 1)
	updateAim(rig, if aiming then 1 else 0, weapon.zoom, dt, swap)

	-- Pose directly from replicated deadlines so cancellation and rollback undo the animation.
	local reload = 1 - math.clamp((reloadEnd - now) / weapon.reloadTime, 0, 1)
	local present, magOffset, reach, rack, hideRocket = CFrame.identity, CFrame.identity, 0, 0, false
	if weapon.name == "RPG" then
		present, magOffset, reach, rack, hideRocket = RPGPose.reload(reload, ammo > 0, rig.arms.mag)
	elseif weapon.name ~= "Katana" then
		present, magOffset, reach, rack =
			Motion.reload(reload, weapon.name == "Beacon", weapon.name == "Cadence", ammo == 0)
	end
	-- The recovery beat can outlast the server equip lock. Let input blend
	-- it away, and use the true firing pose immediately on a confirmed shot.
	local keys = profiles[weapon.name]
	rig.drawPhase = Motion.drawPhase(
		rig.drawPhase,
		if rig.switched then swap else nil,
		dt,
		weapon.equipTime,
		tuning.readyPhase,
		tuning.spawnDrawTime,
		age < 0.12 or reloadEnd > now or aiming or guarding
	)
	local draw = if rig.drawPhase < 1
		then sample(keys.draw, rig.drawPhase):Lerp(CFrame.identity, rig.aim)
		else CFrame.identity
	if weapon.name ~= "RPG" and reload > 0 and reload < 1 then
		present *= sample(keys.reload, reload)
		if reload > 0.333 and reload < 0.635 then
			-- Rotate the freed magazine around the glove instead of the weapon origin.
			local pin = rig.arms.mag
			magOffset *= pin * sample(keys.magazine, reload) * pin:Inverse()
		end
	end
	local view = camera:GetRenderCFrame()
	if rig.outgoing then
		local lower = ease(0, 0.39, swap)
		rig.outgoing:PivotTo(
			view
				* CFrame.new(0.06 * lower, -1.9 * lower, 0.14 * lower)
				* rig.outgoingPose
				* CFrame.Angles(-0.72 * lower, 0, 0.26 * lower)
		)
		if lower >= 1 then
			rig.outgoing:Destroy()
			rig.outgoing = nil
		end
	end
	local restPose = tuning.carry[weapon.name]
	-- Bring the left side up for inspection while held. Combat inputs always win.
	local inspect = not aiming
		and not guarding
		and swap == 1
		and rig.drawPhase == 1
		and reloadEnd <= now
		and age > (if weapon.name == "Katana" then KatanaPose.duration else 0.25)
		and not UserInputService:GetFocusedTextBox()
		and UserInputService:IsKeyDown(Enum.KeyCode.Y)
	rig.inspection, rig.inspectRate = Motion.follow(
		rig.inspection,
		rig.inspectRate,
		if inspect then 1 else 0,
		if inspect then 14 else 29,
		dt
	)
	if age < 0.12 then
		rig.inspection, rig.inspectRate = 0, 0
	end
	local showcase = CFrame.new(if weapon.name == "Beacon" then 0.29 else 0.64, -0.76, -1.85)
		* CFrame.Angles(0.16, 1.04, -0.18)
	restPose = if weapon.name == "Katana"
		then KatanaPose.pose(
			age,
			combo,
			rig.inspection,
			rig.swingInterval,
			guard,
			if reaction == "Parry" then elapsed else math.huge,
			if reaction == "Landed" and strike == combo then elapsed else math.huge
		)
		else restPose:Lerp(showcase, rig.inspection)
	local normal = root:GetAttribute("MoveRunNormal")
	local side = if typeof(normal) == "Vector3" then normal:Dot(view.RightVector) else 0
	local velocity = root.AssemblyLinearVelocity
	local mode = root:GetAttribute("MoveState")
	-- Ease back into the ready pose for hip fire, and leave the reload path unobstructed.
	rig.ready = Motion.firePriority(rig.ready, age, tuning.sprintReturn, dt)
	local priority = math.max(rig.ready, guard, if blade then 1 - ease(0.24, 0.58, age) else 0)
	local gait = WeaponMotion.step(
		rig.gait,
		motionConfig,
		dt,
		if typeof(mode) == "string" then mode else "Idle",
		Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
		velocity.Y,
		side,
		rig.aim,
		math.clamp(math.max(reach, 1 - ease(0.65, 1, rig.drawPhase), rig.inspection, priority), 0, 1),
		rig.profile.weight
	)
	-- The weapon side knocks the wall as a run starts on the right. Viewmodel only.
	local onRight = mode == "WallRun" and side < -0.5
	rig.brushed = if onRight and not rig.onRight then 0 else rig.brushed + dt
	rig.onRight = onRight
	local knock = math.sin(math.pi * math.min(rig.brushed / feel.BrushTime, 1)) * (1 - rig.aim)
	-- Clear the chest, lift the sight and pull the stock into the shoulder.
	-- The arc and its slope vanish at both endpoints, even on a reversed aim.
	local arc = (4 * rig.aim * (1 - rig.aim)) ^ 2
	local carry = WeaponMotion.carry(rig.gait, reach, priority, rig.aim, rig.profile.weight)
	local pose = CFrame.new(-feel.BrushIn * knock, 0, feel.BrushBack * knock)
		* CFrame.new(gait.x + carry.x, gait.y + carry.y, gait.z + carry.z)
		* CFrame.Angles(math.rad(carry.pitch), math.rad(carry.yaw), math.rad(carry.roll))
		* CFrame.new(0, 0.043 * arc, -0.085 * arc)
		* restPose:Lerp(rig.aimPose, rig.aim)
		* CFrame.Angles(0, 0, -0.045 * arc)
		* CFrame.Angles(
			math.rad(gait.pitch),
			math.rad(gait.yaw),
			math.rad(gait.roll + feel.BrushRoll * knock)
		)
		* motion(rig, view, dt)
	local lift = math.rad(stock.X * rig.profile.lift * (1 - rig.aim * (1 - handling.adsLift)))
	local twist = math.rad(stock.Y * rig.profile.lift)

	local pivot = view
		* pose
		* present
		* draw
		* CFrame.new(0, 0, travelBack)
		* CFrame.Angles(lift, twist, -twist)
	-- Rotate around the optic when shouldered. Preserve the rearward impulse,
	-- but keep the sight on the aim ray as the muzzle lifts.
	if rig.aim > 0 then
		local sight = rig.aimPose:Inverse() * Vector3.new(0, 0, -tuning.eyeRelief)
		local rotation = CFrame.Angles(lift, twist, -twist)
		local correction = rotation:VectorToObjectSpace(sight) - sight
		pivot *= CFrame.new(correction * rig.aim ^ 2)
	end
	if weapon.name == "Katana" then
		if rig.swingStart and age < 0.085 then
			pivot = (view * rig.swingStart):Lerp(pivot, ease(0, 0.085, age))
		end
		rig.lastPose = view:ToObjectSpace(pivot)
	end
	-- Near a run wall the gun comes back and turns off it. Shots start at the head, so they do not move.
	local near, face = crowded(rig, view, pivot)
	if mode == "WallRun" then
		rig.tuckUntil = now + 0.3
		if math.abs(side) > 0.2 then
			rig.tuckSide = math.sign(side)
		end
	elseif face and math.abs(face.Y) < 0.5 then
		-- Walking or landing into a wall or its trim needs the same care as a run.
		rig.tuckUntil = now + 0.15
		rig.wallNormal = (face * Vector3.new(1, 0, 1)).Unit
		local across = view:VectorToObjectSpace(face).X
		if math.abs(across) > 0.2 then
			rig.tuckSide = math.sign(across)
		end
	end
	local want = if now < rig.tuckUntil then near else 0
	rig.tuck += (want - rig.tuck) * (1 - math.exp(-18 * dt))
	-- tuckSide is the way out from the wall on screen: -1 when the wall is on the right.
	local pulled, out = rig.tuck, rig.tuck * (1 - rig.aim)
	if rig.tuck > 0.001 then
		pivot = view
			* CFrame.new(0.25 * out * rig.tuckSide, 0, 0.55 * pulled)
			* view:ToObjectSpace(pivot)
			* CFrame.Angles(math.rad(8) * out, -math.rad(35) * out * rig.tuckSide, 0)
	end
	rig.model:PivotTo(pivot)
	-- From the hip the scope is a dark lens; it clears as the eye comes up to it.
	local glass = rig.model:FindFirstChild("ProjectionGlass")
	if glass and glass:IsA("BasePart") then
		glass.Transparency = 0.05 + 0.81 * rig.aim
		local panel = glass:FindFirstChildOfClass("SurfaceGui")
		if panel then
			panel.Enabled = rig.aim > 0.5
		end
	end

	for _, part in rig.lens do
		part.Transparency = math.min(1, rig.aim * 2)
	end

	-- Apply offsets in grip space. Mesh axes can differ between moving pieces.
	local mag = pivot * magOffset
	for part, rest in rig.magazine do
		part.CFrame = mag * rest
		if weapon.name == "RPG" then
			part.LocalTransparencyModifier = if hideRocket then 1 else 0
		end
	end
	local latch = ease(0.31, 0.49, rig.drawPhase) - ease(0.52, 0.66, rig.drawPhase)
	local cycleTime = math.min(0.11, 60 / weapon.rpm)
	local travel = tuning.boltTravel
			* (ease(0, 0.2 * cycleTime, age) - ease(0.24 * cycleTime, cycleTime, age) + rack)
		+ tuning.actionStroke[weapon.name] * latch
	if rig.pump then
		local cycle = age * weapon.rpm / 60
		-- Catch the fore-end on draw and cycle after the magazine seats.
		local catch = ease(0.23, 0.5, rig.drawPhase) - ease(0.52, 0.73, rig.drawPhase)
		local close = if ammo == 0 then ease(0.79, 0.875, reload) - ease(0.875, 0.96, reload) else 0
		travel = tuning.pumpTravel
			* (
				0.76 * catch
				+ close
				+ (1 - reach)
					* (ease(handling.pumpStart, handling.pumpBack, cycle) - ease(
						handling.pumpReturn,
						handling.pumpEnd,
						cycle
					))
			)
	end
	local action = pivot * CFrame.new(0, 0, travel)
	for part, rest in rig.action do
		part.CFrame = action * rest
	end
	-- Nothing of the gun or the arms goes into the wall being run on.
	local wall: Arms.Wall? = nil
	if mode == "WallRun" and typeof(normal) == "Vector3" and normal.Magnitude > 0.5 then
		rig.wallNormal = normal.Unit
	end
	if now < rig.tuckUntil and rig.wallNormal then
		wall = beside(rig, view, rig.wallNormal, dt)
	else
		rig.wallNormal, rig.wallReach = nil, 0
	end
	if wall then
		local shift = wall.normal * sunk(rig, wall)
		if shift.Magnitude > 0 then
			pivot += shift
			mag += shift
			action += shift
			rig.model:PivotTo(rig.model:GetPivot() + shift)
		end
	end
	-- The hand leaves the gun only when nothing else needs it.
	local free = not aiming
		and not guarding
		and reloadEnd <= now
		and equipEnd <= now
		and rig.drawPhase >= tuning.readyPhase
		and age > (if weapon.name == "Katana" then KatanaPose.duration else feel.HandShotHold)
		and reach <= 0
	local wants = false
	if free and mode == "WallRun" and side > 0.5 and typeof(normal) == "Vector3" then
		local hand = wallTouch(rig, view, normal)
		if hand then
			-- Slides back with the wall, then reaches forward again, once per puff.
			local flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			rig.slid = (rig.slid + flat.Magnitude * dt / feel.PuffSpacing) % 1
			local back = if rig.slid < 0.8 then rig.slid / 0.8 else (1 - rig.slid) / 0.2
			rig.touchPose = CFrame.new(0, 0, feel.HandSlide * back) * view:ToObjectSpace(hand)
			wants = true
		end
	end
	local speedOfHand = if wants then feel.HandIn elseif free then feel.HandOut else feel.HandYield
	local step = dt / speedOfHand
	rig.touch += math.clamp((if wants then 1 else 0) - rig.touch, -step, step)
	Arms.update(
		rig.arms,
		view,
		pivot,
		if rig.pump then action else pivot,
		mag,
		reach,
		gait,
		math.clamp(rig.inspection, 0, 1),
		if rig.touchPose then view * rig.touchPose else nil,
		ease(0, 1, rig.touch),
		rig.drawPhase,
		if rig.tuckSide < 0 then 0.45 * out else 0,
		wall
	)
	WeaponFocus.update(camera, weapon.name, rig.aim, rig.inspection, reach, dt)
	GadgetGesture.step(root, rig.arms, view, rig.model)
	return rig.muzzle.WorldPosition
end

return Viewmodel
