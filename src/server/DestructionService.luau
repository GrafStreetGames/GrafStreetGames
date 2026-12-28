--!strict
-- Server only: the one place that changes breakable geometry. Public: Start, Damage, HitSupport, SetEnabled,
-- ResetRound, OnSupportLost, OnPartBroken, Stats.
-- A section that loses its support falls at once, without a warning (decided in docs/GAME_DESIGN.md).
-- Deliberately outside the simulation step: src/simulation must not destroy instances.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Attach = require(ReplicatedStorage.Shared.Destruction.Attach)
local Breach = require(ReplicatedStorage.Shared.Destruction.Breach)
local ChunkPlan = require(ReplicatedStorage.Shared.Destruction.ChunkPlan)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionBody = require(script.Parent.DestructionBody)
local DestructionChunks = require(script.Parent.DestructionChunks)
local DestructionJagged = require(script.Parent.DestructionJagged)
local DestructionPanes = require(script.Parent.DestructionPanes)
local DestructionPlayers = require(script.Parent.DestructionPlayers)
local DestructionRubble = require(script.Parent.DestructionRubble)
local DestructionStrength = require(script.Parent.DestructionStrength)
local DestructionTidy = require(script.Parent.DestructionTidy)
local Remotes = require(ReplicatedStorage.Shared.Destruction.Remotes)
local RubbleDamage = require(ReplicatedStorage.Shared.Destruction.RubbleDamage)
local Rules = require(ReplicatedStorage.Shared.Config.Strength)
local Strength = require(ReplicatedStorage.Shared.Destruction.Strength)
local Support = require(ReplicatedStorage.Shared.Destruction.Support)
local VoxelCut = require(ReplicatedStorage.Shared.Destruction.VoxelCut)

type Item = DestructionBody.Item
type Cause = RubbleDamage.Cause
type PieceState = {
	model: Instance,
	class: Strength.Class,
	data: Support.Piece,
	solids: { Item }, -- axis-aligned blocks, cut by hits
	loose: { Item }, -- details, wedges and odd shapes: removed whole
	baseY: number,
	bounds: VoxelCut.Box, -- of its blocks when whole
}
type State = {
	id: string,
	model: Model,
	parent: Instance,
	backup: Model,
	origin: CFrame,
	kind: string,
	pieces: { [string]: PieceState },
	order: { PieceState },
	original: number,
	parts: number,
	queued: number,
	dirty: boolean,
	cause: Cause?, -- who changed it last: answers for what gives way next
	contacts: boolean, -- `ContactSupport`: blocks hang only on what they touch and name (Destruction/Attach)
	cutUnit: number?, -- `CutUnit`: the size of the steps a hole is cut in; chunks share this table
	touched: boolean, -- changed since it was loaded: a reset replaces only these
	gone: boolean, -- reset: ignore anything still waiting for it
	bars: { [number]: { BasePart } }, -- what destroyed pillars left standing, by storey
	holes: { DestructionTidy.Hole }, -- blasts whose slivers have not gone yet
	signs: { DestructionTidy.Sign }, -- its neon signs and the wall behind each
}
-- One blast, over all the pieces it cuts: its rubble is thrown once, when the last of them is done.
type Burst = DestructionRubble.Burst & { left: number }
type Job = {
	state: State?,
	piece: PieceState?,
	chunk: DestructionChunks.Chunk?, -- moves, so the hit is kept in world space
	position: Vector3,
	radius: number,
	power: number,
	seed: number,
	maxRank: number?, -- strongest class this cut may touch
	cause: Cause?,
	clear: VoxelCut.Box?, -- a doorway, in the structure's own space
	burst: Burst?,
	jagged: boolean?, -- the whole stretch of wall struck, the jagged way (DestructionJagged)
}

-- A doorway to open with a bite: which structure, and the box in its space.
export type Door = { model: Model, box: VoxelCut.Box }

local DestructionService = {}

local states: { [string]: State } = {}
local jobs: { Job } = {}
local nextSeed = 0
local event: RemoteEvent? = nil
local started = false
local enabled = true
local resetting = false
local again = false -- another reset was asked for while one ran
local afterReset = true -- what `enabled` goes back to
local round = 0

local function send(kind: string, payload: { [string]: any })
	if event then
		event:FireAllClients(kind, payload)
	end
end

local matOf = DestructionBody.matOf

-- A part's extent in the structure's local space.
local function localBox(origin: CFrame, part: BasePart): (number, number, number, number, number, number)
	local rel = origin:ToObjectSpace(part.CFrame)
	local r, u, b, s = rel.XVector, rel.YVector, rel.ZVector, part.Size
	local sx = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(b.X) * s.Z
	local sy = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(b.Y) * s.Z
	local sz = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(b.Z) * s.Z
	return rel.X - sx / 2, rel.Y - sy / 2, rel.Z - sz / 2, sx, sy, sz
end

local function volumeOf(solids: { Item }): number
	local total = 0
	for _, item in solids do
		if item.part.Transparency < 1 then
			total += item.sx * item.sy * item.sz
		end
	end
	return total
end

local function loadPiece(origin: CFrame, model: Instance): PieceState
	local solids: { Item }, loose: { Item }, baseY, count = {}, {}, math.huge, 0
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		count += 1
		local x, y, z, sx, sy, sz = localBox(origin, part)
		local block = part:IsA("Part") and part.Shape == Enum.PartType.Block
		if block and part:GetAttribute("Detail") ~= true then
			-- Snapped to half studs: removes CFrame rounding noise without moving a prop that sits on a half.
			local function snap(n: number): number
				return math.round(n * 2) / 2
			end
			local x0, y0, z0 = snap(x), snap(y), snap(z)
			local wx, wy, wz = snap(x + sx) - x0, snap(y + sy) - y0, snap(z + sz) - z0
			if wx > 0 and wy > 0 and wz > 0 then
				table.insert(
					solids,
					{ x = x0, y = y0, z = z0, sx = wx, sy = wy, sz = wz, part = part, solid = true }
				)
				baseY = math.min(baseY, y0)
				continue
			end
		end
		table.insert(loose, { x = x, y = y, z = z, sx = sx, sy = sy, sz = sz, part = part, solid = false })
	end
	local restsOn = {}
	for id in string.gmatch((model:GetAttribute("RestsOn") :: string?) or "", "[^,]+") do
		table.insert(restsOn, id)
	end
	local volume = volumeOf(solids)
	local role = (model:GetAttribute("Role") :: string?) or "wall"
	local class =
		Strength.classOf(model:GetAttribute("Strength"), role, model:GetAttribute("Unbreakable") == true)
	return {
		model = model,
		class = class,
		data = {
			id = (model:GetAttribute("PieceId") :: string?) or model.Name,
			role = role,
			storey = (model:GetAttribute("Storey") :: number?) or 0,
			intact = volume,
			remaining = volume,
			restsOn = restsOn,
			unbreakable = class == "unbreakable",
		},
		solids = solids,
		loose = loose,
		baseY = baseY,
		bounds = ChunkPlan.bounds(solids :: any),
	}
end

-- Studio joins touching parts that have the old studded surfaces, and a falling chunk would then drag standing
-- neighbours along. Removes every joint on the structure's parts, whatever a map was generated with.
local function unjoin(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			for _, joint in part:GetJoints() do
				if joint:IsA("JointInstance") then
					joint:Destroy()
				end
			end
		end
	end
end

local function load(model: Model): State?
	local id = model:GetAttribute("StructureId")
	local origin = model:GetAttribute("Origin")
	local parent = model.Parent
	if type(id) ~= "string" or typeof(origin) ~= "CFrame" or not parent then
		return nil
	end
	if states[id] then
		return states[id]
	end
	local pieces: { [string]: PieceState }, order: { PieceState }, count = {}, {}, 0
	unjoin(model) -- before the copy, so that a reset cannot bring joints back
	if DestructionJagged.is(id) then
		-- Broken faces and rubble keep the wall's own colour.
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part:SetAttribute("OwnColour", true)
			end
		end
	end
	local backup = model:Clone()
	for _, child in model:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("PieceId") then
			local piece = loadPiece(origin, child)
			pieces[piece.data.id] = piece
			table.insert(order, piece)
			count += #piece.solids + #piece.loose
		end
	end
	local state: State = {
		id = id,
		model = model,
		parent = parent,
		backup = backup,
		bars = {},
		origin = origin,
		kind = (model:GetAttribute("Kind") :: string?) or "building",
		pieces = pieces,
		order = order,
		original = count,
		parts = count,
		queued = 0,
		dirty = false,
		gone = false,
		contacts = model:GetAttribute("ContactSupport") == true,
		cutUnit = model:GetAttribute("CutUnit") :: number?,
		touched = false,
		holes = {},
		signs = {},
	}
	state.signs = DestructionTidy.signs(state)
	-- Out of Workspace, so its tags do not count as a live structure.
	local store = ServerStorage:FindFirstChild("DestructionBackups") :: Folder?
	if not store then
		local folder = Instance.new("Folder")
		folder.Name = "DestructionBackups"
		folder.Parent = ServerStorage
		store = folder
	end
	backup.Parent = store
	states[id] = state
	return state
end

-- Copies every structure ahead of time, one per frame: doing it on the first hit would cost a slow frame then.
local warming = false
local function warmUp()
	if warming then
		return
	end
	warming = true
	task.spawn(function()
		for _, model in CollectionService:GetTagged("MapStructure") do
			if model:IsA("Model") and model:IsDescendantOf(workspace) then
				load(model)
				task.wait()
			end
		end
		warming = false
	end)
end

local breakOff: (State, PieceState, { { Item } }, Cause?) -> ()

-- Voxels this cut left hanging in the air: they break off as chunks.
local function dropLoose(state: State, piece: PieceState, made: { [BasePart]: boolean }, cause: Cause?)
	local candidates: { [number]: boolean } = {}
	for i, item in piece.solids do
		if made[item.part] then
			candidates[i] = true
		end
	end
	local others: { VoxelCut.Box } = {}
	for _, other in state.order do
		if other ~= piece and not other.data.dead then
			for _, item in other.solids do
				table.insert(others, item)
			end
		end
	end
	local groups: { { Item } } = {}
	for _, group in VoxelCut.loose(piece.solids :: any, candidates, piece.baseY, others) do
		local items = {}
		for _, index in group do
			table.insert(items, piece.solids[index])
		end
		table.insert(groups, items)
	end
	breakOff(state, piece, groups, cause)
end

-- Hands cut-off blocks of a piece over to chunks.
function breakOff(state: State, piece: PieceState, groups: { { Item } }, cause: Cause?)
	for _, group in groups do
		-- Details fixed to the broken-off voxels go with them.
		local box = ChunkPlan.bounds(group :: any)
		local around = {
			x = box.x - 0.5,
			y = box.y - 0.5,
			z = box.z - 0.5,
			sx = box.sx + 1,
			sy = box.sy + 1,
			sz = box.sz + 1,
		}
		for _, item in table.clone(piece.loose) do
			local inside = item.x >= around.x
				and item.y >= around.y
				and item.z >= around.z
				and item.x + item.sx <= around.x + around.sx
				and item.y + item.sy <= around.y + around.sy
				and item.z + item.sz <= around.z + around.sz
			if inside then
				table.remove(piece.loose, table.find(piece.loose, item) :: number)
				table.insert(piece.solids, item)
				table.insert(group, item)
			end
		end
		DestructionChunks.FromItems(
			state.id,
			state,
			piece.solids,
			group,
			state.origin,
			piece.data.storey,
			Vector3.zero,
			RubbleDamage.newFall(cause)
		)
	end
end

-- In a `ContactSupport` structure every piece is judged, not only the one that was cut: taking a block away can
-- leave a neighbour with nothing to hang on. Returns true if anything broke off.
local function dropUnheld(state: State, cause: Cause?): boolean
	local standing: { PieceState }, list: { Attach.Piece } = {}, {}
	for _, piece in state.order do
		if not piece.data.dead then
			table.insert(standing, piece)
			table.insert(list, {
				id = piece.data.id,
				restsOn = piece.data.restsOn,
				anchor = piece.data.unbreakable == true,
				boxes = piece.solids :: any,
				baseY = piece.baseY,
			})
		end
	end
	-- Read off every group before the first one is taken out of its list.
	local order: { PieceState }, groups: { [PieceState]: { { Item } } } = {}, {}
	for _, fragment in Attach.loose(list) do
		local piece = standing[fragment.piece]
		local items = {}
		for _, index in fragment.boxes do
			table.insert(items, piece.solids[index])
		end
		if not groups[piece] then
			groups[piece] = {}
			table.insert(order, piece)
		end
		table.insert(groups[piece], items)
	end
	for _, piece in order do
		breakOff(state, piece, groups[piece], cause)
		piece.data.remaining = volumeOf(piece.solids)
	end
	return #order > 0
end

local function extentIn(origin: CFrame, box: VoxelCut.Box): (Vector3, Vector3)
	local low: Vector3 = Vector3.one * math.huge
	local high: Vector3 = -Vector3.one * math.huge
	for _, x in { box.x, box.x + box.sx } do
		for _, y in { box.y, box.y + box.sy } do
			for _, z in { box.z, box.z + box.sz } do
				local p = origin:PointToWorldSpace(Vector3.new(x, y, z))
				low, high = low:Min(p), high:Max(p)
			end
		end
	end
	return low :: Vector3, high :: Vector3
end

-- Cracks near a new hole go: some of what they were painted on is gone.
local function unscar(state: State, piece: PieceState, centre: Vector3, reach: number)
	for _, item in table.clone(piece.loose) do
		if item.part:GetAttribute("Scar") and DestructionBody.touchesSphere(item, centre, reach) then
			DestructionBody.remove(state, piece.loose, item)
		end
	end
end

-- One blast on a jagged wall. `from`: where it went off.
local function breakJagged(state: State, job: Job, crack: boolean)
	state.touched = true
	local maxRank = job.maxRank or Strength.rank("normal")
	local function allow(part: BasePart): boolean
		local piece = part.Parent
		local found = piece and state.pieces[(piece:GetAttribute("PieceId") :: string?) or piece.Name]
		return found ~= nil and Strength.rank(Strength.partClass(found.class, matOf(part))) <= maxRank
	end
	local burst = job.burst
	local from = if burst then burst.position else job.position
	local opened = DestructionJagged.open(
		state,
		job.position,
		from,
		job.seed,
		crack,
		allow,
		if burst then burst.taken else nil
	)
	if not opened or #opened.pieces == 0 then
		return
	end
	for _, piece: any in opened.pieces do
		piece.data.remaining = volumeOf(piece.solids)
		if not state.contacts then
			dropLoose(state, piece, opened.made, job.cause)
			piece.data.remaining = volumeOf(piece.solids)
		end
	end
	if state.contacts then
		dropUnheld(state, job.cause)
	end
	state.dirty = true
	state.cause = job.cause
	if crack then
		return
	end
	if burst then
		burst.door = opened.passage
		burst.rules = Config.jagged.debris
		burst.origin, burst.structure = state.origin, state.id
	end
	table.insert(state.holes, { centre = opened.centre, reach = opened.reach, door = opened.passage })
	local door = opened.passage
	if door then
		-- From a step over the floor to the top of the passage, well out to both sides of the wall.
		local alongX = door.sx >= door.sz
		DestructionChunks.KeepClear(
			state.id,
			state.origin
				* CFrame.new(door.x + door.sx / 2, door.y + 0.6 + (door.sy - 0.6) / 2, door.z + door.sz / 2),
			Vector3.new(if alongX then door.sx else 12, door.sy - 0.6, if alongX then 12 else door.sz)
		)
	end
	for _, piece: any in opened.pieces do
		unscar(state, piece, opened.centre, opened.reach)
	end
	local reach = Vector3.one * opened.reach
	local low, high = extentIn(state.origin, {
		x = opened.centre.X - reach.X,
		y = opened.centre.Y - reach.Y,
		z = opened.centre.Z - reach.Z,
		sx = reach.X * 2,
		sy = reach.Y * 2,
		sz = reach.Z * 2,
	})
	DestructionChunks.WakeNear(low, high, job.cause)
end

local function run(job: Job)
	DestructionBody.causer = if job.cause then job.cause.who else nil
	if job.chunk then
		DestructionChunks.Cut(job.chunk, job.position, job.radius, job.power, job.seed, job.cause)
		return
	end
	if job.jagged then
		breakJagged(job.state :: State, job, false)
		return
	end
	local state, piece = job.state :: State, job.piece :: PieceState
	if piece.data.dead then
		return
	end
	state.touched = true
	local made: { [BasePart]: boolean } = {}
	local maxRank = job.maxRank or Strength.rank("normal")
	local cut: DestructionBody.Cut = {
		centre = state.origin:PointToObjectSpace(job.position),
		radius = job.radius,
		power = job.power,
		seed = job.seed,
		allow = function(part: BasePart): boolean
			return Strength.rank(Strength.partClass(piece.class, matOf(part))) <= maxRank
		end,
		clear = job.clear,
		taken = if job.burst then job.burst.taken else nil,
	}
	local changed = DestructionBody.cut(state, piece.solids, state.origin, cut, made)
	changed = DestructionBody.cut(state, piece.loose, state.origin, cut, made) or changed
	if changed then
		piece.data.remaining = volumeOf(piece.solids)
		if state.contacts then
			dropUnheld(state, job.cause)
		else
			dropLoose(state, piece, made, job.cause)
			piece.data.remaining = volumeOf(piece.solids)
		end
		state.dirty = true
		state.cause = job.cause
		if job.burst or job.clear then
			table.insert(state.holes, {
				centre = cut.centre,
				reach = job.radius * (1 + Config.roughness),
				door = job.clear,
			})
		end
		unscar(state, piece, cut.centre, job.radius * Config.radiusScaleMax + Config.scar.reach)
		-- Rubble leaning on what was just removed may move now.
		local reach = job.radius * Config.radiusScaleMax
		local c = cut.centre
		local low, high = extentIn(state.origin, {
			x = c.X - reach,
			y = c.Y - reach,
			z = c.Z - reach,
			sx = reach * 2,
			sy = reach * 2,
			sz = reach * 2,
		})
		if job.clear then
			local from, to = extentIn(state.origin, job.clear)
			low, high = low:Min(from) :: Vector3, high:Max(to) :: Vector3
		end
		DestructionChunks.WakeNear(low, high, job.cause)
	end
end

local FLOORS: { [string]: boolean } = { slab = true, roof = true, girder = true, ring = true }
local COLUMNS: { [string]: boolean } = { pier = true, core = true }

-- Where a falling floor lies between a standing pier and the pier on top of it, that stretch stays in the
-- column: cut out of the floor and handed to the upper pier. Otherwise the floor would hang from there.
local function keepJoints(state: State, floors: { Item }, items: { Item }, storeys: { [Item]: number })
	local columns: { Item }, owners: { PieceState } = {}, {}
	for _, piece in state.order do
		if COLUMNS[piece.data.role] and not piece.data.dead then
			for _, item in piece.solids do
				table.insert(columns, item)
				table.insert(owners, piece)
			end
		end
	end
	local queue = table.clone(floors)
	while #queue > 0 do
		local item = table.remove(queue) :: Item
		local held, above = ChunkPlan.clamped(item, columns :: any)
		if not held or not above then
			continue
		end
		local boxes = ChunkPlan.subtract(item, held)
		table.insert(boxes, held)
		local made = DestructionBody.replace(state, items, item, state.origin, boxes, {}, nil)
		local stub = table.remove(made) :: Item
		table.remove(items, table.find(items, stub) :: number)
		for _, new in made do
			storeys[new] = storeys[item]
			table.insert(queue, new)
		end
		local pier = owners[above]
		stub.part.Parent = columns[above].part.Parent
		table.insert(pier.solids, stub)
		local volume = stub.sx * stub.sy * stub.sz
		pier.data.intact += volume
		pier.data.remaining += volume
	end
end

-- The failing pieces hand their own parts over to chunks.
local function collapse(state: State, ids: { string }, down: number?)
	DestructionBody.causer = if state.cause then state.cause.who else nil
	local items: { Item }, storeys: { [Item]: number } = {}, {}
	local floors: { Item } = {}
	for _, id in ids do
		local piece = state.pieces[id]
		for _, list in { piece.solids, piece.loose } do
			for _, item in list do
				table.insert(items, item)
				storeys[item] = piece.data.storey
				if FLOORS[piece.data.role] and item.solid and item.part.CanCollide then
					table.insert(floors, item)
				end
			end
			table.clear(list)
		end
		piece.data.remaining = 0
		piece.data.dead = true
	end
	keepJoints(state, floors, items, storeys)
	local standing: { Item } = {}
	for _, piece in state.order do
		if not piece.data.dead then
			table.move(piece.solids, 1, #piece.solids, #standing + 1, standing)
		end
	end
	nextSeed += 1
	DestructionChunks.Prepare(
		state.id,
		state,
		state.origin,
		items,
		storeys,
		standing,
		nextSeed,
		state.cause,
		down
	)
end

local function settle(state: State)
	state.dirty = false
	if not Config.collapseEnabled then
		return
	end
	local more = true
	while more do
		local pieces: { Support.Piece } = {}
		for _, piece in state.order do
			table.insert(pieces, piece.data)
		end
		local ids, down = Support.evaluate(pieces, Config)
		if down then
			for storey, bars in state.bars do
				if storey >= down then
					for _, bar in bars do
						bar:Destroy()
					end
					state.bars[storey] = nil
				end
			end
		end
		more = false
		if #ids > 0 then
			collapse(state, ids, down)
			-- What hung on the fallen pieces goes too, and that may bring down more.
			more = state.contacts and dropUnheld(state, state.cause)
		end
	end
end

-- Call before a change by `cause`: what another player's change already brought down falls first, and stays
-- theirs.
local function answerFor(state: State, cause: Cause?)
	if state.dirty and not RubbleDamage.sameCause(state.cause, cause) then
		settle(state)
	end
end

-- Slivers beside and under this frame's blasts go with them, and what then hangs in the air breaks off.
local function trim(state: State)
	if #state.holes == 0 then
		return
	end
	DestructionBody.causer = if state.cause then state.cause.who else nil
	local holes = state.holes
	state.holes = {}
	if
		DestructionTidy.walls(
			state,
			holes,
			if DestructionJagged.is(state.id) then Config.jagged.least else nil
		)
	then
		if state.contacts then
			dropUnheld(state, state.cause)
		end
		state.dirty = true
	end
end

local function step(delta: number)
	local deadline = os.clock() + Config.workSeconds
	while #jobs > 0 and os.clock() < deadline do
		local job = table.remove(jobs, 1) :: Job
		local state = job.state
		if state then
			state.queued -= 1
		end
		if not (state and state.gone) then
			if state then
				answerFor(state, job.cause)
			end
			run(job)
		end
		local burst = job.burst
		if burst then
			burst.left -= 1
			if burst.left == 0 and not (state and state.gone) then
				-- Before the rubble comes down: it must not lean on a sliver that is about to go.
				for _, each in states do
					if each.queued == 0 then
						trim(each)
					end
				end
				DestructionRubble.Burst(burst)
			end
		end
	end
	for _, state in states do
		if state.dirty and state.queued == 0 then
			trim(state)
			settle(state)
			DestructionTidy.drop(state, state.signs, state.cause)
		end
	end
	DestructionChunks.Step(delta, os.clock() + Config.workSeconds)
	DestructionRubble.Step()
	DestructionPlayers.Step(delta)
end

local function structuresNear(position: Vector3, radius: number): { Model }
	local live = {}
	for _, model in CollectionService:GetTagged("MapStructure") do
		if model:IsA("Model") and model:IsDescendantOf(workspace) then
			table.insert(live, model)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = live
	local found: { Model }, seen: { [Model]: boolean } = {}, {}
	-- Detail parts cannot be queried, so look a little wider than the hole.
	for _, part in workspace:GetPartBoundsInRadius(position, radius + 4, params) do
		local at = part.Parent
		while at and not CollectionService:HasTag(at, "MapStructure") do
			at = at.Parent
		end
		if at and at:IsA("Model") and not seen[at] then
			seen[at] = true
			table.insert(found, at)
		end
	end
	return found
end

-- A blast, or the bite a few bullets take out of a wall, at a world position. `radius` in studs; `power` is weighed against each material's strength.
-- `attacker` answers for everything that falls because of it; without one, falling rubble has no killer.
-- Parts of a stronger class than `maxClass` (default "normal") are left alone; reinforced ones are never cut.
function DestructionService.Damage(
	position: Vector3,
	radius: number,
	power: number,
	attacker: Player?,
	maxClass: string?,
	door: Door?,
	blasted: boolean? -- a rocket or a grenade: what it takes out is thrown as rubble
)
	if not enabled or resetting then
		return
	end
	-- The first test rejects NaN.
	if position ~= position or not (radius > 0) or not (power > 0) or position.Magnitude > 1e5 then
		return
	end
	radius = math.min(radius, Config.maxRadius)
	local maxRank = math.min(Strength.rank(maxClass or "normal"), Strength.rank("normal"))
	nextSeed += 1
	local seed = nextSeed
	local cause = if attacker then DestructionPlayers.causeOf(attacker) else nil
	local mats: { string }, seenMats: { [string]: boolean } = {}, {}
	local burst: Burst? = nil
	local done: { [State]: boolean } = {}

	for _, model in structuresNear(position, radius * Config.radiusScaleMax) do
		local state = load(model)
		if not state then
			continue
		end
		local centre = state.origin:PointToObjectSpace(position)
		local clear = if door and door.model == model then door.box else nil
		for _, piece in state.order do
			if piece.data.unbreakable or piece.data.dead then
				continue
			end
			local hit = false
			for _, list in { piece.solids, piece.loose } do
				for _, item in list do
					local mat = matOf(item.part)
					local reach = DestructionBody.radiusFor(mat, radius, power)
					if
						Strength.rank(Strength.partClass(piece.class, mat)) <= maxRank
						and (
							(clear and ChunkPlan.overlaps(item, clear))
							or (
								reach > 0
								and DestructionBody.touchesSphere(
									item,
									centre,
									reach * (1 + Config.roughness)
								)
							)
						)
					then
						hit = true
						if #mats < 4 and not seenMats[mat] then
							seenMats[mat] = true
							table.insert(mats, mat)
						end
					end
				end
			end
			-- A blast on a jagged wall is one job for the whole stretch, not one for each piece.
			local jagged = hit
				and blasted == true
				and piece.data.role == "wall"
				and DestructionJagged.is(state.id)
			if hit and not (jagged and done[state]) then
				if jagged then
					done[state] = true
				end
				if blasted then
					if not burst then
						burst = {
							left = 0,
							structure = state.id,
							origin = state.origin,
							position = position,
							radius = radius,
							door = clear,
							rules = nil,
							cause = cause,
							seed = seed,
							taken = {},
						}
					end
					local one = burst :: Burst
					one.left += 1
					if clear and not one.door then
						one.structure, one.origin, one.door = state.id, state.origin, clear
					end
				end
				state.queued += 1
				table.insert(jobs, {
					state = state,
					piece = piece,
					position = position,
					radius = radius,
					power = power,
					seed = seed,
					maxRank = maxRank,
					cause = cause,
					clear = clear,
					burst = burst,
					jagged = jagged,
				})
			end
		end
	end

	for _, chunk in DestructionChunks.Near(position, radius * Config.radiusScaleMax) do
		table.insert(jobs, {
			chunk = chunk,
			position = position,
			radius = radius,
			power = power,
			seed = seed,
			cause = cause,
		})
		local mat = matOf(chunk.root)
		if #mats < 4 and not seenMats[mat] then
			seenMats[mat] = true
			table.insert(mats, mat)
		end
	end

	DestructionChunks.HitLater(position, radius, power, seed, cause)

	DestructionPanes.blast(position, radius, attacker)
	send("hit", { position = position, radius = radius, mats = mats, seed = seed })
end

-- Cracks on the face of a wall a blast has worn but not opened, on the side it came from. They are details of
-- the piece: a later hole takes them, a fall carries them, and a reset restores the wall without them.
function DestructionService.Scar(part: BasePart, at: Vector3, from: Vector3)
	if not enabled or resetting then
		return
	end
	local parent: Instance? = part.Parent
	local below: Instance? = nil
	while parent and not parent:HasTag("MapStructure") do
		below, parent = parent, parent.Parent
	end
	if not parent or not parent:IsA("Model") or not below then
		return
	end
	local state = load(parent :: Model)
	local id = (below :: Instance):GetAttribute("PieceId")
	local piece = if state and type(id) == "string" then state.pieces[id] else nil
	if not state or not piece or piece.data.dead or piece.data.role ~= "wall" then
		return
	end
	if DestructionJagged.is(state.id) then
		-- No painted patch here: the wall itself splits and sags out of line.
		nextSeed += 1
		breakJagged(state, { position = at, radius = 0, power = 0, seed = nextSeed }, true)
		return
	end
	local look = Config.scar
	local bounds = piece.bounds
	local alongX = bounds.sz <= bounds.sx
	local hit = state.origin:PointToObjectSpace(at)
	local source = state.origin:PointToObjectSpace(from)
	-- The face towards the blast, and the two directions on it.
	local middle = if alongX then bounds.z + bounds.sz / 2 else bounds.x + bounds.sx / 2
	local side = if (if alongX then source.Z else source.X) >= middle then 1 else -1
	local function backing(u: number, y: number): (Item?, number)
		for _, item in piece.solids do
			local low = if alongX then item.x else item.z
			local wide = if alongX then item.sx else item.sz
			if
				u >= low
				and u <= low + wide
				and y >= item.y
				and y <= item.y + item.sy
				and item.part.Transparency < 0.5
			then
				local near = if alongX then item.z else item.x
				local deep = if alongX then item.sz else item.sx
				return item, if side > 0 then near + deep else near
			end
		end
		return nil, 0
	end
	-- One shallow chip: a flat block on the face, `shade` of the wall's colour. Left out where it would hang over
	-- an edge or an opening.
	local function chip(u0: number, y0: number, u1: number, y1: number, shade: number, proud: number)
		local u, y = (u0 + u1) / 2, (y0 + y1) / 2
		local item, front = backing(u, y)
		local first, f0 = backing(u0 + 0.05, y0 + 0.05)
		local last, f1 = backing(u1 - 0.05, y1 - 0.05)
		if not item or not first or not last or f0 ~= front or f1 ~= front then
			return
		end
		local thick = proud + 0.05
		local out = front + side * (proud - thick / 2)
		local long, tall = u1 - u0, y1 - y0
		local size = if alongX then Vector3.new(long, tall, thick) else Vector3.new(thick, tall, long)
		local centre = if alongX then Vector3.new(u, y, out) else Vector3.new(out, y, u)
		local crack = Instance.new("Part")
		crack.Name = "Crack"
		crack.Anchored = true
		crack.CanCollide, crack.CanQuery, crack.CanTouch, crack.CastShadow = false, false, false, false
		crack.Material = item.part.Material
		crack.Color = item.part.Color:Lerp(Color3.new(), 1 - shade)
		crack.Size = size
		crack.CFrame = state.origin * CFrame.new(centre)
		crack:SetAttribute("Mat", matOf(item.part))
		crack:SetAttribute("Detail", true)
		crack:SetAttribute("Scar", true)
		crack.Parent = item.part.Parent
		state.touched = true
		DestructionBody.adjust(state, 1)
		table.insert(piece.loose, {
			x = centre.X - size.X / 2,
			y = centre.Y - size.Y / 2,
			z = centre.Z - size.Z / 2,
			sx = size.X,
			sy = size.Y,
			sz = size.Z,
			part = crack,
			solid = false,
		})
	end
	local u = math.round((if alongX then hit.X else hit.Z) * 2) / 2
	-- The wall's foot when the blast lay low.
	local y = math.round(math.max(hit.Y, bounds.y + 1) * 2) / 2
	for _, item in piece.loose do
		if item.part:GetAttribute("Scar") then
			local c = item.part.Position
			if (c - at).Magnitude < 2 then
				return -- cracked here already
			end
		end
	end
	-- A patch of broken surface where the blast struck, a few studs up, and short crooked splits out of it that
	-- thin as they go: square blocks, as the voxels are.
	local random = Random.new(nextSeed + math.floor(u * 7))
	local cy = y + look.up
	for _, c in look.patch do
		chip(u + c[1], cy + c[2], u + c[1] + c[3], cy + c[2] + c[4], c[5], c[6])
	end
	local turn = random:NextNumber(0, math.pi * 2)
	local function half(n: number): number
		return math.round(n * 2) / 2
	end
	for ray = 1, look.splits do
		local angle = turn + ray * math.pi * 2 / look.splits + random:NextNumber(-0.4, 0.4)
		local du, dy = math.cos(angle), math.sin(angle)
		local flat = math.abs(du) > math.abs(dy)
		local su, sy = math.sign(du), math.sign(dy)
		-- From the rim of the patch: along the longer way, stepping aside between blocks.
		local pu, py = half(u + du * 1.5), half(cy + dy * 1.5)
		for _, wide in { 0.75, 0.5, 0.25 } do
			local long = if random:NextNumber() < 0.5 then 0.5 else 0.75
			local aside = if random:NextNumber() < 0.6 then 0.25 else 0
			if flat then
				chip(
					math.min(pu, pu + su * long),
					py,
					math.max(pu, pu + su * long),
					py + wide,
					look.shade,
					look.proud
				)
				pu += su * long
				py += sy * aside
			else
				chip(
					pu,
					math.min(py, py + sy * long),
					pu + wide,
					math.max(py, py + sy * long),
					look.shade,
					look.proud
				)
				py += sy * long
				pu += su * aside
			end
		end
	end
end

-- The doorway a rocket at `position` opens in the wall that `part` belongs to, if it is one and was hit low.
function DestructionService.DoorAt(part: BasePart, position: Vector3): Door?
	local at: Instance? = part.Parent
	local below: Instance? = nil
	while at and not at:HasTag("MapStructure") do
		below, at = at, at.Parent
	end
	if not at or not at:IsA("Model") or not below then
		return nil
	end
	local state = load(at :: Model)
	local id = (below :: Instance):GetAttribute("PieceId")
	local piece = if state and type(id) == "string" then state.pieces[id] else nil
	if not state or not piece or piece.data.dead or piece.data.role ~= "wall" then
		return nil
	end
	local hit = state.origin:PointToObjectSpace(position)
	local box = Breach.door(piece.bounds, hit.X, hit.Y, hit.Z, Rules.rocket.door)
	return if box then { model = at :: Model, box = box } else nil
end

export type SupportLost = {
	model: Model,
	piece: Instance,
	role: string,
	storey: number,
	position: Vector3,
	attacker: Player?,
}
local supportListeners: { (lost: SupportLost) -> () } = {}

-- `fn` runs when a reinforced piece's pool is empty, before anything falls.
function DestructionService.OnSupportLost(fn: (lost: SupportLost) -> ())
	table.insert(supportListeners, fn)
end

-- A reinforced piece stays whole until its pool is empty; these are the stages on the way.
local function showStage(state: State, piece: PieceState, stage: number, at: Vector3, cause: Cause?)
	local local_ = state.origin:PointToObjectSpace(at)
	local cladding: { Item } = {}
	for _, item in piece.solids do
		if item.part:GetAttribute("Cladding") then
			table.insert(cladding, item)
		end
	end
	local function distance(item: Item): number
		return (Vector3.new(item.x + item.sx / 2, item.y + item.sy / 2, item.z + item.sz / 2) - local_).Magnitude
	end
	table.sort(cladding, function(a: Item, b: Item)
		return distance(a) < distance(b)
	end)
	-- The blocks go to debris: as rubble they would only drop back into the frame and look untouched.
	DestructionBody.causer = if cause then cause.who else nil
	for i = 1, if stage >= 2 then #cladding else math.min(2, #cladding) do
		local item = cladding[i]
		send(
			"hit",
			{ position = item.part.Position, radius = 2, mats = { "concrete" }, seed = math.random(1, 1e6) }
		)
		DestructionBody.leaving(item.part, DestructionBody.causer)
		item.part:Destroy()
		table.remove(piece.solids, table.find(piece.solids, item) :: number)
	end
end

-- The floor tile over a lost support drops a little and stays: the sagging corner.
local function sag(state: State, id: string)
	for _, piece in state.order do
		for _, item in piece.solids do
			if item.part:GetAttribute("SagsWith") == id then
				item.y -= Rules.sag
				item.part.CFrame -= state.origin.UpVector * Rules.sag
			end
		end
	end
end

-- A destroyed upright must not stay standing where it was: its middle goes to debris, the foot stays as a stump
-- and the head falls from the frame.
local function burstMiddle(piece: PieceState)
	local low: number, high: number = math.huge, -math.huge
	for _, item in piece.solids do
		low, high = math.min(low, item.y), math.max(high, item.y + item.sy)
	end
	local foot: number, head: number = (low :: any) + 0.01, (high :: any) - 0.01
	for _, list in { piece.solids, piece.loose } do
		for i = #list, 1, -1 do
			local item = list[i]
			if item.y > foot and item.y + item.sy < head then
				DestructionBody.leaving(item.part, DestructionBody.causer)
				item.part:Destroy()
				table.remove(list, i)
			end
		end
	end
end

local sparkAt: { [Instance]: number } = {}

-- Hits that do nothing (the frame, a support the fall limits hold) glance off; the others chip.
local function spark(piece: Instance, part: BasePart, position: Vector3, glance: boolean)
	if os.clock() - (sparkAt[piece] or 0) > 0.15 then
		sparkAt[piece] = os.clock()
		send(if glance then "deflect" else "hit", {
			position = position,
			radius = 0.5,
			mats = { matOf(part) },
			seed = math.random(1, 1e6),
		})
	end
end

-- A held support looks seized: dark chequer plate, unlike any stage of damage.
local function seize(piece: PieceState)
	for _, item in piece.solids do
		item.part.Material = Enum.Material.DiamondPlate
		item.part.Color = Color3.fromRGB(Rules.held[1], Rules.held[2], Rules.held[3])
	end
end

-- A destroyed pillar leaves its bent steel core behind, so the corner above does not seem to float. It is no
-- part of any piece and touches nothing; it goes when its storey falls, or at a reset.
local function leaveCore(state: State, piece: PieceState)
	local low: Vector3 = Vector3.one * math.huge
	local high: Vector3 = -low
	local core: Item? = nil
	for _, item in piece.solids do
		local corner = Vector3.new(item.x, item.y, item.z)
		low = low:Min(corner) :: Vector3
		high = high:Max(corner + Vector3.new(item.sx, item.sy, item.sz)) :: Vector3
		if
			not core
			or item.sx * item.sy * item.sz > (core :: Item).sx * (core :: Item).sy * (core :: Item).sz
		then
			core = item
		end
	end
	if not core then
		return
	end
	local middle = (low + high) / 2
	local foot = Vector3.new(middle.X, low.Y, middle.Z)
	local head = Vector3.new(middle.X, high.Y - Rules.sag, middle.Z)
	local knee = foot:Lerp(head, 0.45) + Vector3.new(Rules.stump.bend, 0, Rules.stump.bend / 2)
	local bars = state.bars[piece.data.storey] or {}
	state.bars[piece.data.storey] = bars
	for _, ends in { { foot, knee }, { knee, head } } do
		local from, to = state.origin:PointToWorldSpace(ends[1]), state.origin:PointToWorldSpace(ends[2])
		local bar = Instance.new("Part")
		bar.Name = "BentCore"
		bar.Anchored = true
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar.Material = core.part.Material
		bar.Color = core.part.Color
		bar.Size = Vector3.new(Rules.stump.thick, Rules.stump.thick, (to - from).Magnitude + 0.4)
		bar.CFrame = CFrame.lookAt((from + to) / 2, to, state.origin.RightVector)
		bar.Parent = state.model
		table.insert(bars, bar)
	end
end

-- `points` of damage to the reinforced piece that `part` belongs to.
function DestructionService.HitSupport(part: BasePart, points: number, attacker: Player?, position: Vector3)
	if not enabled or resetting or not (points > 0) then
		return
	end
	local at: Instance? = part.Parent
	local below: Instance? = nil
	while at and not at:HasTag("MapStructure") do
		below, at = at, at.Parent
	end
	if not at or not at:IsA("Model") or not below then
		return
	end
	local model, pieceModel = at :: Model, below :: Instance
	local state = load(model)
	local id = pieceModel:GetAttribute("PieceId")
	local piece = if state and type(id) == "string" then state.pieces[id] else nil
	if not state or not piece or piece.data.dead or piece.class ~= "reinforced" then
		return
	end
	if not Strength.targetable(piece.data.role) then
		spark(pieceModel, part, position, true)
		return
	end
	local all: { Support.Piece } = {}
	for _, other in state.order do
		table.insert(all, other.data)
	end
	state.touched = true -- even a held support changes its looks
	local outcome = DestructionStrength.hit(model, pieceModel, piece.data, all, points, attacker)
	local held = pieceModel:GetAttribute("Held") == true
	spark(pieceModel, part, position, held)
	if not outcome then
		if held then
			seize(piece)
		end
		return
	end
	local cause = if outcome.killer then DestructionPlayers.causeOf(outcome.killer) else nil
	if outcome.stage == 3 then
		answerFor(state, cause)
		DestructionBody.causer = if cause then cause.who else nil
		if piece.data.role == "pier" then
			leaveCore(state, piece)
		end
		burstMiddle(piece)
		send(
			"hit",
			{ position = position, radius = 4, mats = { "steel", "concrete" }, seed = math.random(1, 1e6) }
		)
		piece.data.remaining = 0
		state.cause = cause
		state.dirty = true
		sag(state, piece.data.id)
		for _, fn in supportListeners do
			task.spawn(fn, {
				model = model,
				piece = pieceModel,
				role = piece.data.role,
				storey = piece.data.storey,
				position = position,
				attacker = outcome.killer,
			})
		end
	elseif outcome.stage > outcome.was then
		showStage(state, piece, outcome.stage, position, cause)
	end
	if held and outcome.stage < 3 then
		seize(piece)
	end
end

local function restore(state: State)
	state.gone = true
	DestructionBody.forget(state)
	state.model:Destroy()
	state.backup.Parent = state.parent
	states[state.id] = nil
end

-- Off: hits queued and new ones are dropped. What is already falling goes on.
function DestructionService.SetEnabled(on: boolean)
	if resetting then
		afterReset = on
		return
	end
	enabled = on
	if not on then
		for _, job in jobs do
			if job.state then
				job.state.queued -= 1
			end
		end
		table.clear(jobs)
	end
end

function DestructionService.Enabled(): boolean
	return enabled
end

local function resetOnce()
	round += 1
	-- Before the first yield, everything that could still change or hurt stops: pending work, rubble, pools.
	local touched = {}
	for _, state in states do
		state.dirty = false
		if state.touched then
			state.gone = true
			table.insert(touched, state)
		end
	end
	DestructionRubble.Reset()
	DestructionChunks.ResetStructure(nil)
	DestructionPanes.reset()
	DestructionStrength.reset()
	DestructionPlayers.Reset()
	DestructionBody.resetRefused()
	table.clear(sparkAt)
	for _, state in touched do
		restore(state)
		send("reset", { id = state.id })
		task.wait()
	end
	send("reset", {})
end

-- Makes every building and pane whole. Yields: one damaged building per frame, so that they do not all replicate at once.
-- Asked again while it runs, it goes round once more.
function DestructionService.ResetRound()
	if resetting then
		again = true
		while resetting do
			task.wait()
		end
		return
	end
	local wasEnabled = enabled
	DestructionService.SetEnabled(false)
	resetting, afterReset = true, wasEnabled
	repeat
		again = false
		resetOnce()
	until not again
	resetting = false
	enabled = afterReset
	warmUp()
end

-- Counts the resets, so that whoever keeps wear knows to drop it.
function DestructionService.Round(): number
	return round
end

-- `fn` runs before a part of a building or a pane is destroyed, replaced, hidden or reparented.
function DestructionService.OnPartBroken(fn: DestructionBody.Broken)
	DestructionBody.onPartBroken(fn)
end

function DestructionService.Stats(): { [string]: number }
	local stats = DestructionChunks.Stats()
	stats.extraParts = DestructionBody.extraParts()
	stats.jobs = #jobs
	stats.refused = DestructionBody.refused()
	for key, value in DestructionRubble.Stats() do
		stats[key] = value
	end
	return stats
end

-- Structures of a later `Stage` than the game is at stay whole: they leave the tag, and their glass breaks as
-- panes, as the window glass of a map without structures does.
local function holdBackStages()
	for _, model in CollectionService:GetTagged("MapStructure") do
		local stage = model:GetAttribute("Stage")
		if type(stage) ~= "number" or stage <= Config.cityStage then
			continue
		end
		model:RemoveTag("MapStructure")
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and matOf(part) == "glass" then
				part:AddTag("BreakablePane")
			end
		end
	end
end

-- Safe to call from several scripts.
function DestructionService.Start()
	if started then
		return
	end
	started = true
	local folder = Instance.new("Folder")
	folder.Name = Remotes.folder
	for _, name in { Remotes.event } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		if name == Remotes.event then
			event = remote
		end
	end
	folder.Parent = ReplicatedStorage
	DestructionChunks.Start(send)
	DestructionRubble.Start(send)
	holdBackStages()
	DestructionPanes.start(send, function(low: Vector3, high: Vector3, by: Player?)
		DestructionChunks.WakeNear(low, high, if by then DestructionPlayers.causeOf(by) else nil)
	end)
	RunService.PostSimulation:Connect(step)
	warmUp()
end

return DestructionService
