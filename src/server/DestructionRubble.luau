--!strict
-- Server only. The rubble a blast throws out of a wall: the server plans where each piece lands, the clients
-- draw it flying there, and there it is laid down as a resting chunk (DestructionChunks.Lay). Nothing is
-- simulated on the way, so it costs next to nothing and everybody sees the same pieces in the same places.
-- A big piece that lands hard breaks in two, once.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local Debris = require(ReplicatedStorage.Shared.Destruction.Debris)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionChunks = require(script.Parent.DestructionChunks)
local DestructionGuards = require(script.Parent.DestructionGuards)
local RubbleDamage = require(ReplicatedStorage.Shared.Destruction.RubbleDamage)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

local rules = Config.debris
-- A jagged wall's rubble: its own numbers over the others.
local function merged(): any
	local out: any = table.clone(rules :: any)
	for key, value in Config.jagged.debris :: any do
		out[key] = value
	end
	return out
end
local jagged: typeof(rules) = merged()

export type Burst = {
	structure: string,
	origin: CFrame,
	position: Vector3, -- of the blast
	radius: number,
	door: VoxelCut.Box?, -- the doorway it opened, in structure space
	cause: RubbleDamage.Cause?,
	seed: number,
	taken: { DestructionBody.Taken },
	rules: any?, -- `Config.jagged.debris`: a jagged wall's rubble
}
-- An opening in the world: its middle, the way through it (away from the blast) and along it.
type Opening = {
	centre: Vector3,
	through: Vector3,
	along: Vector3,
	halfWidth: number,
	depth: number,
	lane: number?,
}
type Look = { color: Color3, material: Enum.Material, variant: string, mat: string }
type Flying = {
	structure: string,
	size: Vector3,
	look: Look,
	big: boolean,
	from: Vector3,
	to: Vector3,
	yaw: number,
	due: number,
	speed: number,
	opening: Opening,
	cause: RubbleDamage.Cause?,
	jagged: boolean?,
}
type Lying = { chunk: DestructionChunks.Chunk, born: number, jagged: boolean? }
type Send = (kind: string, payload: { [string]: any }) -> ()

local DestructionRubble = {}

local send: Send = function(_kind: string, _payload: { [string]: any }) end
local flying: { Flying } = {}
local lying: { Lying } = {}
local fading: { { chunk: DestructionChunks.Chunk, at: number } } = {}
local openings: { Opening } = {} -- every doorway of this round: nothing solid lies down in one
local born = 0
local random = Random.new(31)

local function number(): number
	return random:NextNumber()
end

local function params(): RaycastParams
	local skip: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local guards = DestructionGuards.folder()
	if guards then
		table.insert(skip, guards)
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	ray.RespectCanCollide = true
	return ray
end

-- Whether something solid may lie at `at`: clear of every doorway, of players and of the clear volumes.
local function mayBlock(at: Vector3, size: Vector3): boolean
	local reach = Debris.reach({ size.X, size.Y, size.Z })
	for _, opening in openings do
		local d = at - opening.centre
		local spot = { u = d:Dot(opening.along), v = d:Dot(opening.through) }
		if
			math.abs(d.Y) < 8 and Debris.blocks(spot, reach, opening.halfWidth, opening.lane or opening.depth)
		then
			return false
		end
	end
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		if root and (root.Position - at).Magnitude < reach + 3 then
			return false
		end
	end
	for _, volume in DestructionGuards.volumes() do
		if DestructionGuards.contains(volume, at) then
			return false
		end
	end
	return true
end

-- Whether the wall stands behind a piece lying at `at`. Where it does not, there is a door or the wall's end,
-- and nothing solid may lie in the way of it.
local function backed(at: Vector3, size: Vector3, opening: Opening, ray: RaycastParams): boolean
	local out = (at - opening.centre):Dot(opening.through)
	local way = opening.through * (if out > 0 then -1 else 1) * (math.abs(out) + opening.depth + 1)
	local reach = Debris.reach({ size.X, size.Y, size.Z })
	local waist = Vector3.new(at.X, at.Y - size.Y / 2 + 3, at.Z)
	for _, side in { -reach, 0, reach } do
		local hit = workspace:Raycast(waist + opening.along * side, way, ray)
		if not hit or hit.Instance:HasTag("RubblePart") then
			return false
		end
	end
	return true
end

-- Where a piece thrown from `from` towards `target` (at the same height) comes to lie: short of any wall in the
-- way, on the first floor below.
local function landing(from: Vector3, target: Vector3, size: Vector3, ray: RaycastParams): Vector3?
	local way = target - from
	local reach = Debris.reach({ size.X, size.Y, size.Z })
	if way.Magnitude > 0.1 then
		local hit = workspace:Raycast(from, way + way.Unit * reach, ray)
		if hit then
			target = from + way.Unit * math.max((hit.Position - from).Magnitude - reach - 0.1, 0)
		end
	end
	local floor = workspace:Raycast(target, -Vector3.yAxis * 120, ray)
	if not floor then
		return nil
	end
	return Vector3.new(target.X, floor.Position.Y + size.Y / 2, target.Z)
end

local function throw(flight: Flying, rise: number, batch: { any })
	local path = Debris.flight(flight.from.Y, flight.to.Y, rise, Config.gravity)
	flight.due = time() + path.seconds
	flight.speed = path.speed
	table.insert(flying, flight)
	table.insert(batch, {
		from = flight.from,
		to = flight.to,
		rise = rise,
		size = flight.size,
		color = flight.look.color,
		material = flight.look.material,
		variant = flight.look.variant,
		yaw = flight.yaw,
	})
end

local function lay(flight: Flying)
	local part = Instance.new("Part")
	part.Name = "Rubble"
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = flight.look.material
	part.MaterialVariant = flight.look.variant
	part.Color = flight.look.color
	part.Size = flight.size
	part.CFrame = CFrame.new(flight.to) * CFrame.Angles(0, flight.yaw, 0)
	part:SetAttribute("Mat", flight.look.mat)
	local solid = Debris.solid({ flight.size.X, flight.size.Y, flight.size.Z }, rules)
		and mayBlock(flight.to, flight.size)
		-- A jagged wall's rubble lies anywhere outside the clear way through.
		and (flight.jagged == true or backed(flight.to, flight.size, flight.opening, params()))
	local chunk = DestructionChunks.Lay(flight.structure, part, solid, flight.cause)
	if chunk then
		born += 1
		table.insert(lying, { chunk = chunk, born = born, jagged = flight.jagged })
	end
end

local function fade(chunk: DestructionChunks.Chunk)
	for _, item in chunk.items do
		item.part.CanCollide = false
	end
	send("fade", { model = chunk.model, seconds = rules.fadeSeconds })
	table.insert(fading, { chunk = chunk, at = time() + rules.fadeSeconds })
end

local function enforceOn(of: boolean, limits: typeof(rules))
	local list: { Debris.Lying }, at_: { number } = {}, {}
	for i, one in lying do
		if (one.jagged == true) ~= of then
			continue
		end
		local at = one.chunk.root.Position
		local size = one.chunk.root.Size
		table.insert(
			list,
			{ volume = size.X * size.Y * size.Z, born = one.born, x = at.X, y = at.Y, z = at.Z }
		)
		table.insert(at_, i)
	end
	local out = {}
	for _, index in Debris.evict(list, limits) do
		table.insert(out, at_[index])
	end
	table.sort(out, function(a: number, b: number)
		return a > b
	end)
	for _, index in out do
		fade((table.remove(lying, index) :: Lying).chunk)
	end
end

-- Each kind of rubble has its own limits.
local function enforce()
	for i = #lying, 1, -1 do
		if lying[i].chunk.gone then
			table.remove(lying, i)
		end
	end
	enforceOn(false, rules)
	enforceOn(true, jagged)
end

local function openingOf(burst: Burst, centre: Vector3): Opening
	local origin = burst.origin
	local door = burst.door
	if door then
		local alongX = door.sx >= door.sz
		local middle = origin:PointToWorldSpace(
			Vector3.new(door.x + door.sx / 2, door.y + door.sy / 2, door.z + door.sz / 2)
		)
		local through = if alongX then origin.ZVector else origin.XVector
		if through:Dot(middle - burst.position) < 0 then
			through = -through
		end
		return {
			centre = middle,
			through = through,
			along = -through:Cross(Vector3.yAxis),
			halfWidth = math.max(door.sx, door.sz) / 2,
			depth = math.min(door.sx, door.sz) / 2,
		}
	end
	-- No doorway: away from the blast, square to the building.
	local way = origin:VectorToObjectSpace(centre - burst.position)
	local through = if math.abs(way.X) > math.abs(way.Z)
		then origin.XVector * math.sign(way.X)
		else origin.ZVector * (if way.Z < 0 then -1 else 1)
	return {
		centre = centre,
		through = through,
		along = -through:Cross(Vector3.yAxis),
		halfWidth = math.min(burst.radius, 3),
		depth = 1,
	}
end

-- Throws what a blast took out. Panes, signs and stair wedges leave only their chips.
function DestructionRubble.Burst(burst: Burst)
	local own = burst.rules ~= nil
	local use = if own then jagged else rules
	local taken: { DestructionBody.Taken } = {}
	local volume, weighed = 0, Vector3.zero
	for _, one in burst.taken do
		if one.mat ~= "sign" and one.mat ~= "collider" and not DestructionBody.material(one.mat).pane then
			table.insert(taken, one)
			volume += one.volume
			weighed += one.centre * one.volume
		end
	end
	if volume <= 0 then
		return
	end
	table.sort(taken, function(a: DestructionBody.Taken, b: DestructionBody.Taken)
		return a.volume > b.volume
	end)
	local centre = burst.origin:PointToWorldSpace(weighed / volume)
	local opening = openingOf(burst, centre)
	-- A jagged wall's passage is kept clear as far out as rubble is thrown, not only in the wall itself.
	opening.lane = if own and burst.door then use.far + 1 else nil
	if burst.door then
		table.insert(openings, opening)
		-- What lay here already goes, or it would stand in the new doorway.
		for i = #lying, 1, -1 do
			local chunk = lying[i].chunk
			if not chunk.gone and not chunk.litter and not mayBlock(chunk.root.Position, chunk.root.Size) then
				table.remove(lying, i)
				fade(chunk)
			end
		end
	end
	local ray = params()
	local batch = {}
	for i, piece in Debris.pieces(volume, use, number) do
		if #flying >= rules.maxFlying then
			break
		end
		-- The wall's own colour; now and then a second shade on a small one, or the face of a break.
		local solid = Debris.solid(piece.size, rules)
		local source = taken[if not solid and i % 3 == 0 then math.min(2, #taken) else 1]
		local inner = DestructionBody.material(source.mat).inner
		local color = source.color
		if inner and not own and i % 5 == 0 then
			color = Color3.fromRGB(inner[1], inner[2], inner[3])
		end
		local height = math.max(centre.Y, burst.position.Y + 1)
		local dims, big = piece.size, piece.big
		local size, start, to = Vector3.zero, Vector3.zero, nil :: Vector3?
		-- A solid one looks for a place with wall behind it, so that it does not lie before a door. Where
		-- there is none, it comes down smaller.
		while true do
			size = Vector3.new(dims[1], dims[2], dims[3])
			solid = Debris.solid(dims, rules)
			local found = false
			for _ = 1, if solid then 5 else 1 do
				local spot = Debris.spot(dims, opening.halfWidth, use, number)
				if big then -- one flies on, the other drops back: both sides of the wall see what happened
					spot.v = if i == 1 then math.abs(spot.v) else -math.abs(spot.v)
				end
				local side = math.sign(spot.v) * (opening.depth + 0.3)
				start = Vector3.new(centre.X, height, centre.Z) + opening.through * side
				local target = Vector3.new(opening.centre.X, height, opening.centre.Z)
					+ opening.along * spot.u
					+ opening.through * spot.v
				to = landing(start, target, size, ray)
				if to and (not solid or own or backed(to, size, opening, ray)) then
					found = true
					break
				end
			end
			if found or not solid then
				break
			end
			local sizes = if big then use.mediumSizes else use.smallSizes
			dims, big = sizes[random:NextInteger(1, #sizes)], false
		end
		if to then
			throw({
				structure = burst.structure,
				size = size,
				look = {
					color = color,
					material = source.material,
					variant = source.variant,
					mat = source.mat,
				},
				big = big,
				from = start,
				to = to,
				yaw = random:NextNumber(0, math.pi * 2),
				due = 0,
				speed = 0,
				opening = opening,
				cause = burst.cause,
				jagged = own,
			}, use.rise, batch)
		end
	end
	if #batch > 0 then
		send("toss", { pieces = batch })
	end
end

local function shatter(flight: Flying, ray: RaycastParams, batch: { any })
	local halves = Debris.halves({ flight.size.X, flight.size.Y, flight.size.Z })
	-- Apart through the wall's way, never along it: that keeps them as far from the opening as the whole was.
	local apart = flight.opening.through * rules.breakSpread / 2
	for i, half in halves do
		local size = Vector3.new(half[1], half[2], half[3])
		local start = flight.to + Vector3.yAxis * 0.5
		local to = landing(start, start + apart * (if i == 1 then 1 else -1), size, ray)
		if to then
			local next = table.clone(flight)
			next.size, next.big, next.from, next.to = size, false, start, to
			next.yaw += random:NextNumber(-0.8, 0.8)
			throw(next, 1, batch)
		end
	end
	send("impact", { position = flight.to, size = 3, mat = flight.look.mat, speed = flight.speed })
end

function DestructionRubble.Step()
	local now = time()
	local landed = false
	local ray: RaycastParams? = nil
	local batch = {}
	for i = #flying, 1, -1 do
		local flight = flying[i]
		if flight and now >= flight.due then
			table.remove(flying, i)
			if flight.big and flight.speed >= (if flight.jagged then jagged else rules).hardSpeed then
				ray = ray or params()
				shatter(flight, ray :: RaycastParams, batch)
			else
				lay(flight)
				landed = true
			end
		end
	end
	if #batch > 0 then
		send("toss", { pieces = batch })
	end
	if landed then
		enforce()
	end
	for i = #fading, 1, -1 do
		if now >= fading[i].at then
			DestructionChunks.Remove((table.remove(fading, i) :: any).chunk)
		end
	end
end

function DestructionRubble.Reset()
	table.clear(flying)
	table.clear(lying)
	table.clear(fading)
	table.clear(openings)
end

function DestructionRubble.Stats(): { [string]: number }
	local solid = 0
	for _, one in lying do
		if not one.chunk.gone and not one.chunk.litter then
			solid += 1
		end
	end
	return { rubble = #lying, rubbleSolid = solid, rubbleFlying = #flying, rubbleFading = #fading }
end

function DestructionRubble.Start(sender: Send)
	send = sender
	-- A small piece that lost its floor drops to the next one.
	DestructionChunks.onLitterWoken = function(chunk: DestructionChunks.Chunk)
		if not CollectionService:HasTag(chunk.model, "RubbleChunk") then
			return
		end
		local part = chunk.root
		local floor = workspace:Raycast(part.Position, -Vector3.yAxis * 120, params())
		local y = if floor then floor.Position.Y + part.Size.Y / 2 else nil
		if not y then
			fade(chunk)
		elseif part.Position.Y - y > 0.2 then
			local from = part.Position
			part.CFrame += Vector3.new(0, y - from.Y, 0)
		end
	end
end

return DestructionRubble
