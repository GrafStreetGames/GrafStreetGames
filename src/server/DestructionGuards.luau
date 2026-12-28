--!strict
-- Invisible volumes that only rubble collides with, so portal fronts and spawns stay clear.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local Portals = require(ReplicatedStorage.Shared.Config.Portals)

local DestructionGuards = {}

DestructionGuards.rubble = "Rubble"
DestructionGuards.exempt = "RubbleExempt" -- already inside a volume when let go
-- Pieces of a chunk that just broke: they pass through each other until they lie
-- still, and settle into one another a little, as rubble does. Otherwise their ragged edges
-- lock together and a broken wall stays standing, and the contacts between them cost the most physics time.
DestructionGuards.loose = "RubbleLoose"
local GUARD = "RubbleGuard"

export type Volume = { cframe: CFrame, size: Vector3 }

local volumes: { Volume } = {}
local folder: Folder? = nil

local function solid(part: BasePart, cframe: CFrame, size: Vector3)
	part.Anchored = true
	part.CanTouch, part.CastShadow = false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cframe
	part.CollisionGroup = GUARD
	part.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	part.Parent = folder
end

-- The clear box itself, and a steep slippery roof so that rubble slides off.
local function add(cframe: CFrame, size: Vector3)
	table.insert(volumes, { cframe = cframe, size = size })
	solid(Instance.new("Part"), cframe, size)
	local half = size.X / 2
	local height = half * math.tan(math.rad(Config.guard.roofAngle))
	for _, side in { -1, 1 } do
		-- A wedge slopes down towards its front (-Z); turned so that the front faces outwards.
		local frame = cframe
			* CFrame.new(side * half / 2, size.Y / 2 + height / 2, 0)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		solid(Instance.new("WedgePart"), frame, Vector3.new(size.Z, height, half))
	end
end

function DestructionGuards.start()
	if folder then
		return
	end
	for _, name in { DestructionGuards.rubble, DestructionGuards.exempt, DestructionGuards.loose, GUARD } do
		PhysicsService:RegisterCollisionGroup(name)
	end
	-- The portal groups must exist before the guard is told what it stops: a group registered later collides
	-- with everything, and an invisible guard would stop players at a gate.
	local Lifts = require(ReplicatedStorage.Shared.Config.Lifts)
	for _, name in
		{ Portals.WallGroup, Portals.BodyGroup, Lifts.group, Lifts.shots, "WallRelief", "WallProbe" }
	do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		local stopped = group.name == DestructionGuards.rubble or group.name == DestructionGuards.loose
		PhysicsService:CollisionGroupSetCollidable(GUARD, group.name, stopped)
	end
	PhysicsService:CollisionGroupSetCollidable(DestructionGuards.loose, DestructionGuards.loose, false)
	local made = Instance.new("Folder")
	made.Name = "DestructionGuards"
	made.Parent = workspace
	folder = made
	for _, panel in CollectionService:GetTagged("PortalSurface") do
		local front = panel:GetAttribute("Front")
		if
			not panel:IsA("BasePart")
			or typeof(front) ~= "Vector3"
			or panel:GetAttribute("Moving") == true
			or not panel:IsDescendantOf(workspace)
		then
			continue
		end
		local width = (panel:GetAttribute("Width") :: number?) or 8
		local height = (panel:GetAttribute("Height") :: number?) or 12
		local depth =
			math.min((panel:GetAttribute("ClearDepth") :: number?) or 12, Config.guard.maxPanelDepth)
		if depth <= 0 then
			continue
		end
		local thin = math.abs(panel.CFrame:VectorToObjectSpace(front):Dot(panel.Size))
		local centre = panel.Position + front * (thin / 2 + depth / 2)
		add(CFrame.lookAlong(centre, front), Vector3.new(width, height, depth))
	end
	for _, box in CollectionService:GetTagged("RubbleFree") do
		if box:IsA("BasePart") and box:IsDescendantOf(workspace) then
			add(box.CFrame, box.Size)
		end
	end
	local margin, tall = Config.guard.spawnMargin, Config.guard.spawnHeight
	local function guard(spawn: Instance)
		if spawn:IsA("SpawnLocation") then
			add(
				spawn.CFrame * CFrame.new(0, tall / 2, 0),
				Vector3.new(spawn.Size.X + margin, tall, spawn.Size.Z + margin)
			)
		end
	end
	-- The match makes its own spawns when it starts, which may be after this.
	workspace.DescendantAdded:Connect(guard)
	for _, spawn in workspace:GetDescendants() do
		guard(spawn)
	end
end

function DestructionGuards.folder(): Folder?
	return folder
end

function DestructionGuards.volumes(): { Volume }
	return volumes
end

function DestructionGuards.contains(volume: Volume, point: Vector3): boolean
	local p = volume.cframe:PointToObjectSpace(point)
	local h = volume.size / 2
	return math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z
end

-- World boxes overlap; good enough to decide whether to look closer.
function DestructionGuards.near(volume: Volume, low: Vector3, high: Vector3): boolean
	local r, u, l, s =
		volume.cframe.RightVector, volume.cframe.UpVector, volume.cframe.LookVector, volume.size / 2
	local half = Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	)
	local a, b = volume.cframe.Position - half, volume.cframe.Position + half
	return low.X < b.X and high.X > a.X and low.Y < b.Y and high.Y > a.Y and low.Z < b.Z and high.Z > a.Z
end

return DestructionGuards
