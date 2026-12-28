--!strict
-- Server only. A section that lost its support keeps its own parts: they are welded into chunks and freed
-- where they stand, so there is never a moment without a hitbox. Chunks come to rest and stay for the match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local ChunkRules = require(ReplicatedStorage.Shared.Destruction.ChunkRules)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionGround = require(script.Parent.DestructionGround)
local DestructionGuards = require(script.Parent.DestructionGuards)
local DestructionPanes = require(script.Parent.DestructionPanes)
local RubbleDamage = require(ReplicatedStorage.Shared.Destruction.RubbleDamage)
local RubbleRules = require(ReplicatedStorage.Shared.Config.RubbleDamage)
local Shatter = require(ReplicatedStorage.Shared.Destruction.Shatter)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

type Item = DestructionBody.Item
type Cause = RubbleDamage.Cause

export type Chunk = {
	id: number,
	structure: string,
	budget: DestructionBody.Budget,
	items: { Item },
	model: Model,
	welds: Folder,
	root: BasePart,
	welded: boolean, -- its parts hang on the root (before that, each is anchored itself)
	offset: CFrame, -- root to the structure space its item boxes are in
	phase: "waiting" | "moving" | "resting",
	storey: number,
	-- A whole storey came down: its sections do not stay whole, and the crushed storey's break at once
	collapse: boolean?,
	crush: boolean?,
	releaseAt: number,
	breakUp: boolean, -- slippery and pushed apart when let go
	centre: Vector3?, -- middle of the section it broke off with: it is pushed away from there
	nextCheck: number, -- when to look again whether it can rest
	since: number, -- when it last started moving
	stillFor: number,
	kicks: number,
	slippery: boolean,
	loose: boolean, -- passes through other pieces that just broke off
	firmAt: number, -- when a resting loose piece may become solid to those too
	exempt: boolean,
	start: CFrame,
	startLow: Vector3,
	startHigh: Vector3,
	woke: boolean, -- has already disturbed what rested against it
	last: Vector3, -- velocity one step ago, to notice impacts
	falling: Vector3, -- velocity just before the landing in `impact`
	times: number, -- how often it broke on landing; more than 0: it is a piece of a chunk
	outside: boolean, -- from the outer part of its section: breaks finely
	impact: number, -- speed of a landing still to be dealt with, or 0
	felt: boolean, -- its dust is out, it only waits for room to break
	gone: boolean,
	tipped: boolean, -- has been pushed over once, standing on its thin edge
	sunkCheck: number, -- when to look again whether it went into the ground
	volume: number, -- colliding studs, kept up to date by `weld`
	fall: RubbleDamage.Fall,
	debris: boolean?, -- thrown out of a wall by a blast (DestructionRubble): never cut into more
	litter: boolean?, -- ... and too small to block anybody: no collision, no queries
	sign: Laying?, -- a fallen sign (DestructionTidy): it has no collision, no queries and no physics
}
-- A sign's way down: anchored parts moved by the server, so that every client has exactly the server's pose.
type Laying = {
	parts: { { part: BasePart, at: CFrame } }, -- relative to `from`
	from: CFrame, -- its middle on the wall
	goal: CFrame, -- and on the ground
	began: number,
	seconds: number,
	check: number, -- when to look again whether the floor under it is still there
	down: boolean,
}
type Work = { structure: string, thread: thread }
type LateHit = {
	position: Vector3,
	radius: number,
	power: number,
	seed: number,
	cause: Cause?,
	after: number,
}

export type Send = (kind: string, payload: { [string]: any }) -> ()

local DestructionChunks = {}

local settings = Config.chunk
local breaking = Config.shatter
local chunks: { Chunk } = {}
local byModel: { [Instance]: Chunk } = {}
local folder: Folder? = nil
local send: Send = function(_kind: string, _payload: { [string]: any }) end
local nextId = 0
local lost = 0
local work: { Work } = {} -- collapses being cut into chunks, a little each frame
local late: { LateHit } = {} -- hits on sections that were being cut up at that moment
local workDeadline = 0
local random = Random.new(11)

local function rubbleFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "DestructionRubble"
	made.Parent = workspace
	folder = made
	return made
end

local function frame(chunk: Chunk): CFrame
	return chunk.root.CFrame * chunk.offset
end

local function extent(part: BasePart): (Vector3, Vector3)
	local c, s = part.CFrame, part.Size / 2
	local r, u, l = c.RightVector, c.UpVector, c.LookVector
	local half = Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	)
	return c.Position - half, c.Position + half
end

DestructionChunks.partExtent = extent

-- World box of the whole chunk.
function DestructionChunks.extentOf(chunk: Chunk): (Vector3, Vector3)
	local low: Vector3 = Vector3.one * math.huge
	local high: Vector3 = -Vector3.one * math.huge
	for _, item in chunk.items do
		local a, b = extent(item.part)
		low, high = low:Min(a), high:Max(b)
	end
	return low :: Vector3, high :: Vector3
end

local function physical(chunk: Chunk, friction: number, weight: number)
	local properties = PhysicalProperties.new(settings.density, friction, settings.elasticity, weight, 1)
	for _, item in chunk.items do
		if item.part.CanCollide then
			item.part.CustomPhysicalProperties = properties
		end
	end
end

local function destroy(chunk: Chunk)
	if chunk.gone then
		return
	end
	chunk.gone = true
	byModel[chunk.model] = nil
	chunk.model:Destroy()
	local index = table.find(chunks, chunk)
	if index then
		table.remove(chunks, index)
	end
end

local function chooseRoot(items: { Item }): BasePart?
	local best: BasePart?, most = nil, -1
	for _, item in items do
		local size = item.sx * item.sy * item.sz + (if item.part.CanCollide then 1e9 else 0)
		if size > most then
			best, most = item.part, size
		end
	end
	return best
end

local function ownByServer(chunk: Chunk)
	pcall(function()
		chunk.root:SetNetworkOwner(nil)
	end)
end

local function groupOf(chunk: Chunk): string
	if chunk.exempt then
		return DestructionGuards.exempt
	end
	return if chunk.loose then DestructionGuards.loose else DestructionGuards.rubble
end

-- (Re)builds the assembly from the items. Keeps the structure space where it is.
local function weld(chunk: Chunk)
	local origin = frame(chunk)
	local root = chooseRoot(chunk.items)
	if not root then
		return
	end
	local velocity, spin = chunk.root.AssemblyLinearVelocity, chunk.root.AssemblyAngularVelocity
	chunk.welds:ClearAllChildren()
	root.Anchored = true
	chunk.root = root
	chunk.offset = root.CFrame:ToObjectSpace(origin)
	chunk.model.PrimaryPart = root
	chunk.volume = 0
	for _, item in chunk.items do
		local part = item.part
		if part.CanCollide then
			chunk.volume += item.sx * item.sy * item.sz
		end
		part.CollisionGroup = groupOf(chunk)
		part.Massless = not part.CanCollide
		if part ~= root then
			local joint = Instance.new("WeldConstraint")
			joint.Part0, joint.Part1 = root, part
			joint.Parent = chunk.welds
			part.Anchored = false
		end
	end
	chunk.welded = true
	if chunk.phase == "moving" then
		root.Anchored = false
		ownByServer(chunk)
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = velocity, spin
	end
end

-- A chunk that does not move yet: its parts stay anchored exactly where they are.
local function create(
	structure: string,
	budget: DestructionBody.Budget,
	items: { Item },
	origin: CFrame,
	storey: number,
	fall: RubbleDamage.Fall
): Chunk?
	local root = chooseRoot(items)
	if not root then
		return nil
	end
	nextId += 1
	local model = Instance.new("Model")
	model.Name = `Chunk{nextId}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:AddTag("RubbleChunk")
	local welds = Instance.new("Folder")
	welds.Name = "Welds"
	welds.Parent = model
	model.Parent = rubbleFolder()
	for _, item in items do
		-- A hook for whoever owns lights and signs: a part with this tag has left its structure.
		item.part:AddTag("RubblePart")
		DestructionBody.leaving(item.part, if fall.cause then fall.cause.who else nil)
		item.part.Parent = model
	end
	model.PrimaryPart = root
	local chunk: Chunk = {
		id = nextId,
		structure = structure,
		budget = budget,
		items = items,
		model = model,
		welds = welds,
		root = root,
		welded = false,
		offset = root.CFrame:ToObjectSpace(origin),
		phase = "waiting",
		storey = storey,
		releaseAt = 0,
		breakUp = false,
		nextCheck = 0,
		since = 0,
		stillFor = 0,
		kicks = 0,
		slippery = false,
		loose = false,
		firmAt = 0,
		exempt = false,
		start = root.CFrame,
		startLow = Vector3.zero,
		startHigh = Vector3.zero,
		woke = false,
		last = Vector3.zero,
		falling = Vector3.zero,
		times = 0,
		outside = true,
		impact = 0,
		felt = false,
		gone = false,
		tipped = false,
		sunkCheck = 0,
		volume = 0,
		fall = fall,
	}
	table.insert(chunks, chunk)
	byModel[model] = chunk
	return chunk
end

-- The lowest corner of a box-shaped part.
local function lowestCorner(part: BasePart): Vector3
	local c, half = part.CFrame, part.Size / 2
	return c.Position
		- c.RightVector * half.X * math.sign(c.RightVector.Y)
		- c.UpVector * half.Y * math.sign(c.UpVector.Y)
		- c.LookVector * half.Z * math.sign(c.LookVector.Y)
end

-- The lowest colliding parts, lowest first.
local function lowestParts(chunk: Chunk, count: number): { BasePart }
	local list: { { any } } = {}
	for _, item in chunk.items do
		if item.part.CanCollide then
			table.insert(list, { lowestCorner(item.part).Y, item.part })
		end
	end
	table.sort(list, function(a: { any }, b: { any })
		return a[1] < b[1]
	end)
	local out = {}
	for i = 1, math.min(#list, count) do
		out[i] = list[i][2] :: BasePart
	end
	return out
end

-- Raises a welded chunk that has gone into the ground, so that no corner is more than `groundSink` under it.
-- Left like that, it would drop through the world when it is let go again.
local function lift(chunk: Chunk)
	if not chunk.welded then
		return
	end
	local raise = 0
	for _, part in lowestParts(chunk, 12) do
		local corner = lowestCorner(part)
		local ground = DestructionGround.over(corner, settings.groundReach)
		if ground then
			raise = math.max(raise, ground - corner.Y - settings.groundSink)
		end
	end
	if raise > 0 then
		chunk.root.CFrame += Vector3.yAxis * raise
	end
end

local function kick(chunk: Chunk)
	local angle = random:NextNumber(0, math.pi * 2)
	local push = Vector3.new(math.cos(angle), 0, math.sin(angle)) * settings.kickSpeed
	if chunk.centre then
		local out = (chunk.root.Position - chunk.centre) * Vector3.new(1, 0, 1)
		if out.Magnitude > 1 then
			push += out.Unit * settings.outwardSpeed
		end
	end
	chunk.root.AssemblyLinearVelocity += push
	chunk.root.AssemblyAngularVelocity += random:NextUnitVector() * settings.kickSpin
end

local function start(chunk: Chunk)
	chunk.phase = "moving"
	chunk.since = time()
	chunk.stillFor = 0
	chunk.kicks = 0
	chunk.woke = false
	chunk.last = Vector3.zero
	chunk.impact = 0
	chunk.felt = false
	chunk.loose = false
	chunk.model:SetAttribute("Moving", true)
end

-- Frees a waiting or resting chunk.
local function release(chunk: Chunk, breakUp: boolean)
	local low, high = DestructionChunks.extentOf(chunk)
	chunk.startLow, chunk.startHigh = low, high
	chunk.exempt = false
	for _, volume in DestructionGuards.volumes() do
		if DestructionGuards.near(volume, low, high) then
			for _, item in chunk.items do
				if DestructionGuards.contains(volume, item.part.Position) then
					chunk.exempt = true
					break
				end
			end
		end
	end
	start(chunk)
	weld(chunk)
	lift(chunk)
	chunk.start = chunk.root.CFrame
	if chunk.crush and chunk.times == 0 and chunk.volume >= breaking.smallest then
		chunk.impact, chunk.falling = breaking.speed, Vector3.zero
	end
	if breakUp then
		chunk.slippery = true
		physical(chunk, settings.breakupFriction, 100)
		kick(chunk)
	else
		-- Disturbed rubble falls if it can, but is not pushed off its place: every push would disturb the next
		-- chunk, and a heap would keep itself moving.
		chunk.kicks = settings.maxKicks
		physical(chunk, settings.friction, 1)
	end
end

-- Stuck in resting rubble that lies lower: pieces settle into each other, and one let go there would be shot out.
local function embedded(chunk: Chunk): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { rubbleFolder() }
	params.RespectCanCollide = true
	for _, item in chunk.items do
		local part = item.part
		if not part.CanCollide then
			continue
		end
		for _, other in workspace:GetPartBoundsInBox(part.CFrame, part.Size * 0.7, params) do
			local owner = if other.Parent then byModel[other.Parent :: Instance] else nil
			if
				owner
				and owner ~= chunk
				and owner.phase == "resting"
				and owner.root.Position.Y < chunk.root.Position.Y
			then
				return true
			end
		end
	end
	return false
end

-- Resting pieces become solid to other broken pieces too, once none of those is still passing through.
local function firmUp(deadline: number)
	local now = time()
	local passing: { { Vector3 } }? = nil
	for _, chunk in chunks do
		if not chunk.loose or chunk.phase ~= "resting" or now < chunk.firmAt then
			continue
		end
		if os.clock() > deadline then
			return
		end
		if not passing then
			local list: { { Vector3 } } = {}
			for _, other in chunks do
				if other.loose and other.phase == "moving" then
					local low, high = DestructionChunks.extentOf(other)
					table.insert(list, { low, high })
				end
			end
			passing = list
		end
		local low, high = DestructionChunks.extentOf(chunk)
		local free = true
		for _, box in passing :: { { Vector3 } } do
			local a, b = box[1], box[2]
			free = free
				and not (
					a.X < high.X
					and b.X > low.X
					and a.Y < high.Y
					and b.Y > low.Y
					and a.Z < high.Z
					and b.Z > low.Z
				)
		end
		if free then
			chunk.loose = false
			for _, item in chunk.items do
				item.part.CollisionGroup = groupOf(chunk)
			end
		else
			chunk.firmAt = now + 0.25
		end
	end
end

-- Set by DestructionRubble: a small piece lost what it lay on.
DestructionChunks.onLitterWoken = nil :: ((chunk: Chunk) -> ())?

-- Lets a chunk go soon: `Step` frees it within the moving cap and the time budget. Until then it stays solid.
local function wake(chunk: Chunk)
	if chunk.sign then
		return
	end
	if chunk.litter then
		if DestructionChunks.onLitterWoken then
			DestructionChunks.onLitterWoken(chunk)
		end
		return
	end
	chunk.phase = "waiting"
	chunk.breakUp = false
	chunk.releaseAt = time()
end

-- Chunks still whole, and pieces of broken ones: each has its own cap, or the pieces of the lower storeys would
-- keep the upper ones hanging.
local function movingCount(): (number, number)
	local whole, pieces = 0, 0
	for _, chunk in chunks do
		if chunk.phase == "moving" then
			if chunk.times > 0 then
				pieces += 1
			else
				whole += 1
			end
		end
	end
	return whole, pieces
end

-- Unanchors resting chunks that might have leant on something in this box. Their new fall is on `cause`.
function DestructionChunks.WakeNear(low: Vector3, high: Vector3, cause: Cause?, except: Chunk?)
	local margin = Vector3.one * settings.wakeMargin
	low, high = low - margin, high + margin
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { rubbleFolder() }
	local seen: { [Chunk]: boolean } = {}
	for _, part in workspace:GetPartBoundsInBox(CFrame.new((low + high) / 2), high - low, params) do
		local chunk = if part.Parent then byModel[part.Parent :: Instance] else nil
		if chunk and chunk ~= except and not seen[chunk] then
			seen[chunk] = true
			if chunk.phase == "resting" and not chunk.litter then
				-- Nobody behind the wake (a pane that just gave way): whoever brought it down stays.
				if cause then
					chunk.fall.cause = cause
				end
				wake(chunk)
			end
		end
	end
	-- Small pieces cannot be queried.
	for _, chunk in table.clone(chunks) do
		if chunk.litter and chunk ~= except then
			local at = chunk.root.Position
			if
				at.X > low.X
				and at.X < high.X
				and at.Y > low.Y
				and at.Y < high.Y + 1
				and at.Z > low.Z
				and at.Z < high.Z
			then
				wake(chunk)
			end
		end
	end
end

-- A piece of rubble that lands where the server planned it and lies there: one block, resting from the start.
-- A blast or a lost floor can move it like any chunk, but it is never cut into more.
function DestructionChunks.Lay(structure: string, part: BasePart, solid: boolean, cause: Cause?): Chunk?
	local size = part.Size
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = solid, solid, false
	part.CastShadow = solid
	local item: Item = {
		x = -size.X / 2,
		y = -size.Y / 2,
		z = -size.Z / 2,
		sx = size.X,
		sy = size.Y,
		sz = size.Z,
		part = part,
		solid = true,
	}
	local chunk = create(
		structure,
		{ original = 1, parts = 1 },
		{ item },
		part.CFrame,
		0,
		RubbleDamage.newFall(cause)
	)
	if not chunk then
		return nil
	end
	chunk.debris = true
	chunk.litter = not solid
	chunk.times = breaking.maxTimes
	chunk.outside = false
	chunk.phase = "resting"
	chunk.firmAt = math.huge
	weld(chunk)
	physical(chunk, settings.friction, 1)
	return chunk
end

-- Takes a lying piece out of the world, waking what rested on it.
function DestructionChunks.Remove(chunk: Chunk)
	if chunk.gone then
		return
	end
	local low, high = DestructionChunks.extentOf(chunk)
	destroy(chunk)
	DestructionChunks.WakeNear(low, high + Vector3.yAxis, chunk.fall.cause)
end

-- Parts that go away as crumbs: they fade on the client.
local function crumble(budget: DestructionBody.Budget, list: { Item }, group: { Item }, origin: CFrame)
	local box = ChunkPlan.bounds(group :: any)
	local mat = DestructionBody.matOf(group[1].part)
	local cframe, size = DestructionBody.world(origin, box)
	send("crumbs", { position = cframe.Position, size = size, mat = mat, seed = nextId + #group })
	for _, item in group do
		DestructionBody.remove(budget, list, item)
	end
end

local function solidsOf(list: { Item }): { Item }
	local solids = {}
	for _, item in list do
		if item.solid then
			table.insert(solids, item)
		end
	end
	return solids
end

-- Only voxels that collide can carry a chunk: one made of details alone would fall through the ground.
local function split(list: { Item }): ({ Item }, { Item })
	local core: { Item }, others: { Item } = {}, {}
	for _, item in list do
		table.insert(if item.solid and item.part.CanCollide then core else others, item)
	end
	return core, others
end

-- Large details (deck plates, grilles) are seen, so as rubble they block too. Box-shaped ones are cut and broken
-- like walls.
local function harden(group: { Item })
	for _, item in group do
		local part = item.part
		local size = part.Size
		if
			part.CanCollide
			or part.Transparency >= 1
			or size.X * size.Y * size.Z < breaking.solidDetail
			or DestructionBody.material(DestructionBody.matOf(part)).pane
		then
			continue
		end
		part.CanCollide, part.CanQuery = true, true
		-- Only a block that lies along the structure's axes fills its box; anything else is kept whole.
		if
			part:IsA("Part")
			and part.Shape == Enum.PartType.Block
			and math.abs(item.sx * item.sy * item.sz - size.X * size.Y * size.Z) < 0.05
		then
			item.solid = true
		end
	end
end

-- A stair is walked on through an invisible wedge. Rubble must be what it looks like: the wedge goes, and the
-- steps it stood for become solid themselves.
local function solidify(budget: DestructionBody.Budget, list: { Item }, group: { Item })
	local stairs: { [Instance]: boolean } = {}
	for _, item in table.clone(group) do
		if DestructionBody.matOf(item.part) == "collider" then
			stairs[item.part.Parent :: Instance] = true
			if group ~= list then
				table.remove(group, table.find(group, item) :: number)
			end
			DestructionBody.remove(budget, list, item)
		end
	end
	for _, item in group do
		if item.solid and stairs[item.part.Parent :: Instance] then
			item.part.CanCollide = true
			item.part.CanQuery = true
		end
	end
	harden(group)
end

-- Details travel with the group nearest to them.
local function adopt(groups: { { Item } }, others: { Item })
	local boxes = {}
	for i, group in groups do
		boxes[i] = ChunkPlan.bounds(group :: any)
	end
	for _, item in others do
		local best, nearest = 1, math.huge
		for i, b in boxes do
			local x = math.max(b.x - (item.x + item.sx / 2), 0, item.x + item.sx / 2 - b.x - b.sx)
			local y = math.max(b.y - (item.y + item.sy / 2), 0, item.y + item.sy / 2 - b.y - b.sy)
			local z = math.max(b.z - (item.z + item.sz / 2), 0, item.z + item.sz / 2 - b.z - b.sz)
			local d = x * x + y * y + z * z
			if d < nearest then
				best, nearest = i, d
			end
		end
		table.insert(groups[best], item)
	end
end

-- A cut-off group of a structure or chunk becomes a chunk of its own, or crumbs. Returns the chunk. It goes on
-- with `from`, the fall of the chunk it came off, or a new one naming who shot it loose.
function DestructionChunks.FromItems(
	structure: string,
	budget: DestructionBody.Budget,
	list: { Item },
	group: { Item },
	origin: CFrame,
	storey: number,
	velocity: Vector3,
	from: RubbleDamage.Fall
): Chunk?
	solidify(budget, list, group)
	if #group == 0 then
		return nil
	end
	if #(split(group)) == 0 or ChunkPlan.isCrumb(ChunkPlan.bounds(group :: any), settings.crumbSize) then
		crumble(budget, list, group, origin)
		return nil
	end
	for _, item in group do
		local index = table.find(list, item)
		if index then
			table.remove(list, index)
		end
	end
	local chunk = create(structure, budget, group, origin, storey, RubbleDamage.fork(from, 0))
	if chunk and velocity.Magnitude < 1 then
		wake(chunk)
	elseif chunk then
		release(chunk, false)
		chunk.fall.volume = chunk.volume
		chunk.root.AssemblyLinearVelocity = velocity
	end
	return chunk
end

-- A sign that lost its wall: one piece that goes from `from` (its middle on the wall) to `goal` (lying on the
-- ground). Nothing can stand behind it or be stopped by it: neither shots nor players meet it.
function DestructionChunks.DropSign(
	structure: string,
	budget: DestructionBody.Budget,
	items: { Item },
	origin: CFrame,
	storey: number,
	from: CFrame,
	goal: CFrame,
	seconds: number,
	cause: Cause?
)
	for _, item in items do
		item.part.Anchored = true
		item.part.CanCollide, item.part.CanQuery, item.part.CanTouch = false, false, false
	end
	local chunk = create(structure, budget, items, origin, storey, RubbleDamage.newFall(cause))
	if not chunk then
		return
	end
	chunk.phase = "resting"
	chunk.firmAt = math.huge
	local parts = {}
	for _, item in items do
		table.insert(parts, { part = item.part, at = from:ToObjectSpace(item.part.CFrame) })
	end
	chunk.sign = {
		parts = parts,
		from = from,
		goal = goal,
		began = time(),
		seconds = seconds,
		check = 0,
		down = false,
	}
end

-- The boxes of the signs that are down or on their way, for the next one to keep clear of.
function DestructionChunks.SignGoals(): { CFrame }
	local goals = {}
	for _, chunk in chunks do
		if chunk.sign then
			table.insert(goals, chunk.sign.goal)
		end
	end
	return goals
end

local function pose(laying: Laying, frameNow: CFrame)
	for _, one in laying.parts do
		if one.part.Parent then
			one.part.CFrame = frameNow * one.at
		end
	end
end

local function signStep(chunk: Chunk, laying: Laying)
	local now = time()
	if not laying.down then
		local a = math.clamp((now - laying.began) / laying.seconds, 0, 1)
		-- Away from the wall early, down and over like something falling.
		local out, down = a * (2 - a), a * a
		local from, goal = laying.from.Position, laying.goal.Position
		local at = Vector3.new(
			from.X + (goal.X - from.X) * out,
			from.Y + (goal.Y - from.Y) * down,
			from.Z + (goal.Z - from.Z) * out
		)
		pose(laying, laying.from:Lerp(laying.goal, down).Rotation + at)
		if a >= 1 then
			laying.down = true
			laying.check = now + 1
			send("impact", { position = goal, size = 4, mat = DestructionBody.matOf(chunk.root), speed = 30 })
		end
		return
	end
	if now < laying.check then
		return
	end
	laying.check = now + 1
	-- The floor under it may have gone since.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { rubbleFolder() }
	params.CollisionGroup = DestructionGuards.rubble
	params.RespectCanCollide = true
	local at = laying.goal.Position
	if workspace:Raycast(at, -Vector3.yAxis * 2, params) then
		return
	end
	local below = workspace:Raycast(at, -Vector3.yAxis * 500, params)
	if not below then
		lost += 1
		DestructionBody.adjust(chunk.budget, -#chunk.items)
		destroy(chunk)
		return
	end
	local drop = at.Y - below.Position.Y - 0.5
	laying.from, laying.goal = laying.goal, laying.goal - Vector3.yAxis * drop
	for _, one in laying.parts do
		one.at = laying.from:ToObjectSpace(one.part.CFrame)
	end
	laying.began, laying.down = now, false
	laying.seconds = math.clamp(math.sqrt(2 * math.max(drop, 0) / Config.sign.fallGravity), 0.1, 1.5)
end

-- After a cut: separate what is no longer connected.
local function regroup(chunk: Chunk)
	if #chunk.items == 0 then
		destroy(chunk)
		return
	end
	local solids, others = split(chunk.items)
	local groups = ChunkPlan.components(solids :: any)
	local origin = frame(chunk)
	local velocity = chunk.root.AssemblyLinearVelocity
	if #groups > 1 then
		local parts: { { Item } } = {}
		for i, group in groups do
			parts[i] = {}
			for _, index in group do
				table.insert(parts[i], solids[index])
			end
		end
		adopt(parts, others)
		table.sort(parts, function(a: { Item }, b: { Item })
			return #a > #b
		end)
		for i = 2, #parts do
			DestructionChunks.FromItems(
				chunk.structure,
				chunk.budget,
				chunk.items,
				parts[i],
				origin,
				chunk.storey,
				velocity,
				chunk.fall
			)
		end
	end
	if
		#(split(chunk.items)) == 0
		or ChunkPlan.isCrumb(ChunkPlan.bounds(chunk.items :: any), settings.crumbSize)
	then
		if #chunk.items > 0 then
			crumble(chunk.budget, chunk.items, table.clone(chunk.items), origin)
		end
		destroy(chunk)
		return
	end
	-- The old root may be gone: rebuild from a surviving part, keeping the same space.
	local rooted = false
	for _, item in chunk.items do
		rooted = rooted or item.part == chunk.root
	end
	if not rooted then
		local root = chooseRoot(chunk.items) :: BasePart
		chunk.offset = root.CFrame:ToObjectSpace(origin)
		chunk.root = root
	end
	if not chunk.welded then
		chunk.model.PrimaryPart = chunk.root
		return
	end
	weld(chunk)
	physical(chunk, settings.friction, 1)
	if chunk.phase == "moving" then
		chunk.root.AssemblyLinearVelocity = velocity
	elseif chunk.phase == "resting" then
		wake(chunk)
	end
end

function DestructionChunks.Near(position: Vector3, radius: number): { Chunk }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { rubbleFolder() }
	local found: { Chunk }, seen: { [Chunk]: boolean } = {}, {}
	for _, part in workspace:GetPartBoundsInRadius(position, radius, params) do
		local chunk = if part.Parent then byModel[part.Parent :: Instance] else nil
		if chunk and not seen[chunk] then
			seen[chunk] = true
			table.insert(found, chunk)
		end
	end
	return found
end

-- A blast at a world position, applied where the chunk is now. Whoever shoots resting rubble answers for what
-- falls next; a chunk already on its way down stays with the player who brought it down.
function DestructionChunks.Cut(
	chunk: Chunk,
	position: Vector3,
	radius: number,
	power: number,
	seed: number,
	cause: Cause?
)
	if chunk.gone or chunk.debris or chunk.sign then
		return
	end
	local origin = frame(chunk)
	local low, high = DestructionChunks.extentOf(chunk)
	local cut: DestructionBody.Cut =
		{ centre = origin:PointToObjectSpace(position), radius = radius, power = power, seed = seed }
	if DestructionBody.cut(chunk.budget, chunk.items, origin, cut, {}) then
		if chunk.phase == "resting" then
			chunk.fall.cause = cause
		end
		regroup(chunk)
		DestructionChunks.WakeNear(low, high, cause, chunk)
	end
end

-- Inside the work below: goes on next frame once this frame's time is used up.
local function breathe()
	if os.clock() > workDeadline then
		coroutine.yield()
	end
end

local function lookOf(part: BasePart): string
	local c = part.Color
	return `{DestructionBody.matOf(part)}|{c:ToHex()}|{part.Material.Name}|{part.MaterialVariant}|{part.Transparency}|`
		.. `{part.Reflectance}|{part.CanCollide}|{part.CanQuery}|{part.CastShadow}`
end

-- Joins voxels that look the same and share a whole face: the same shape and look with fewer parts.
local function simplify(budget: DestructionBody.Budget, list: { Item }, origin: CFrame): boolean
	local alike: { [string]: { Item } } = {}
	for _, item in list do
		if item.solid and #item.part:GetChildren() == 0 then
			local look = lookOf(item.part)
			local bucket = alike[look] or {}
			alike[look] = bucket
			table.insert(bucket, item)
		end
	end
	local changed = false
	for _, bucket in alike do
		local boxes = if #bucket > 1 then VoxelCut.merge(bucket :: any) else bucket :: any
		if #boxes == #bucket then
			continue
		end
		changed = true
		-- Untouched boxes come back as the items themselves; joined ones take over the part of a joined item.
		local free: { [Item]: boolean } = {}
		for _, item in bucket do
			free[item] = true
		end
		local joined: { VoxelCut.Box } = {}
		for _, b in boxes do
			if free[b] then
				free[b] = nil
			else
				table.insert(joined, b)
			end
		end
		for item in free do
			local b = table.remove(joined)
			if b then
				item.x, item.y, item.z, item.sx, item.sy, item.sz = b.x, b.y, b.z, b.sx, b.sy, b.sz
				local cframe, size = DestructionBody.world(origin, b)
				item.part.Size = size
				item.part.CFrame = cframe
			else
				DestructionBody.remove(budget, list, item)
			end
		end
	end
	return changed
end

-- Takes the failing items of a structure and turns them into waiting chunks. Nothing disappears: the parts
-- are only moved into chunk models, split where too big, and trimmed where solids overlap. One storey at a
-- time, lowest first, so the bottom falls right away; what is not cut up yet still stands.
local function prepareStorey(
	structure: string,
	budget: DestructionBody.Budget,
	origin: CFrame,
	items: { Item },
	storeys: { [Item]: number },
	standing: { Item },
	seed: number,
	cause: Cause?,
	limit: number, -- chunks this storey may make
	centre: Vector3,
	radius: number, -- of the section
	fallAt: (storey: number) -> number,
	down: number? -- the lowest storey that fell as a whole
)
	local list = table.clone(items)
	solidify(budget, list, list)
	-- Trim what overlaps something that stays, or physics would fling the chunk.
	for _, item in table.clone(list) do
		breathe()
		if not item.solid or not item.part.CanCollide then
			continue
		end
		for _, other in standing do
			if ChunkPlan.overlaps(item, other) and other.part.CanCollide then
				local rest = ChunkPlan.subtract(item, other)
				if not DestructionBody.affordable(budget, #rest - 1) then
					DestructionBody.refuse()
				else
					local storey = storeys[item]
					for _, new in DestructionBody.replace(budget, list, item, origin, rest, {}, nil) do
						storeys[new] = storey
					end
				end
				break
			end
		end
	end
	-- Split what is too big for one chunk. Unaffordable: keep it whole, never delete it.
	for _, item in table.clone(list) do
		breathe()
		if not item.solid or DestructionBody.material(DestructionBody.matOf(item.part)).pane then
			continue
		end
		local max = settings.maxSize
		if item.sx <= max[1] and item.sy <= max[2] and item.sz <= max[3] then
			continue
		end
		local kept, broken = ChunkPlan.tileWithin(
			item,
			max,
			seed,
			Config.rimWidth,
			function(added: number): boolean
				return DestructionBody.affordable(budget, added)
			end
		)
		if not (kept and broken) then
			DestructionBody.refuse()
		else
			local storey = storeys[item]
			for _, new in DestructionBody.replace(budget, list, item, origin, kept, broken, nil) do
				storeys[new] = storey
			end
		end
	end
	local solids, others = split(list)
	if #solids == 0 then
		if #others > 0 then
			crumble(budget, list, others, origin)
		end
		return
	end
	local levels = {}
	for i, item in solids do
		levels[i] = storeys[item] or 0
	end
	local groups: { { Item } } = {}
	for i, group in ChunkPlan.group(solids :: any, levels, settings.maxSize, limit, breathe) do
		groups[i] = {}
		for _, index in group do
			table.insert(groups[i], solids[index])
		end
	end
	adopt(groups, others)
	for _, group in groups do
		breathe()
		if ChunkPlan.isCrumb(ChunkPlan.bounds(group :: any), settings.crumbSize) then
			crumble(budget, list, group, origin)
			continue
		end
		local storey = math.huge
		for _, item in group do
			storey = math.min(storey, storeys[item] or 0)
		end
		simplify(budget, group, origin)
		local chunk = create(structure, budget, group, origin, storey, RubbleDamage.newFall(cause))
		if chunk then
			chunk.breakUp = true
			chunk.collapse = down ~= nil
			chunk.crush = storey == down
			chunk.centre = centre
			local out = (chunk.root.Position - centre) * Vector3.new(1, 0, 1)
			chunk.outside = out.Magnitude > radius * breaking.outside
			chunk.releaseAt = fallAt(storey)
		end
	end
end

local function prepare(
	structure: string,
	budget: DestructionBody.Budget,
	origin: CFrame,
	items: { Item },
	storeys: { [Item]: number },
	standing: { Item },
	seed: number,
	cause: Cause?,
	down: number?
)
	local levels: { number }, carries: { boolean } = {}, {}
	local total = 0
	local lowest = math.huge
	for i, item in items do
		levels[i] = storeys[item] or 0
		carries[i] = item.solid and item.part.CanCollide
		if carries[i] then
			total += item.sx * item.sy * item.sz
			lowest = math.min(lowest, levels[i])
		end
	end
	local limit = ChunkRules.budget((movingCount()), settings)
	local box = ChunkPlan.bounds(items :: any)
	local centre = origin:PointToWorldSpace(Vector3.new(box.x + box.sx / 2, box.y, box.z + box.sz / 2))
	local first: number? = nil
	local function fallAt(storey: number): number
		local now = time()
		first = first or now
		return ChunkRules.releaseAt(now, first :: number, storey - lowest, settings.storeyDelay)
	end
	for _, batch in ChunkPlan.batches(levels, carries) do
		local storey: { Item }, volume = {}, 0
		for _, index in batch do
			local item = items[index]
			table.insert(storey, item)
			if carries[index] then
				volume += item.sx * item.sy * item.sz
			end
		end
		local share = math.max(math.floor(limit * volume / math.max(total, 1)), 1)
		prepareStorey(
			structure,
			budget,
			origin,
			storey,
			storeys,
			standing,
			seed,
			cause,
			share,
			centre,
			math.max(box.sx, box.sz) / 2,
			fallAt,
			down
		)
	end
end

-- Starts turning a failing section into chunks. The lowest ones fall as soon as they are cut out; whatever is
-- not cut out yet stands, solid.
function DestructionChunks.Prepare(
	structure: string,
	budget: DestructionBody.Budget,
	origin: CFrame,
	items: { Item },
	storeys: { [Item]: number },
	standing: { Item },
	seed: number,
	cause: Cause?,
	down: number?
)
	local thread = coroutine.create(function()
		prepare(structure, budget, origin, items, storeys, standing, seed, cause, down)
	end)
	table.insert(work, { structure = structure, thread = thread })
end

-- A hit while a section is being cut up: applied once its chunks exist.
function DestructionChunks.HitLater(
	position: Vector3,
	radius: number,
	power: number,
	seed: number,
	cause: Cause?
)
	if #work > 0 then
		table.insert(late, {
			position = position,
			radius = radius,
			power = power,
			seed = seed,
			cause = cause,
			after = nextId,
		})
	end
end

local function runWork(deadline: number)
	workDeadline = deadline
	while #work > 0 and os.clock() < deadline do
		local thread = work[1].thread
		local ok, problem = coroutine.resume(thread)
		if not ok then
			warn(`destruction: a collapse failed: {problem}\n{debug.traceback(thread)}`)
		end
		if coroutine.status(thread) == "dead" then
			table.remove(work, 1)
		end
	end
	if #work > 0 or #late == 0 then
		return
	end
	local hits = late
	late = {}
	for _, hit in hits do
		for _, chunk in DestructionChunks.Near(hit.position, hit.radius * Config.radiusScaleMax) do
			-- Older chunks took this hit at once.
			if chunk.id > hit.after then
				DestructionChunks.Cut(chunk, hit.position, hit.radius, hit.power, hit.seed, hit.cause)
			end
		end
	end
end

-- Resting chunks are rebuilt from fewer parts, so that later collapses still have parts to break with. Near the
-- limit their loose trimmings go too.
local compacted: { [Chunk]: number } = setmetatable({}, { __mode = "k" }) :: any
local stripped: { [Chunk]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function compact(deadline: number)
	local tight = DestructionBody.extraParts() >= Config.maxExtraParts * Config.stripAt
	local done = 0
	for _, chunk in chunks do
		if chunk.phase ~= "resting" or not chunk.welded then
			continue
		end
		local strip = tight and not stripped[chunk]
		if compacted[chunk] == #chunk.items and not strip then
			continue
		end
		if done > 0 and os.clock() > deadline then
			return
		end
		done += 1
		local origin = frame(chunk)
		chunk.welds:ClearAllChildren()
		if strip then
			stripped[chunk] = true
			for _, item in table.clone(chunk.items) do
				if not item.part.CanCollide and item.part ~= chunk.root then
					DestructionBody.remove(chunk.budget, chunk.items, item)
				end
			end
		end
		simplify(chunk.budget, chunk.items, origin)
		if not chunk.root.Parent then
			chunk.root = chooseRoot(chunk.items) :: BasePart
		end
		chunk.offset = chunk.root.CFrame:ToObjectSpace(origin)
		weld(chunk)
		compacted[chunk] = #chunk.items
		if done >= 4 then
			return
		end
	end
end

local function contacts(chunk: Chunk, moving: { Instance }): (boolean, boolean, boolean)
	-- Invisible guards are never support: a chunk resting on one would seem to hang in the air.
	local guards = DestructionGuards.folder()
	if guards then
		moving = table.clone(moving)
		table.insert(moving, guards)
	end
	-- Nor are players: rubble must not come to rest on somebody's head.
	local people: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(people, player.Character)
		end
	end
	moving = table.move(people, 1, #people, #moving + 1, table.clone(moving))
	-- The lowest colliding parts are the ones that can be standing on something.
	local lowest: { { any } } = {}
	for _, item in chunk.items do
		if item.part.CanCollide then
			local low = extent(item.part)
			table.insert(lowest, { low.Y, item.part })
		end
	end
	table.sort(lowest, function(a: { any }, b: { any })
		return a[1] < b[1]
	end)
	local still = RaycastParams.new()
	still.FilterType = Enum.RaycastFilterType.Exclude
	still.FilterDescendantsInstances = moving
	still.CollisionGroup = DestructionGuards.rubble
	still.RespectCanCollide = true
	local any = RaycastParams.new()
	any.FilterType = Enum.RaycastFilterType.Exclude
	table.insert(people, chunk.model)
	if guards then
		table.insert(people, guards)
	end
	any.FilterDescendantsInstances = people
	any.CollisionGroup = DestructionGuards.rubble
	any.RespectCanCollide = true
	local contact, anyContact = false, false
	local down = -Vector3.yAxis * 0.5
	for i = 1, math.min(#lowest, 8) do
		local part = lowest[i][2] :: BasePart
		local size = (part.Size - Vector3.one * 0.2):Max(Vector3.one * 0.1)
		if workspace:Blockcast(part.CFrame, size, down, still) then
			contact, anyContact = true, true
			break
		end
		anyContact = anyContact or workspace:Blockcast(part.CFrame, size, down, any) ~= nil
	end
	-- A block cast misses what it already overlaps: a part wedged into its support still counts.
	if not contact then
		local touch = OverlapParams.new()
		touch.FilterType = Enum.RaycastFilterType.Exclude
		touch.FilterDescendantsInstances = still.FilterDescendantsInstances
		touch.CollisionGroup = DestructionGuards.rubble
		touch.RespectCanCollide = true
		for i = 1, math.min(#lowest, 8) do
			local part = lowest[i][2] :: BasePart
			if #workspace:GetPartBoundsInBox(part.CFrame - Vector3.yAxis * 0.2, part.Size, touch) > 0 then
				contact, anyContact = true, true
				break
			end
		end
	end
	-- Is there open space below any corner of it?
	local low, high = DestructionChunks.extentOf(chunk)
	local room = false
	for _, x in { low.X + 0.5, high.X - 0.5 } do
		for _, z in { low.Z + 0.5, high.Z - 0.5 } do
			local hit = workspace:Raycast(
				Vector3.new(x, low.Y + 0.2, z),
				-Vector3.yAxis * (settings.minDrop + 0.2),
				any
			)
			room = room or hit == nil
		end
	end
	return contact, anyContact, room
end

-- Cut away whatever ended up in a portal front or a spawn.
local function clearGuards(chunk: Chunk): boolean
	local low, high = DestructionChunks.extentOf(chunk)
	local changed = false
	local origin = frame(chunk)
	for _, volume in DestructionGuards.volumes() do
		if not DestructionGuards.near(volume, low, high) then
			continue
		end
		local function classify(x: number, y: number, z: number): number
			return if DestructionGuards.contains(volume, origin:PointToWorldSpace(Vector3.new(x, y, z)))
				then 1
				else 0
		end
		for _, item in table.clone(chunk.items) do
			if not item.solid then
				if DestructionGuards.contains(volume, item.part.Position) then
					DestructionBody.remove(chunk.budget, chunk.items, item)
					changed = true
				end
				continue
			end
			local bounds = {
				x0 = item.x,
				y0 = item.y,
				z0 = item.z,
				x1 = item.x + item.sx,
				y1 = item.y + item.sy,
				z1 = item.z + item.sz,
			}
			local kept, _, removed = VoxelCut.cut(item, bounds, classify, Config.cutUnit)
			if removed > 0 then
				DestructionBody.replace(chunk.budget, chunk.items, item, origin, kept, {}, nil)
				changed = true
			end
		end
	end
	return changed
end

-- Ways through that nothing may come to lie in (jagged walls), by structure.
type Lane = { structure: string, frame: CFrame, half: Vector3 }
local lanes: { Lane } = {}

local function inLane(chunk: Chunk, lane: Lane): boolean
	for _, item in chunk.items do
		local at = lane.frame:ToObjectSpace(item.part.CFrame)
		local r, u, l, s = at.RightVector, at.UpVector, at.LookVector, item.part.Size / 2
		if
			math.abs(at.X)
				< lane.half.X + math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z - 0.05
			and math.abs(at.Y) < lane.half.Y + math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z - 0.05
			and math.abs(at.Z)
				< lane.half.Z + math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z - 0.05
		then
			return true
		end
	end
	return false
end

-- What has just come to lie in a way through goes, after it has done its falling.
local function clearLanes(chunk: Chunk)
	for _, lane in lanes do
		if not chunk.litter and not chunk.sign and inLane(chunk, lane) then
			task.defer(DestructionChunks.Remove, chunk)
			return
		end
	end
end

function DestructionChunks.KeepClear(structure: string, frame: CFrame, size: Vector3)
	table.insert(lanes, { structure = structure, frame = frame, half = size / 2 })
	for _, chunk in table.clone(chunks) do
		if chunk.phase == "resting" then
			clearLanes(chunk)
		end
	end
end

local function rest(chunk: Chunk)
	chunk.phase = "resting"
	RubbleDamage.stop(chunk.fall)
	chunk.root.AssemblyLinearVelocity = Vector3.zero
	chunk.root.AssemblyAngularVelocity = Vector3.zero
	lift(chunk)
	chunk.root.Anchored = true
	clearLanes(chunk)
	-- Written once more after anchoring, a hair off, so that clients get exactly this pose and not the last
	-- one that physics happened to send.
	chunk.root.CFrame += Vector3.yAxis * 0.001
	chunk.model:SetAttribute("Moving", nil)
	chunk.firmAt = time() + breaking.firmSeconds
	if chunk.slippery then
		chunk.slippery = false
		physical(chunk, settings.friction, 1)
	end
	-- Large details (deck plates, grilles) lie there to be seen, so from here on they block like the rest.
	for _, item in chunk.items do
		local part = item.part
		if
			not part.CanCollide
			and part.Transparency < 1
			and item.sx * item.sy * item.sz >= breaking.solidDetail
		then
			part.CanCollide, part.CanQuery = true, true
		end
	end
	if clearGuards(chunk) then
		send(
			"impact",
			{ position = chunk.root.Position, size = 4, mat = DestructionBody.matOf(chunk.root), speed = 0 }
		)
		chunk.exempt = false
		regroup(chunk)
	end
end

-- Where a falling chunk touches down first: its lowest corner.
local function contactOf(chunk: Chunk): Vector3
	local lowest: Vector3? = nil
	for _, item in chunk.items do
		if not item.part.CanCollide then
			continue
		end
		local corner = lowestCorner(item.part)
		if not lowest or corner.Y < lowest.Y then
			lowest = corner
		end
	end
	return lowest or chunk.root.Position
end

-- Limits and patience while it moves: pieces may scatter faster than whole chunks, and settle sooner.
local pieceRules: ChunkRules.Rules = table.clone(settings) :: any
for _, from in { breaking.motion :: any, breaking } do
	for _, key in
		{
			"maxSideSpeed",
			"maxUpSpeed",
			"maxFallSpeed",
			"maxSpin",
			"restSeconds",
			"restSpeed",
			"restSpin",
			"forceRestSeconds",
			"giveUpSeconds",
			"giveUpSpeed",
		}
	do
		(pieceRules :: any)[key] = from[key] or (pieceRules :: any)[key]
	end
end

-- Breaks a chunk that just landed into pieces, using its own parts. All of them move on from here, solid.
local function shatter(chunk: Chunk, speed: number, count: number, fine: boolean, ragged: boolean)
	local budget, origin = chunk.budget, frame(chunk)
	for _, item in table.clone(chunk.items) do
		if DestructionBody.material(DestructionBody.matOf(item.part)).pane then
			DestructionBody.remove(budget, chunk.items, item)
		end
	end
	local core, others = split(chunk.items)
	-- One that cannot be broken stays whole and counts as broken, or it would wait for its break for ever.
	local function whole()
		chunk.times = breaking.maxTimes
		regroup(chunk)
	end
	if #core == 0 then
		whole()
		return
	end
	local contact = contactOf(chunk)
	local at = origin:PointToObjectSpace(contact)
	local paint: { boolean } = {}
	for i, item in core do
		paint[i] = DestructionBody.material(DestructionBody.matOf(item.part)).inner ~= nil
			and not item.part:GetAttribute("OwnColour")
	end
	local function plan(pieces: number, finely: boolean): Shatter.Plan?
		local made = Shatter.plan(
			core :: any,
			{ at.X, at.Y, at.Z },
			pieces,
			finely,
			paint,
			breaking,
			chunk.id,
			finely and ragged
		)
		return if DestructionBody.affordable(budget, made.parts - #core) then made else nil
	end
	local made = plan(count, fine)
	if not made then
		table.clear(paint)
		made = plan(2, false)
	end
	if not made or #made.pieces < 2 then
		whole()
		return
	end

	local old = chunk.root
	local middle, velocity, spin =
		old.AssemblyCenterOfMass, old.AssemblyLinearVelocity, old.AssemblyAngularVelocity
	-- The old parts give way to the new ones in the same step.
	local groups: { { Item } } = {}
	local kept: { { VoxelCut.Box } }, broken: { { VoxelCut.Box } } = {}, {}
	local owners: { { { number } } } = {}
	for p, piece in made.pieces do
		groups[p] = {}
		for _, bit in piece.bits do
			if made.whole[bit.from] then
				table.insert(groups[p], core[bit.from])
				continue
			end
			kept[bit.from], broken[bit.from] = kept[bit.from] or {}, broken[bit.from] or {}
			owners[bit.from] = owners[bit.from] or { {}, {} }
			table.insert(if bit.broken then broken[bit.from] else kept[bit.from], bit.box)
			table.insert(owners[bit.from][if bit.broken then 2 else 1], p)
		end
	end
	for i, item in core do
		if kept[i] then
			local new = DestructionBody.replace(budget, chunk.items, item, origin, kept[i], broken[i], nil)
			for j, one in new do
				local first = owners[i][1]
				local p = if j <= #first then first[j] else owners[i][2][j - #first]
				table.insert(groups[p], one)
			end
		end
	end
	adopt(groups, others)

	local before = chunk.falling
	table.sort(groups, function(a: { Item }, b: { Item })
		return VoxelCut.volume(solidsOf(a) :: any) > VoxelCut.volume(solidsOf(b) :: any)
	end)
	local force = math.clamp(speed / breaking.fullSpeed, 0.4, 1)
	local times = chunk.times + 1
	for p, group in groups do
		local piece: Chunk? = chunk
		local fall = RubbleDamage.shard(chunk.fall)
		if p == 1 then
			-- The biggest one goes on as the chunk itself.
			chunk.items = group
			local root = chooseRoot(group) :: BasePart
			chunk.offset = root.CFrame:ToObjectSpace(origin)
			chunk.root = root
		else
			piece = create(chunk.structure, budget, group, origin, chunk.storey, fall)
		end
		if not piece then
			continue
		end
		piece.times = times
		piece.exempt = chunk.exempt
		piece.breakUp = false
		start(piece)
		piece.loose = true
		piece.woke = true -- the chunk it came from has done that
		weld(piece)
		piece.start = piece.root.CFrame
		piece.kicks = settings.maxKicks
		piece.slippery = true
		physical(piece, breaking.slipFriction, 1)
		local here = piece.root.AssemblyCenterOfMass
		local away = (here - contact) * Vector3.new(1, 0, 1)
		local angle = random:NextNumber(0, math.pi * 2)
		local side = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local direction = if away.Magnitude > 0.5 then (away.Unit + side * 0.5).Unit else side
		local weight =
			math.clamp((breaking.pieceVolume.medium / math.max(piece.volume, 1)) ^ 0.4, breaking.heavy, 1)
		local push = force * weight * random:NextNumber(0.5, 1)
		piece.root.AssemblyLinearVelocity = velocity
			+ spin:Cross(here - middle)
			+ before * Vector3.new(1, 0.3, 1) * breaking.keepSpeed
			+ direction * breaking.outward * push
			+ Vector3.yAxis * breaking.upward * push
		piece.root.AssemblyAngularVelocity = spin + random:NextUnitVector() * breaking.spin * push
		piece.last = Vector3.zero
	end
end

local function breakGlass(chunk: Chunk)
	local changed = false
	for _, item in table.clone(chunk.items) do
		if DestructionBody.material(DestructionBody.matOf(item.part)).pane then
			DestructionBody.remove(chunk.budget, chunk.items, item)
			changed = true
		end
	end
	if changed then
		regroup(chunk)
	end
end

-- For a chunk that will not stop by itself: set down on the first thing below that stands still.
local function place(chunk: Chunk, moving: { Instance }): boolean
	local skip = table.clone(moving)
	local guards = DestructionGuards.folder()
	if guards then
		table.insert(skip, guards)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.CollisionGroup = DestructionGuards.rubble
	params.RespectCanCollide = true
	local drop: number = math.huge
	for _, part in lowestParts(chunk, 8) do
		local size = (part.Size - Vector3.one * 0.2):Max(Vector3.one * 0.1)
		local hit = workspace:Blockcast(part.CFrame, size, -Vector3.yAxis * 500, params)
		if hit then
			drop = math.min(drop, hit.Distance)
		end
	end
	if drop == math.huge then
		return false
	end
	chunk.root.CFrame -= Vector3.yAxis * drop
	chunk.times = math.max(chunk.times, 1)
	chunk.impact = 0
	rest(chunk)
	return true
end

-- A slab left standing on its thin edge with nothing beside it looks like a wall that never fell: pushed over,
-- once.
local function tip(chunk: Chunk): boolean
	if chunk.tipped then
		return false
	end
	local low, high = DestructionChunks.extentOf(chunk)
	local size = high - low
	local thin = math.min(size.X, size.Z)
	if thin > settings.tipThickness or size.Y < math.max(settings.tipHeight, thin * 2.5) then
		return false
	end
	local across = if size.X < size.Z then Vector3.xAxis else Vector3.zAxis
	local centre = (low + high) / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { chunk.model }
	params.RespectCanCollide = true
	local right = workspace:Raycast(centre, across * (thin / 2 + 2), params)
	local left = workspace:Raycast(centre, -across * (thin / 2 + 2), params)
	if right and left then
		return false
	end
	local way = if right then -across elseif left then across elseif chunk.id % 2 == 0 then across else -across
	chunk.tipped = true
	chunk.stillFor = 0
	chunk.since = time()
	chunk.root.AssemblyAngularVelocity = Vector3.new(way.Z, 0, -way.X) * settings.tipSpin -- its top goes `way`
	chunk.root.AssemblyLinearVelocity = way * settings.tipSpin * size.Y / 2
	return true
end

local function watch(chunk: Chunk, delta: number, moving: { Instance }, deadline: number)
	local root = chunk.root
	local below = root.Parent ~= nil
		and root.Position.Y < math.max(Config.rubbleLostBelow, workspace.FallenPartsDestroyHeight + 20)
	-- Gone under the ground: put back on top of it. Rubble is never taken out of the match for that.
	if root.Parent and (below or time() >= chunk.sunkCheck) then
		chunk.sunkCheck = time() + settings.checkSeconds * 2
		local ground = DestructionGround.over(root.Position, if below then 2000 else settings.groundReach * 2)
		if ground and ground - root.Position.Y > settings.sunkDepth then
			root.CFrame += Vector3.yAxis * (ground - root.Position.Y)
			chunk.times = math.max(chunk.times, 1)
			chunk.impact = 0
			rest(chunk)
			return
		end
	end
	if not root.Parent or below then
		-- Only into the rifts or off the map, where there is no ground to put it on.
		lost += 1
		DestructionBody.adjust(chunk.budget, -#chunk.items)
		destroy(chunk)
		return
	end
	local velocity, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	local wasFalling = chunk.fall.state == "falling"
	RubbleDamage.advance(chunk.fall, chunk.volume, velocity.X, velocity.Y, velocity.Z, delta, RubbleRules)
	local hit = chunk.last.Y < -8 and velocity.Magnitude < chunk.last.Magnitude * 0.6
	local speed: number = chunk.last.Magnitude
	local before = chunk.last
	-- Sinking into a heap brakes a chunk bit by bit: that is a landing too, as hard as its fastest moment.
	if wasFalling and chunk.fall.state == "landing" and chunk.fall.peak >= breaking.speed then
		hit = true
		speed = if chunk.fall.peak > speed then chunk.fall.peak else speed
	end
	chunk.last = velocity
	local rules = if chunk.times > 0 then pieceRules else settings :: ChunkRules.Rules
	local x, y, z, turn, limited =
		ChunkRules.clampVelocity(velocity.X, velocity.Y, velocity.Z, spin.Magnitude, rules)
	if limited then
		root.AssemblyLinearVelocity = Vector3.new(x, y, z)
		root.AssemblyAngularVelocity = spin * turn
	end

	local moved = (root.Position - chunk.start.Position).Magnitude
	local slip = if chunk.times > 0 then breaking.slipSeconds else settings.breakupSeconds
	if chunk.slippery and time() - chunk.since > slip then
		chunk.slippery = false
		physical(chunk, settings.friction, 1)
	end
	if not chunk.woke and moved > settings.wakeMove then
		chunk.woke = true
		DestructionChunks.WakeNear(chunk.startLow, chunk.startHigh, chunk.fall.cause, chunk)
	end

	if hit and speed > settings.glassSpeed * 0.6 then
		if speed > chunk.impact then
			chunk.falling = before
		end
		chunk.impact = math.max(chunk.impact, speed)
	end
	if time() - chunk.since >= settings.hardSeconds and place(chunk, moving) then
		return
	end
	if chunk.times > 0 and chunk.slippery then
		return -- just broken: give it time to come apart
	end
	local still = velocity.Magnitude < rules.restSpeed and spin.Magnitude < rules.restSpin
	chunk.stillFor = if still then chunk.stillFor + delta else 0
	local age = time() - chunk.since
	if
		chunk.stillFor < rules.restSeconds
		and (age < rules.forceRestSeconds or velocity.Magnitude >= rules.forceRestSpeed)
	then
		return
	end
	if time() < chunk.nextCheck or os.clock() > deadline then
		return
	end
	chunk.nextCheck = time() + settings.checkSeconds
	local contact, anyContact, room = contacts(chunk, moving)
	local verdict = ChunkRules.restState({
		speed = velocity.Magnitude,
		spin = spin.Magnitude,
		contact = contact,
		anyContact = anyContact,
		dropped = chunk.start.Position.Y - root.Position.Y,
		room = room,
		stillFor = chunk.stillFor,
		age = age,
		kicks = chunk.kicks,
	}, rules)
	local fallen = chunk.start.Position.Y - root.Position.Y
	if
		verdict == "rest"
		and chunk.times == 0
		and (fallen >= breaking.sunk or chunk.collapse)
		and chunk.volume >= breaking.smallest
	then
		-- Came down between others without one hard blow: it does not stay whole either.
		chunk.impact, chunk.falling = breaking.speed, Vector3.zero
	elseif verdict == "rest" and chunk.impact == 0 then
		if not tip(chunk) then
			rest(chunk) -- otherwise `land` breaks it first
		end
	elseif verdict == "kick" or (not anyContact and chunk.stillFor >= rules.restSeconds) then
		-- Balanced on something, or held by a guard: push it off.
		chunk.kicks += 1
		chunk.stillFor = 0
		kick(chunk)
	end
end

local function nearestPlayer(position: Vector3): number
	local nearest = math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		if root then
			nearest = math.min(nearest, (root.Position - position).Magnitude)
		end
	end
	return nearest
end

-- Dust and splinters of a landing, on the clients.
local function feel(chunk: Chunk, speed: number)
	if chunk.volume >= breaking.smallest then
		send("impact", {
			position = contactOf(chunk),
			size = math.clamp(chunk.volume ^ (1 / 3), 2, 10),
			mat = DestructionBody.matOf(chunk.root),
			speed = speed,
			volume = chunk.volume,
			seed = chunk.id,
		})
	end
end

-- Deals with the chunks that hit something in an earlier step, so that they have hurt whom they hit as a whole:
-- those near players first, then the outside of the heap. At least one is done per frame, more if there is time.
-- With too many pieces in motion the others go on settling whole and break as soon as there is room.
local function land(deadline: number)
	local landed: { Chunk }, order: { [Chunk]: number }, fine: { [Chunk]: boolean } = {}, {}, {}
	for _, chunk in chunks do
		if chunk.phase == "moving" and chunk.impact > 0 then
			local distance = nearestPlayer(chunk.root.Position)
			table.insert(landed, chunk)
			fine[chunk] = chunk.outside or distance < breaking.nearPlayer
			order[chunk] = distance + (if chunk.outside then 0 else 1000)
		end
	end
	if #landed == 0 then
		return
	end
	table.sort(landed, function(a, b)
		return order[a] < order[b]
	end)
	local _, pieces = movingCount()
	local done, forced = 0, false
	for i, chunk in landed do
		-- One that only waits for room does not count, or the ones behind it would never get their turn.
		if done > 0 and os.clock() > deadline then
			return
		end
		local speed = chunk.impact
		local fallen = chunk.start.Position.Y - chunk.root.Position.Y
		local count = ChunkRules.pieces(
			chunk.volume,
			speed,
			chunk.times,
			fallen,
			fine[chunk],
			pieces,
			#landed - i + 1,
			breaking
		)
		if not chunk.felt then
			chunk.felt = true
			feel(chunk, speed)
			if chunk.slippery and chunk.times == 0 and count <= 0 then
				kick(chunk) -- or the storeys would only sink onto each other and stay a tower
			end
		end
		if count < 0 then
			-- Waited long enough: it breaks past the cap, or it would never come to rest. Only into as few
			-- pieces as it must, one chunk a frame, and never past twice the cap.
			if forced or time() - chunk.since < breaking.waitSeconds or pieces >= breaking.maxMoving * 2 then
				continue
			end
			forced = true
			local room = breaking.maxMoving - ChunkRules.needed(chunk.volume, breaking)
			count =
				ChunkRules.pieces(chunk.volume, speed, chunk.times, fallen, fine[chunk], room, 1, breaking)
		end
		done += 1
		chunk.impact = 0
		chunk.felt = false
		-- Glass gives way under a big piece, which then falls on instead of breaking there.
		if chunk.volume > Config.paneLandingVolume then
			local low, high = DestructionChunks.extentOf(chunk)
			local cause = chunk.fall.cause
			if DestructionPanes.breakIn(low - Vector3.yAxis, high, if cause then cause.who else nil) > 0 then
				DestructionChunks.WakeNear(low - Vector3.yAxis * 2, high, cause)
				continue
			end
		end
		if count > 1 then
			local scarce, reserve
			count, scarce, reserve =
				ChunkRules.allowance(count, DestructionBody.extraParts(), Config.maxExtraParts, breaking)
			local ragged = #landed <= breaking.raggedLandings
				and DestructionBody.extraParts() < Config.maxExtraParts * breaking.raggedBelow
			-- With only the reserve left, a piece is not broken a second time.
			if reserve and chunk.times > 0 then
				count = 0
			else
				shatter(chunk, speed, count, fine[chunk] and not scarce, ragged)
			end
			pieces += count
		elseif speed > settings.glassSpeed then
			breakGlass(chunk)
		end
	end
end

function DestructionChunks.Step(delta: number, deadline: number)
	local began = os.clock()
	runWork(began + (deadline - began) * Config.planShare)
	compact(began + (deadline - began) * Config.planShare)
	local now = time()
	-- Let waiting chunks go, lowest first; over the cap they wait, anchored and solid.
	local waiting: { Chunk }, times: { number } = {}, {}
	for _, chunk in chunks do
		if chunk.phase == "waiting" then
			table.insert(waiting, chunk)
			table.insert(times, chunk.releaseAt)
		end
	end
	for i, index in ChunkRules.due(times, now, (movingCount()), settings.maxMoving) do
		if i > 1 and os.clock() > deadline then
			break
		end
		local chunk = waiting[index]
		if chunk.gone then
			continue
		end
		if chunk.times > 0 and chunk.welded and embedded(chunk) then
			chunk.phase = "resting"
			clearLanes(chunk)
		else
			release(chunk, chunk.breakUp)
		end
	end
	land(deadline)
	firmUp(deadline)
	local still: { Instance } = {}
	for _, chunk in chunks do
		if chunk.phase == "moving" then
			table.insert(still, chunk.model)
		end
	end
	for _, chunk in table.clone(chunks) do
		if chunk.sign then
			signStep(chunk, chunk.sign)
		elseif chunk.phase == "moving" and not chunk.gone then
			watch(chunk, delta, still, deadline)
		end
	end
end

function DestructionChunks.OwnerOf(part: BasePart): Chunk?
	return if part.Parent then byModel[part.Parent :: Instance] else nil
end

function DestructionChunks.Moving(): { Chunk }
	local list = {}
	for _, chunk in chunks do
		if chunk.phase == "moving" then
			table.insert(list, chunk)
		end
	end
	return list
end

-- Removes every part within `radius`, whatever it is made of: only to free a buried player.
function DestructionChunks.Carve(position: Vector3, radius: number)
	for _, chunk in DestructionChunks.Near(position, radius) do
		DestructionChunks.Cut(chunk, position, radius, 100, chunk.id, chunk.fall.cause)
	end
end

function DestructionChunks.ResetStructure(id: string?)
	if id == nil then
		table.clear(late)
	end
	for i = #work, 1, -1 do
		if id == nil or work[i].structure == id then
			table.remove(work, i)
		end
	end
	for i = #lanes, 1, -1 do
		if id == nil or lanes[i].structure == id then
			table.remove(lanes, i)
		end
	end
	for _, chunk in table.clone(chunks) do
		if id == nil or chunk.structure == id then
			destroy(chunk)
		end
	end
end

function DestructionChunks.Stats(): { [string]: number }
	local stats = { preparing = #work, waiting = 0, moving = 0, resting = 0, parts = 0, lost = lost }
	for _, chunk in chunks do
		(stats :: any)[chunk.phase] += 1
		stats.parts += #chunk.items
	end
	return stats
end

function DestructionChunks.Start(sender: Send)
	send = sender
	DestructionGuards.start()
end

return DestructionChunks
