--!strict
-- Server only. Where every living player's body was during the last steps, and shots judged against that.
-- The history is a plain Luau table, unlike other simulation state: the server never resimulates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.HitRewind)
local RewindMath = require(ReplicatedStorage.Shared.RewindMath)
local portalState = require(ReplicatedStorage.Shared.PortalState)

export type View = {
	cast: (origin: Vector3, displacement: Vector3, params: RaycastParams) -> RaycastResult?,
	holding: (point: Vector3, direction: Vector3, shooter: Model) -> RaycastResult?,
	bodies: () -> { Instance },
}
type Track = {
	character: Model,
	root: BasePart,
	parts: { BasePart },
	halves: { Vector3 },
	history: RewindMath.History,
}

local tracks: { [Player]: Track } = {}
local tracked: { Instance } = {}

local Rewind = {}

local function isWhole(track: Track): boolean
	for _, part in track.parts do
		if part.Parent ~= track.character then
			return false
		end
	end
	return true
end

local function follow(character: Model, root: BasePart): Track
	local parts: { BasePart }, halves: { Vector3 } = {}, {}
	-- Accessories are left out, as they are for a live shot.
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and child.CanQuery then
			table.insert(parts, child)
			table.insert(halves, child.Size / 2)
		end
	end
	local history = RewindMath.history(Config.Steps)
	return { character = character, root = root, parts = parts, halves = halves, history = history }
end

-- Once a step, before shots advance. Dead bodies are dropped and are hit where they lie.
function Rewind.record(now: number)
	table.clear(tracked)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local health = root and root:GetAttribute("CombatHealth")
		if
			not character
			or not root
			or not root:IsA("BasePart")
			or not humanoid
			or humanoid.Health <= 0
			or (type(health) == "number" and health <= 0)
		then
			tracks[player] = nil
			continue
		end
		local track = tracks[player]
		if not track or track.root ~= root or not isWhole(track) then
			track = follow(character, root)
			tracks[player] = track
		end
		local trips = portalState(root):GetAttribute("PortalTrips")
		local pose = RewindMath.push(track.history, now, root.Position, trips, Config.Jump)
		for i, part in track.parts do
			pose.frames[i] = part.CFrame
		end
		table.insert(tracked, character)
	end
	for player in tracks do
		if player.Parent ~= Players then
			tracks[player] = nil
		end
	end
end

local function meet(origin: Vector3, move: Vector3, at: number, shooter: Model): (BasePart?, number)
	local best: BasePart?, bestShare = nil, math.huge
	for _, track in tracks do
		if track.character == shooter then
			continue
		end
		local share, index = RewindMath.cast(track.history, track.halves, Config.BodyRadius, origin, move, at)
		if share and index and share < bestShare and track.parts[index].Parent then
			best, bestShare = track.parts[index], share
		end
	end
	return best, bestShare
end

local function found(part: BasePart, position: Vector3, distance: number, direction: Vector3): RaycastResult
	return {
		Instance = part,
		Position = position,
		Distance = distance,
		Normal = -direction,
		Material = part.Material,
	} :: any
end

-- How one shooter's shot sees the world: walls, barriers and rubble as they are now, players as they were `delay`
-- ago. Whichever is nearer wins.
function Rewind.view(shooter: Model, delay: number): View
	local world = RaycastParams.new()
	return {
		cast = function(origin, displacement, params)
			local skipped = table.clone(params.ExcludeInstances)
			table.move(tracked, 1, #tracked, #skipped + 1, skipped)
			world.ExcludeInstances = skipped
			local wall = workspace:Raycast(origin, displacement, world)
			local part, share = meet(origin, displacement, time() - delay, shooter)
			local length = displacement.Magnitude
			if part and share * length < (if wall then wall.Distance else length) then
				return found(part, origin + displacement * share, share * length, displacement.Unit)
			end
			return wall
		end,
		holding = function(point, direction, excluded)
			local part = meet(point, Vector3.zero, time() - delay, excluded)
			return if part then found(part, point, 0, direction) else nil
		end,
		bodies = function()
			return tracked
		end,
	}
end

return Rewind
