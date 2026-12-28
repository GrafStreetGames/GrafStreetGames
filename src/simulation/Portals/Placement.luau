--!strict
-- Decides where a portal goes. Nothing here keeps state, so it can run again after a misprediction.
--
-- `find` starts at the aim point and slides the opening away from whatever is in its way: floors, corners, the
-- wall's edges and other portals. Then `validate` has the only say on whether the result is allowed.
-- It only uses ray and block casts, which follow the real shape of a mesh. Bounding box queries don't.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Flat = require(script.Parent.Flat)
local PortalHosts = require(ReplicatedStorage.Shared.PortalHosts)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)

local MAX_LEAN = math.sin(math.rad(Config.MaxWallTilt))
local HALF = Config.Size / 2
local EYE_HEIGHT = Vector3.new(0, 1.5, 0) -- above the root's centre

local FLAT = 0.999 -- cosine between two normals that count as the same surface
local SKIN = 0.1 -- distance from the wall at which casts along it run
local EDGE = 0.02 -- how far inside the opening its edges are tested, so touching something isn't overlapping
local SETTLED = 1e-3
-- The clearance cast stays this far off the top and bottom edges. A block cast has a skin of its own, so closer than
-- this it can hit the side of the next floor slab, and a gate then refuses aim at its lower half.
local FLOOR_GAP = 0.15
local MAX_PASSES = 4
-- At least one probe per stud: gaps in a wall narrower than that go unnoticed.
local COLUMNS, ROWS = math.ceil(Config.Size.X), math.ceil(Config.Size.Y)

local X, Y = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0)

local Placement = {}

-- Why a placement was refused. The numbers index PortalView.RefusedText.
Placement.Reason = table.freeze({ TooFar = 1, NotAGate = 2, Taken = 3, NoRoom = 4 })
local Reason = Placement.Reason

-- A spot on a wall being tried. `centre` is relative to `wall`, whose LookVector points into the room (-Z).
type Attempt = { wall: CFrame, centre: Vector3, params: RaycastParams, requireMarked: boolean }

type Walls = { [BasePart]: true }

-- The one rule for which surfaces take portals.
local function canHoldPortal(hit: RaycastResult, requireMarked: boolean): boolean
	local part = hit.Instance :: BasePart
	return part.Anchored
		and not part:IsA("Terrain") -- never flat enough
		and math.abs(hit.Normal.Y) <= MAX_LEAN
		-- Breakable walls and glass take none: the portal would stay in the air after they are gone.
		and part:GetAttribute("Mat") == nil
		and not part:HasTag("BreakablePane")
		and (not requireMarked or part:HasTag(Config.WallTag))
end

local function cast(attempt: Attempt, from: Vector3, displacement: Vector3): RaycastResult?
	local wall = attempt.wall
	return workspace:Raycast(wall * from, wall:VectorToWorldSpace(displacement), attempt.params)
end

-- The allowed, flush wall that a ray at `point` reaches from `depth` in front of it, if any.
local function wallAt(attempt: Attempt, point: Vector3, depth: number): BasePart?
	local hit = cast(attempt, point - Vector3.zAxis * depth, Vector3.zAxis * (depth + SKIN))
	local isFlush = hit ~= nil
		and hit.Distance > depth - EDGE
		and hit.Normal:Dot(attempt.wall.LookVector) > FLAT
		and canHoldPortal(hit, attempt.requireMarked)
	return if hit and isFlush then hit.Instance :: BasePart else nil
end

-- How far the opening has to move away from `direction` for that side to fit. `across` is the other axis.
local function overlap(
	attempt: Attempt,
	direction: Vector3,
	half: number,
	across: Vector3,
	halfAcross: number
): number
	local furthest = half - EDGE
	local moveBy = 0

	-- Something solid in front of the wall. A block cast ignores what it starts inside, such as a side wall
	-- that belongs to the same mesh as the floor, so a ray from the centre covers that.
	local middle = attempt.centre - Vector3.zAxis * (SKIN + Config.Clearance / 2)
	-- Standing on a floor, a slab that sweeps sideways must stay clear of it, or the floor counts as in the way.
	local inset = if across == Y then FLOOR_GAP else EDGE
	local slab = Vector3.new(EDGE, EDGE, Config.Clearance) + across * 2 * (halfAcross - inset)
	local blocked = workspace:Blockcast(
		attempt.wall * CFrame.new(middle),
		slab,
		attempt.wall:VectorToWorldSpace(direction * furthest),
		attempt.params
	) or cast(attempt, middle, direction * furthest)
	if blocked then
		moveBy = half - blocked.Distance
	end

	-- The end of the wall, found by looking back at it from just beneath its surface.
	for side = -1, 1 do
		local edge = attempt.centre + direction * furthest + across * side * (halfAcross - EDGE)
		if not wallAt(attempt, edge, SKIN) then
			local wallEnd = cast(attempt, edge + Vector3.zAxis * SKIN / 2, -direction * furthest)
			if wallEnd then
				moveBy = math.max(moveBy, wallEnd.Distance + 2 * EDGE)
			end
		end
	end
	return moveBy
end

-- The move along one axis that makes both sides fit, or nil if there isn't room.
local function fitAxis(
	attempt: Attempt,
	axis: Vector3,
	half: number,
	across: Vector3,
	halfAcross: number
): Vector3?
	local positive = overlap(attempt, axis, half, across, halfAcross)
	local negative = overlap(attempt, -axis, half, across, halfAcross)
	if positive > SETTLED and negative > SETTLED then
		return nil
	end
	return axis * (negative - positive)
end

-- The shortest move off another portal on the same surface, or zero.
local function moveOff(attempt: Attempt, other: PortalMath.Portal): Vector3
	local offset = attempt.wall:PointToObjectSpace(other.cframe.Position) - attempt.centre
	local isSameSurface = math.abs(offset.Z) < SKIN
		and other.cframe.LookVector:Dot(attempt.wall.LookVector) > FLAT
	local overlapX = HALF.X + other.size.X / 2 - math.abs(offset.X)
	local overlapY = HALF.Y + other.size.Y / 2 - math.abs(offset.Y)
	if not isSameSurface or overlapX <= SETTLED or overlapY <= SETTLED then
		return Vector3.zero
	end
	if overlapX < overlapY then
		return X * (if offset.X > 0 then -overlapX else overlapX)
	end
	return Y * (if offset.Y > 0 then -overlapY else overlapY)
end

-- The parts that would hold the portal here, or nil if it may not go here.
local function validate(attempt: Attempt, others: { PortalMath.Portal }, slide: number): Walls?
	local wall, centre, front = attempt.wall, attempt.centre, -Vector3.zAxis
	if centre.Magnitude > slide + EDGE then
		return nil
	end
	-- Nothing between here and the aim point. This also rules out having slid inside something.
	if cast(attempt, front * SKIN, centre) then
		return nil
	end
	-- Room in front.
	local size = Vector3.new(2 * (HALF.X - EDGE), 2 * (HALF.Y - EDGE), EDGE)
	local out = wall:VectorToWorldSpace(front * Config.Clearance)
	local room = Vector3.new(size.X, 2 * (HALF.Y - FLOOR_GAP), size.Z)
	if workspace:Blockcast(wall * CFrame.new(centre + front * SKIN), room, out, attempt.params) then
		return nil
	end
	-- Allowed, flat wall behind the whole opening.
	local walls: Walls = {}
	for column = 0, COLUMNS do
		for row = 0, ROWS do
			local x, y = (column / COLUMNS - 0.5) * size.X, (row / ROWS - 0.5) * size.Y
			local part = wallAt(attempt, centre + Vector3.new(x, y, 0), Config.Clearance)
			if not part then
				return nil
			end
			walls[part] = true
		end
	end
	for _, other in others do
		if moveOff(attempt, other) ~= Vector3.zero then
			return nil
		end
	end
	return walls
end

-- Lowers a spot that already fits onto a floor just below it. The spot stays where it was if that doesn't fit too.
local function snapToFloor(attempt: Attempt, others: { PortalMath.Portal }, walls: Walls): Walls
	local bottom = attempt.centre - Vector3.yAxis * (HALF.Y - EDGE) - Vector3.zAxis * SKIN
	-- A block, not a ray: a gate's middle can sit right on a seam between two floor parts.
	local floor = workspace:Blockcast(
		attempt.wall * CFrame.new(bottom),
		Vector3.new(1, EDGE, EDGE),
		-Vector3.yAxis * (Config.FloorSnap + EDGE),
		attempt.params
	)
	local gap = if floor then floor.Distance - EDGE / 2 else 0
	if gap <= SETTLED then
		return walls
	end
	local before = attempt.centre
	attempt.centre -= Vector3.yAxis * gap
	-- The wall itself can end a little above the floor, and then the opening stops at its edge.
	attempt.centre += fitAxis(attempt, Y, HALF.Y, X, HALF.X) or Vector3.zero
	-- The drop comes on top of MaxSlide: a slide to a corner has nearly used that up.
	local lowered = validate(attempt, others, Config.MaxSlide + Config.FloorSnap)
	if not lowered then
		attempt.centre = before
	end
	return lowered or walls
end

-- Under a shuttle there are two fixed places, and no sliding: the nearer one to the aim, else the other.
local function underPanel(hit: RaycastResult, others: { PortalMath.Portal }): (CFrame?, CFrame?)
	local panel = hit.Instance :: BasePart
	for _, offset in Flat.slots(Config.SlotOffset, panel.CFrame:PointToObjectSpace(hit.Position).X) do
		local cframe = panel.CFrame * offset
		local taken = false
		for _, other in others do
			taken = taken or (other.cframe.Position - cframe.Position).Magnitude < Config.SlotOffset
		end
		if not taken then
			return cframe, offset
		end
	end
	return nil, nil
end

-- Where the portal would go when aiming from `origin` along `direction`, and the wall parts it would be on. When there is
-- no such place both are nil and the third result says why (Placement.Reason).
-- On a moving panel the walls are none, and the panel and the place on it come fourth and fifth.
-- `others` are the portals to keep clear of. Characters never block a portal: other players are shown slightly
-- in the past, so the client and the server would disagree about them.
function Placement.find(
	origin: Vector3,
	direction: Vector3,
	others: { PortalMath.Portal },
	characters: { Instance },
	requireMarked: boolean
): (CFrame?, Walls?, number?, BasePart?, CFrame?)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local hit = workspace:Raycast(origin, direction * Config.PlaceRange, params)
	if not hit then
		return nil, nil, Reason.TooFar, nil, nil
	end
	if
		hit.Normal.Y < -0.999
		and PortalHosts.isEnabled()
		and hit.Instance:HasTag(Config.WallTag)
		and PortalHosts.get(hit.Instance.Name) == hit.Instance
	then
		local cframe, offset = underPanel(hit, others)
		if not cframe then
			return nil, nil, Reason.Taken, nil, nil
		end
		return cframe, {}, nil, hit.Instance :: BasePart, offset
	end
	if not canHoldPortal(hit, requireMarked) then
		return nil, nil, if requireMarked then Reason.NotAGate else Reason.NoRoom, nil, nil
	end

	local attempt: Attempt = {
		wall = CFrame.lookAlong(hit.Position, hit.Normal),
		centre = Vector3.zero,
		params = params,
		requireMarked = requireMarked,
	}
	-- Once another portal has pushed this one aside, running out of room is that portal's doing.
	local refusal = Reason.NoRoom
	for _ = 1, MAX_PASSES do
		local before = attempt.centre
		-- One axis can have no room until the other has moved, as beside a gate's side rail. `validate` has the last word.
		attempt.centre += fitAxis(attempt, Y, HALF.Y, X, HALF.X) or Vector3.zero
		attempt.centre += fitAxis(attempt, X, HALF.X, Y, HALF.Y) or Vector3.zero
		for _, other in others do
			local away = moveOff(attempt, other)
			if away ~= Vector3.zero then
				refusal = Reason.Taken
				attempt.centre += away
			end
		end
		if (attempt.centre - before).Magnitude < SETTLED then
			local walls = validate(attempt, others, Config.MaxSlide)
			if not walls then
				break
			end
			if requireMarked then
				walls = snapToFloor(attempt, others, walls)
			end
			return attempt.wall * CFrame.new(attempt.centre), walls, nil, nil, nil
		end
	end
	return nil, nil, refusal, nil, nil
end

-- Where a player is aiming from and in which direction, or no direction if their camera makes no sense.
-- The client controls its camera, so an origin far from the head, or behind a wall, is replaced by the head.
function Placement.aim(camera: CFrame, root: BasePart, characters: { Instance }): (Vector3, Vector3?)
	local eye = root.Position + EYE_HEIGHT
	local length = camera.LookVector.Magnitude
	if not (length > 0.5 and length < 2) then -- also false for NaN
		return eye, nil
	end
	local direction = camera.LookVector.Unit
	local offset = camera.Position - eye
	if not (offset.Magnitude <= Config.MaxAimOffset) then
		return eye, direction
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	return if workspace:Raycast(eye, offset, params) then eye else camera.Position, direction
end

return Placement
