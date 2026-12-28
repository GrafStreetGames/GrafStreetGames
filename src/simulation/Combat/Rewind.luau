--!strict
--!native
-- Server only. Where every living player's body was during the last steps, and shots judged against that.
-- The history is a plain Luau table, unlike other simulation state: the server never resimulates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(script.Parent.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config.HitRewind)
local Lifts = require(script.Parent.Parent.Lifts)
local RewindMath = require(ReplicatedStorage.Shared.RewindMath)
local portalState = require(ReplicatedStorage.Shared.PortalState)

type Track = {
	character: Model,
	root: BasePart,
	parts: { BasePart },
	halves: { Vector3 },
	history: RewindMath.History,
}

local tracks: { [Player]: Track } = {}
local tracked: { Instance } = {}
local recorded = 0 -- counts records, so nothing looked up before the latest one is used again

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
	recorded += 1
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

-- Where each body was `delay` ago, kept for one step: all of a shot's bullets ask about the same moment.
type Past = { recorded: number, at: number, bodies: { [Track]: RewindMath.Body } }

local function lookBack(past: Past, delay: number): { [Track]: RewindMath.Body }
	local at = time() - delay
	if past.recorded ~= recorded or past.at ~= at then
		past.recorded, past.at = recorded, at
		table.clear(past.bodies)
		for _, track in tracks do
			past.bodies[track] = RewindMath.body(track.history, at)
		end
	end
	return past.bodies
end

-- `launching` is a bullet's first stretch. A body that was around the muzzle then is passed over whole, as a live
-- ray passes out of a part it starts in: it is someone who has since moved on. Later stretches start inside a body
-- only when its old pose has moved over the bullet, which is a hit.
local function meet(
	bodies: { [Track]: RewindMath.Body },
	origin: Vector3,
	move: Vector3,
	shooter: Model,
	launching: boolean
): (BasePart?, number)
	local best: BasePart?, bestShare = nil, math.huge
	for track, body in bodies do
		if track.character == shooter then
			continue
		end
		local share, index = RewindMath.cast(body, track.halves, Config.BodyRadius, origin, move)
		if
			launching
			and share
			and RewindMath.cast(body, track.halves, Config.BodyRadius, origin, Vector3.zero)
		then
			continue
		end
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
function Rewind.view(shooter: Model, delay: number): Ballistics.Rewound
	local world = RaycastParams.new()
	world.CollisionGroup = "Shots"
	local past: Past = { recorded = -1, at = 0, bodies = {} }
	-- What `world` was last built from: the shot's own list only ever grows (hats met on the way).
	local builtFor: RaycastParams?, builtCount, builtAt = nil, 0, -1
	return {
		cast = function(origin, displacement, params, launching)
			local own = params.ExcludeInstances
			if builtFor ~= params or builtCount ~= #own or builtAt ~= recorded then
				builtFor, builtCount, builtAt = params, #own, recorded
				local skipped = table.clone(own)
				table.move(tracked, 1, #tracked, #skipped + 1, skipped)
				local cars = Lifts.cars()
				table.move(cars, 1, #cars, #skipped + 1, skipped)
				world.ExcludeInstances = skipped
			end
			local wall = workspace:Raycast(origin, displacement, world)
			local car, shift = Lifts.cast(origin, displacement, delay)
			if car and (not wall or car.Distance < wall.Distance) then
				wall = found(car.Instance :: BasePart, car.Position - shift, car.Distance, displacement.Unit)
			end
			local part, share = meet(lookBack(past, delay), origin, displacement, shooter, launching)
			local length = displacement.Magnitude
			if part and share * length < (if wall then wall.Distance else length) then
				return found(part, origin + displacement * share, share * length, displacement.Unit)
			end
			return wall
		end,
		holding = function(point, direction, excluded)
			local part = meet(lookBack(past, delay), point, Vector3.zero, excluded, false)
			return if part then found(part, point, 0, direction) else nil
		end,
		bodies = function()
			return tracked
		end,
	}
end

return Rewind
