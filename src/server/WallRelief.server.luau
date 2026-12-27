--!strict
-- Makes the wall relief readable to the wall run and to nothing else. Parts tagged "WallRelief"
-- (frames, ribs, ledges; see tools/city/relief.luau) do not collide. Only rays of the "WallProbe"
-- group can hit them, so bullets, portals and floor probes still pass through.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Portals = require(ReplicatedStorage:WaitForChild("Shared").Config.Portals)

local TAG, RELIEF, PROBE = "WallRelief", "WallRelief", "WallProbe"
-- Rubble lying about must not move a run.
local IGNORED = { "Rubble", "RubbleExempt", "RubbleLoose", "RubbleGuard" }

local function register(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

-- Every group the game uses, first: one registered later would collide with the relief.
for _, name in { RELIEF, PROBE, Portals.WallGroup, Portals.BodyGroup, table.unpack(IGNORED) } do
	register(name)
end
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable(RELIEF, group.name, group.name == PROBE)
end
for _, name in IGNORED do
	PhysicsService:CollisionGroupSetCollidable(PROBE, name, false)
end

local function layer(item: Instance)
	if item:IsA("BasePart") then
		-- The group first, so the part is never queryable as ordinary geometry.
		item.CollisionGroup = RELIEF
		item.CanQuery = true
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(layer)
for _, item in CollectionService:GetTagged(TAG) do
	layer(item)
end
