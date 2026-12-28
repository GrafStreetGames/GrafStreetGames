--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Accuracy = require(ReplicatedStorage.Shared.Config.Accuracy)
local Ballistics = require(script.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config.Combat)
local Gadgets = require(script.Gadgets)
local Health = require(script.Health)
local HitRewind = require(ReplicatedStorage.Shared.Config.HitRewind)
local Lean = require(script.Lean)
local Loadout = require(script.Loadout)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalShots = require(ReplicatedStorage.Shared.PortalShots)
local Range = require(script.Range_greybox)
local Rewind = require(script.Rewind)
local RewindMath = require(ReplicatedStorage.Shared.RewindMath)
local SpecialHits = require(script.SpecialHits)
local Specials = require(ReplicatedStorage.Shared.Config.Specials)
local StructureHits = require(script.StructureHits)
local Traversal = require(script.Parent.Traversal)
local WeaponState = require(script.WeaponState)
local portalState = require(ReplicatedStorage.Shared.PortalState)

local bloomTuning = Config.Bloom
local SLOT_COUNT = #Config.Weapons
local GAMEPLAY_CONTEXT_PRIORITY = 3000

local Combat = {}
type Action = { Name: string, Type: Enum.InputActionType, Keys: { Enum.KeyCode }, Scriptable: boolean? }
type Weapon = Config.Weapon
type ActiveShot = {
	attacker: Player,
	character: Model,
	root: BasePart,
	weapon: Weapon,
	shotId: number,
	projectiles: { Ballistics.Projectile },
	parried: { [BasePart]: boolean }?,
}

local actions: { Action } = {}
local function button(name: string, ...: Enum.KeyCode)
	table.insert(actions, { Name = name, Type = Enum.InputActionType.Bool, Keys = { ... } })
end

button("CombatShoot", Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2)
button("CombatZoom", Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2)
button("CombatLeanLeft", Enum.KeyCode.Q)
button("CombatLeanRight", Enum.KeyCode.E)
button("CombatReload", Enum.KeyCode.R, Enum.KeyCode.ButtonX)
button("CombatNext", Enum.KeyCode.ButtonY, Enum.KeyCode.V)
local slotKeys: { { Enum.KeyCode } } = {
	{ Enum.KeyCode.One, Enum.KeyCode.KeypadOne },
	{ Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo },
	{ Enum.KeyCode.Three, Enum.KeyCode.KeypadThree },
	{ Enum.KeyCode.Four, Enum.KeyCode.KeypadFour },
	{ Enum.KeyCode.Five, Enum.KeyCode.KeypadFive },
	{ Enum.KeyCode.Six, Enum.KeyCode.KeypadSix },
	{ Enum.KeyCode.Seven, Enum.KeyCode.KeypadSeven },
	{ Enum.KeyCode.Eight, Enum.KeyCode.KeypadEight },
}
button("CombatGadget", Enum.KeyCode.C, Enum.KeyCode.DPadUp)
-- Set by the loadout menu. Sinking keys does not release one already held, so
-- the step ignores the weapon controls while this is true.
table.insert(
	actions,
	{ Name = "CombatMenuOpen", Type = Enum.InputActionType.Bool, Keys = {}, Scriptable = true }
)
for index, keys in slotKeys do
	button("CombatSlot" .. index, keys[1], keys[2])
end
table.insert(
	actions,
	{ Name = "CombatLook", Type = Enum.InputActionType.Direction3D, Keys = {}, Scriptable = true }
)

local function installInputs(player: Player)
	local existing = player:FindFirstChild("GameplayContext")
	local context: InputContext
	if existing and existing:IsA("InputContext") then
		context = existing
	else
		context = Instance.new("InputContext")
		context.Name = "GameplayContext"
		context.Enabled = true
	end
	if context.Priority < GAMEPLAY_CONTEXT_PRIORITY then
		context.Priority = GAMEPLAY_CONTEXT_PRIORITY
	end
	context.Sink = true
	for _, spec in actions do
		if context:FindFirstChild(spec.Name) then
			continue
		end
		local action = Instance.new("InputAction")
		action.Name = spec.Name
		action.Type = spec.Type
		for _, key in spec.Keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		if spec.Scriptable then
			local binding = Instance.new("InputBinding")
			binding.Name = "Source"
			binding.Type = Enum.InputBindingType.Scriptable
			binding.Parent = action
		end
		action.Parent = context
	end
	context.Parent = player
end

if HitRewind.Enabled then
	-- The server time the client is looking at, for hit judging.
	table.insert(
		actions,
		{ Name = "CombatView", Type = Enum.InputActionType.Direction1D, Keys = {}, Scriptable = true }
	)
end

-- Server only, and nil with rewind off. Its "Time" tells clients how old their newest server state is.
local clock: Folder? = nil

local activeShots: { ActiveShot } = {}
-- Keep a launch frame even at point-blank range. Newly fired shots first
-- advance on the next simulation tick, after the world has had time to move.
local pendingShots: { ActiveShot } = {}

local function read(context: Instance, name: string): any
	local action = context:FindFirstChild(name)
	return if action and action:IsA("InputAction") then action:GetState() else nil
end

local function selectedSlotMask(context: Instance): number
	local mask = 0
	for index = 1, SLOT_COUNT do
		if read(context, "CombatSlot" .. index) == true then
			mask = bit32.bor(mask, bit32.lshift(1, index - 1))
		end
	end
	return mask
end

local function aim(context: Instance): Vector3?
	local value = read(context, "CombatLook")
	if typeof(value) == "Vector3" and value.Magnitude > 0.98 and value.Magnitude < 1.02 then
		return value.Unit
	end
	return nil
end

-- Rounded, so a still camera sends nothing and a moving one little.
local function coarse(direction: Vector3): Vector3
	local step = math.rad(Config.AimStep)
	local yaw = math.round(math.atan2(-direction.X, -direction.Z) / step) * step
	local pitch = math.round(math.asin(math.clamp(direction.Y, -1, 1)) / step) * step
	return CFrame.fromOrientation(pitch, yaw, 0).LookVector
end

-- The aim, turned along with the body while the camera has yet to follow it through a portal.
-- The last aim is only remembered where a trip can use it, so it isn't written on every step for everyone.
local function throughAim(humanoid: Humanoid, root: BasePart, look: Vector3, placed: { any }): Vector3
	local state = portalState(root)
	local yaw = (state:GetAttribute("PortalYaw") :: number?) or 0
	local isLeaving = time() < ((state:GetAttribute("PortalExitUntil") :: number?) or 0)
	local seen = humanoid:GetAttribute("CombatLookSeen")
	local seenYaw = humanoid:GetAttribute("CombatLookYaw")
	if typeof(seen) == "Vector3" and typeof(seenYaw) == "number" and seenYaw ~= yaw and isLeaving then
		local face = state:GetAttribute("PortalFace") :: Vector3?
		local fresh, isOld = PortalShots.freshLook(look, seen, yaw - seenYaw, face)
		if isOld then
			return fresh
		end
	end
	if isLeaving or PortalShots.isNear(placed, root.Position) then
		humanoid:SetAttribute("CombatLookSeen", look)
		humanoid:SetAttribute("CombatLookYaw", yaw)
	elseif typeof(seen) == "Vector3" and seen ~= Vector3.zero then
		-- Forgotten, so an old aim is never turned. Zero is never taken for an old one.
		humanoid:SetAttribute("CombatLookSeen", Vector3.zero)
	end
	return look
end

local function isShotOwnerActive(shot: ActiveShot): boolean
	return shot.attacker.Parent == Players
		and shot.attacker.Character == shot.character
		and shot.root:IsDescendantOf(shot.character)
end

-- Only the server queues damage and broadcasts resolved impacts. Presentation
-- can predict flight but cannot request a detonation or supply its position.
local blasts: { { attacker: Player, position: Vector3, normal: Vector3, shotId: number } } = {}
type Swing = {
	character: Model,
	root: BasePart,
	direction: Vector3,
	contact: number,
	combo: number,
	shotId: number,
}
local swings: { [Player]: Swing } = {}
local function stepSwings(now: number)
	for player, swing in swings do
		if now < swing.contact then
			continue
		end
		swings[player] = nil
		local character = swing.character
		if
			player.Character ~= character
			or player.Parent ~= Players
			or not swing.root:IsDescendantOf(character)
		then
			continue
		end
		local h = character:FindFirstChildOfClass("Humanoid")
		local head = character:FindFirstChild("Head")
		if
			not h
			or h.Health <= 0
			or ((swing.root:GetAttribute("CombatHealth") :: number?) or 0) <= 0
			or not head
			or not head:IsA("BasePart")
		then
			continue
		end
		local slot = h:GetAttribute("CombatWeapon")
		if
			typeof(slot) ~= "number"
			or not Config.Weapons[slot]
			or Config.Weapons[slot].name ~= "Katana"
			or h:GetAttribute("CombatShot") ~= swing.shotId
		then
			continue
		end
		if (head.Position - swing.root.Position).Magnitude <= Config.MaxDistanceFromHead then
			SpecialHits.slash(player, swing.root, head.Position, swing.direction, now, swing.combo)
		end
	end
end

local function stepShots(now: number, dt: number)
	local keepShot = 1
	local placed = if #activeShots > 0 then PortalRegistry.getPlaced() else {}
	for _, shot in activeShots do
		if not isShotOwnerActive(shot) then
			continue
		end
		local hits: { [BasePart]: Ballistics.Hit } = {}
		local remaining = 1
		local portals = PortalShots.open(shot.attacker, placed)
		for _, projectile in shot.projectiles do
			local finished, victim, hit = Ballistics.advance(projectile, shot.weapon, dt, portals)
			if finished and shot.weapon.name == "RPG" then
				local normal = projectile.impactNormal or Vector3.zero
				SpecialHits.blast(shot.attacker, shot.root, projectile.position, normal, now, victim)
				table.insert(blasts, {
					attacker = shot.attacker,
					position = projectile.position,
					normal = normal,
					shotId = shot.shotId,
				})
			elseif victim and hit then
				-- A shotgun may have several pellets in flight. Test them independently,
				-- but report the deflection once per victim and shot.
				if
					SpecialHits.parry(
						shot.attacker,
						victim,
						hit.direction,
						projectile.position,
						now,
						shot.parried ~= nil and shot.parried[victim] == true
					)
				then
					local parried = shot.parried or {}
					parried[victim] = true
					shot.parried = parried
					continue
				end
				local aggregate = hits[victim]
				if aggregate then
					aggregate.damage += hit.damage
					aggregate.headshot = aggregate.headshot or hit.headshot
				else
					hits[victim] = hit
				end
			end
			local struck = if finished then projectile.impactPart else nil
			if struck then
				-- This step runs on the server only, so one bullet is queued once.
				StructureHits.queue(
					shot.attacker,
					shot.weapon.name,
					struck,
					projectile.position,
					projectile.impactNormal or Vector3.zero,
					projectile.velocity.Unit
				)
			end
			if not finished then
				shot.projectiles[remaining] = projectile
				remaining += 1
			end
		end
		while #shot.projectiles >= remaining do
			table.remove(shot.projectiles)
		end
		if next(hits) then
			Health.resolve(shot.attacker, shot.root, hits, now, shot.weapon.name)
		end
		if remaining > 1 then
			activeShots[keepShot] = shot
			keepShot += 1
		end
	end
	while #activeShots >= keepShot do
		table.remove(activeShots)
	end
end

local function simulatePlayer(
	player: Player,
	humanoid: Humanoid,
	root: BasePart,
	context: Instance,
	placed: { any },
	dt: number
)
	local now = time()
	local character = player.Character
	if
		not character
		or RunService:GetPredictionStatus(character) == Enum.PredictionStatus.None
		or humanoid.Health <= 0
		or not Health.step(root, now, dt)
	then
		return
	end
	-- The Humanoid's attributes are near the 1,024-byte limit of a predicted instance: put new state elsewhere.
	local previousSlot = humanoid:GetAttribute("CombatWeapon")
	local rawBloom = humanoid:GetAttribute("CombatBloom")
	local bloom = if typeof(rawBloom) == "number" and rawBloom > 0 then rawBloom else 0
	if bloom > 0 and dt > 0 then
		bloom = math.max(0, bloom - bloomTuning.recovery * dt)
		humanoid:SetAttribute("CombatBloom", bloom)
	end
	local look = aim(context)
	local direction = if look then throughAim(humanoid, root, look, placed) else nil
	-- Others pose the held gun from this. Between shots nothing else says where a player looks.
	if direction then
		local shown = coarse(direction)
		if humanoid:GetAttribute("CombatAim") ~= shown then
			humanoid:SetAttribute("CombatAim", shown)
		end
	end
	-- Separate weapon prediction from the character root's animation and health attributes.
	local carry = Loadout.step(player, character, humanoid, root, now)
	local quiet = read(context, "CombatMenuOpen") == true
	local fired, rawShotADS = false, false
	if carry then
		fired, rawShotADS = WeaponState.step(humanoid, Config.Weapons, {
			fire = not quiet and direction ~= nil and read(context, "CombatShoot") == true,
			ads = not quiet and read(context, "CombatZoom") == true,
			sprinting = root:GetAttribute("MoveState") == "Sprint",
			reload = not quiet and read(context, "CombatReload") == true,
			slot = 0,
			slotMask = if quiet then 0 else selectedSlotMask(context),
			nextWeapon = not quiet and read(context, "CombatNext") == true,
		}, now, character, carry, Specials.Katana)
	end
	-- Heat belongs to the weapon being fired. Switching to a precision
	-- weapon must never inherit spread from the previous automatic.
	local index = humanoid:GetAttribute("CombatWeapon") :: number
	if index ~= previousSlot and bloom > 0 then
		bloom = 0
		humanoid:SetAttribute("CombatBloom", 0)
	end
	local head = character:FindFirstChild("Head")
	if
		not head
		or not head:IsA("BasePart")
		or (head.Position - root.Position).Magnitude > Config.MaxDistanceFromHead
	then
		return
	end
	local use = not quiet and read(context, "CombatGadget") == true
	Gadgets.step(player, character, root, head, use, direction, now)
	-- An in-progress burst may finish after the camera binding disappears.
	local previous = humanoid:GetAttribute("CombatShotDirection")
	local ray = direction or (if typeof(previous) == "Vector3" then previous else root.CFrame.LookVector)
	local current = humanoid:GetAttribute("CombatLean")
	local amount = Lean.step(
		character,
		head.Position,
		ray,
		if typeof(current) == "number" then current else 0,
		humanoid:GetAttribute("CombatADS") == true or rawShotADS == true,
		read(context, "CombatLeanLeft") == true,
		read(context, "CombatLeanRight") == true,
		dt,
		if root:GetAttribute("MoveState") == "WallRun"
			then function(from: Vector3, along: Vector3)
				return Traversal.Surface(from, along, { character })
			end
			else nil
	)
	if current ~= amount then
		humanoid:SetAttribute("CombatLean", amount)
	end
	if not fired then
		return
	end
	local weapon = Config.Weapons[index]
	local shotADS = rawShotADS == true
	local shotBloom = bloom + Accuracy.movement(root.AssemblyLinearVelocity, shotADS)
	humanoid:SetAttribute("CombatShotADS", shotADS)
	humanoid:SetAttribute("CombatShotBloom", shotBloom)
	if weapon.automatic or weapon.burst > 1 then
		humanoid:SetAttribute(
			"CombatBloom",
			math.min(bloomTuning.limit, bloom + (if shotADS then bloomTuning.aimed else bloomTuning.hip))
		)
	end
	-- Capture the launch point once. Observers may receive the shot after
	-- the shooter has already moved away from this position.
	local drop = root:GetAttribute("MoveEyeDrop")
	local origin = head.Position
		+ Lean.offset(ray, amount)
		- Vector3.yAxis * (if typeof(drop) == "number" then drop else 0)
	-- With the eye already through a portal, the shot starts on the far side.
	origin, ray = PortalShots.fromEye(PortalShots.open(player, placed), root.Position, origin, ray)
	humanoid:SetAttribute("CombatShotDirection", ray)
	humanoid:SetAttribute("CombatShotOrigin", origin)
	if not RunService:IsServer() then
		return
	end
	local shotId = humanoid:GetAttribute("CombatShot")
	if typeof(shotId) ~= "number" then
		return
	end
	if weapon.name == "Katana" then
		swings[player] = {
			character = character,
			root = root,
			direction = direction or ray,
			contact = now + Specials.Katana.delay,
			combo = (humanoid:GetAttribute("CombatCombo") :: number?) or 1,
			shotId = shotId,
		}
		return
	end
	local projectiles = Ballistics.launch(character, origin, ray, weapon, shotADS, shotId, shotBloom)
	if #projectiles == 0 then
		return
	end
	if HitRewind.Enabled and weapon.name ~= "RPG" then
		local seen = read(context, "CombatView")
		-- One more step because a new shot first moves on the next one. Fixed for the whole flight.
		local delay = RewindMath.delay(seen, now, player:GetNetworkPing(), HitRewind) + dt
		local rewound = Rewind.view(character, delay)
		for _, projectile in projectiles do
			projectile.rewound = rewound
		end
	end
	table.insert(pendingShots, {
		attacker = player,
		character = character,
		root = root,
		weapon = weapon,
		shotId = shotId,
		projectiles = projectiles,
	})
end

function Combat.Step(dt: number)
	-- Portals has already stepped, so these are this step's.
	local placed = PortalRegistry.getPlaced()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local context = player:FindFirstChild("GameplayContext")
		if not character or not context then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid then
			continue
		end
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
			continue
		end
		simulatePlayer(player, humanoid, root, context, placed, dt)
	end
	if not RunService:IsServer() then
		return
	end
	local now = time()
	if dt > 0 then
		if clock then
			clock:SetAttribute("Time", now)
		end
		if HitRewind.Enabled then
			Rewind.record(now)
		end
		stepSwings(now)
		stepShots(now, dt)
		Gadgets.simulate(now, dt)
		for _, shot in pendingShots do
			table.insert(activeShots, shot)
		end
		table.clear(pendingShots)
	end
	if RunService:IsStudio() then
		Range.Simulate(now)
	end
end

function Combat.Setup()
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(installInputs)
		for _, player in Players:GetPlayers() do
			installInputs(player)
		end
		Players.RespawnTime = Config.RespawnTime
		RunService.PostSimulation:Connect(Health.mirror)
		local fx = Instance.new("RemoteEvent")
		fx.Name = "RocketBlast"
		fx.Parent = ReplicatedStorage
		local impact = Instance.new("RemoteEvent")
		impact.Name = "KatanaImpact"
		impact.Parent = ReplicatedStorage
		RunService.PostSimulation:Connect(function()
			for _, blast in blasts do
				fx:FireAllClients(blast.position, blast.normal, blast.attacker, blast.shotId)
			end
			table.clear(blasts)
			for _, contact in SpecialHits.drainContacts() do
				impact:FireAllClients(
					contact.kind,
					contact.position,
					contact.target,
					contact.combo,
					contact.attacker
				)
			end
		end)
		if HitRewind.Enabled then
			local folder = Instance.new("Folder")
			folder.Name = "CombatClock"
			folder.Parent = ReplicatedStorage
			clock = folder
		end
		Gadgets.start()
		require(script.PracticeBots).start()
		if RunService:IsStudio() then
			Range.Start()
		end
	end
end

return Combat
