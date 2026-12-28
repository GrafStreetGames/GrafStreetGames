--!strict
-- Every tuning number for destruction. Plain values only, so the Lune tests can load this file.
-- Bullets have their own numbers in Config/StructureDamage.

export type Material = {
	strength: number, -- higher resists more; a hit needs power / strength of at least `minRatio`
	inner: { number }?, -- colour of a freshly broken face
	pane: boolean?, -- goes as a whole connected pane
	strips: boolean?, -- falls as bent-looking strips
}

local function m(strength: number, inner: { number }?, strips: boolean?): Material
	return { strength = strength, inner = inner, strips = strips }
end

-- The material classes of the tagging contract (the `Mat` attribute).
local materials: { [string]: Material } = {
	concrete = m(3, { 138, 134, 130 }),
	brick = m(2.5, { 150, 92, 76 }),
	cladding = m(1.5, { 122, 116, 112 }, true),
	steel = m(4, { 120, 122, 128 }, true),
	wood = m(1.5, { 150, 118, 92 }, true),
	glass = { strength = 0.5, pane = true },
	sign = m(0.5),
	prop = m(1, { 138, 134, 130 }),
}

local Destruction = {
	materials = materials,
	defaultMaterial = m(2),

	-- Holes
	minRatio = 0.2, -- power / strength below this does nothing
	radiusExponent = 0.4,
	radiusScaleMin = 0.4,
	radiusScaleMax = 1.3,
	maxRadius = 16,
	roughness = 0.22, -- edge jitter, as a share of the radius
	rimWidth = 1, -- studs of broken face painted in the inner colour
	cutUnit = 1,
	fallbackUnit = 2,
	removeWholeVolume = 27, -- over budget: boxes up to this size just go, bigger ones stay

	-- Server limits
	maxExtraParts = 3000, -- whole map
	maxExtraShare = 3, -- per structure, share of its intact parts
	minExtraPerStructure = 400, -- so that very simple structures can still be holed
	workSeconds = 0.002, -- damage work per frame
	planShare = 0.6, -- share of the chunk time per frame for cutting up sections; the rest lets chunks go

	collapseEnabled = true, -- false: holes only, nothing falls
	-- A structure with a `Stage` above this is left whole: only its window glass breaks. 1: the curved city's walls,
	-- end-room floors and bridge railings break (docs/MAP_SWEEP.md says which)
	cityStage = 1,

	-- Support: a piece fails below this share of its intact Volume
	volumeLimit = {
		pier = 0.5,
		girder = 0.5,
		core = 0.5,
		ring = 0.5,
		slab = 0.4,
		wall = 0.25,
		roof = 0.25,
		stair = 0.25,
		facade = 0.25,
		prop = 0.25,
		foundation = 0,
	} :: { [string]: number },
	-- ... and when fewer than this share of its RestsOn pieces are alive
	supportNeeded = {
		pier = 0.5,
		girder = 1, -- both ends
		core = 0.5,
		ring = 0.25, -- hung from the core
		slab = 0.5,
		wall = 0.5,
		roof = 0.5,
		stair = 0.5,
		facade = 1, -- goes with its host
		prop = 0.5,
		foundation = 0,
	} :: { [string]: number },
	storeyPierShare = 0.4, -- under this share of a storey's supports (piers and core panels), it and everything above fall

	-- Chunks: broken-off sections that fall with physics and stay for the whole match
	chunk = {
		maxSize = { 16, 12, 16 },
		crumbSize = 1.5, -- only groups with every side this small fade away
		perFall = 24,
		minPerFall = 12,
		maxMoving = 24, -- others wait, anchored and solid
		storeyDelay = 0.12, -- the lowest storey goes at once, each higher one this much later
		density = 2.4,
		friction = 0.9,
		breakupFriction = 0.05, -- while the section comes apart
		breakupSeconds = 2.5,
		elasticity = 0,
		kickSpeed = 3,
		outwardSpeed = 4, -- on top of that, away from the middle of the falling section
		kickSpin = 1.5,
		maxKicks = 4,
		maxSideSpeed = 5,
		maxUpSpeed = 4,
		maxFallSpeed = 70,
		maxSpin = 2.5,
		restSpeed = 0.6,
		restSpin = 0.25,
		restSeconds = 0.5,
		checkSeconds = 0.12, -- between two looks at whether a chunk can rest
		minDrop = 3,
		forceRestSeconds = 8,
		forceRestSpeed = 1.5,
		giveUpSeconds = 10, -- after this it also rests on something that moves, below giveUpSpeed; at twice this
		-- at any speed
		giveUpSpeed = 3,
		glassSpeed = 30,
		wakeMargin = 0.5,
		wakeMove = 0.3,
		hardSeconds = 15, -- still moving after this long: set down on what is below
		-- The ground
		groundSink = 0.3, -- how deep a corner may sit in it
		groundReach = 12, -- how far above a corner its surface is looked for
		sunkDepth = 1, -- a moving chunk's middle this far under it is put back
		-- A slab resting on its thin edge is pushed over
		tipThickness = 3.5,
		tipHeight = 8,
		tipSpin = 1.6,
	},

	-- Breaking on landing: a chunk stays whole in the air and goes to pieces where it hits.
	shatter = {
		speed = 24, -- landings slower than this (about 1.5 studs of fall) leave it whole
		sunk = 1.5, -- studs: a chunk that came down this far without such a blow breaks before it rests
		fullSpeed = 65, -- from here on it breaks into as many pieces as it can
		smallest = 40, -- cubic studs; less than this lands in one piece
		-- Shares of the volume. Fine: near players and on the outside of a heap. Coarse: everything else.
		fineShares = { large = 0.45, medium = 0.4, small = 0.15 },
		coarseShares = { large = 0.58, medium = 0.37, small = 0.05 },
		-- Usual cubic studs of one piece: a slab of 7 x 7 x 2, a block of 4 x 4 x 2, a lump of 2 x 2 x 2.
		pieceVolume = { large = 100, medium = 34, small = 9 },
		sizeSpread = 0.5, -- pieces of a kind differ by up to this share
		minVolume = 4, -- nothing solid comes out smaller, however often it breaks
		maxCells = 400, -- per chunk; bigger ones are cut along coarser voxels
		paintShare = 0.25, -- of the voxels at a break, painted as broken face
		scatter = 0.35, -- how far small pieces stray from the contact, as a share of the chunk
		turnCost = 12, -- studs of extra distance for going round a corner of the building
		fineVolume = 26, -- cubic studs per piece, for how many pieces a chunk may give
		finePieces = 30,
		coarseVolume = 80,
		coarsePieces = 16,
		fairPieces = 9, -- when many land at once, each gets at least this many
		waitSeconds = 6, -- landed and still waiting for room after this long: it breaks anyway
		solidDetail = 8, -- cubic studs; a detail this big turns solid once it lies still
		largestPiece = 220, -- cubic studs per piece on average at most, so that no great slab is left leaning
		raggedLandings = 3, -- up to this many at once: finer teeth along the breaks
		raggedBelow = 0.5, -- and only below this share of maxExtraParts
		-- As maxExtraParts fills, landings make fewer pieces; the last `partReserve` parts give only `reservePieces`.
		partScaleFrom = 0.15,
		partScaleTo = 0.35,
		partReserve = 1000,
		reservePieces = 3,
		nearPlayer = 60, -- studs: always fine
		outside = 0.6, -- of the way from the middle of the section to its edge: fine too
		maxMoving = 30, -- pieces in motion; past this, landed chunks wait whole until others rest
		-- A piece of a piece: only after another long fall, and only while it is still big.
		maxTimes = 2,
		againFall = 14,
		againVolume = 120,
		-- What a piece does right after the break
		keepSpeed = 0.25, -- share of the speed before the landing
		outward = 11, -- studs/s away from the contact, for small pieces; big ones get `heavy` of it
		heavy = 0.45,
		upward = 5,
		spin = 3.5,
		slipSeconds = 0.6,
		firmSeconds = 1.5, -- after it rests, until other broken pieces no longer sink into it
		slipFriction = 0.1,
		-- Limits while it settles
		motion = { maxSideSpeed = 14, maxUpSpeed = 8, maxFallSpeed = 70, maxSpin = 6 },
		restSeconds = 0.15,
		restSpeed = 1.5,
		restSpin = 0.8,
		forceRestSeconds = 2,
		giveUpSeconds = 5,
		giveUpSpeed = 3,
	},
	stripAt = 0.95, -- share of maxExtraParts from which resting chunks lose their loose trimmings
	maxPredicted = 12, -- moving chunks a client predicts, nearest first

	-- Players among rubble. How hard it hits is in Config/RubbleDamage.
	rubbleHurtsPlayers = true,
	player = {
		lookAhead = 0.25,
		pushSpeed = 24,
		maxUp = 20,
		watchRange = 60, -- chunks farther than this from every player are not checked
		-- Buried means rubble inside this box. It stays well within the torso: a bigger one also catches a player
		-- who only climbs or leans on rubble, and moves them about.
		body = { 1.2, 1.8, 0.6 },
		stuckSeconds = 0.2,
		moveRange = 12,
		pocket = 4, -- radius cut around a player with nowhere to go
		-- Shut in among resting rubble: no way on foot out to `trapRange` cells of `trapCell` studs.
		trapSeconds = 0.5, -- between two looks; moved after two that find no way out
		trapCell = 2,
		trapRange = 10,
		trapJump = 6, -- studs a player can jump up
		trapDrop = 40,
		rescueRange = 48, -- how far the free spot may be
		rescueRise = 12, -- ... and how far above or below the player
	},

	-- Volumes only rubble collides with: gate fronts, spawns and `RubbleFree` boxes
	guard = { spawnMargin = 4, spawnHeight = 12, roofAngle = 55, maxPanelDepth = 12 },
	rubbleLostBelow = -90, -- rubble that falls into the rifts, at the map's kill height, is gone
	paneLandingVolume = 64, -- cubic studs; rubble bigger than this breaks the glass it lands on

	-- Rubble a blast throws out of a wall (Destruction/Debris, server/DestructionRubble). No piece is big
	-- enough to hurt anybody: only what a building loses in sections does.
	debris = {
		minVolume = 8, -- cubic studs a blast must take out; a smaller bite leaves only chips
		bigFrom = 16, -- with at least this much out, a big piece is thrown ...
		twoBigFrom = 40, -- ... and with this much, two: one each way through the wall
		-- Big ones break in two where they land; medium and small ones come down whole.
		bigCount = 2, -- with `twoBigFrom` out
		maxMedium = 2,
		minSmall = 4,
		maxSmall = 5,
		bigSizes = { { 5, 3, 2 }, { 4, 3, 2.5 }, { 4.5, 2.5, 2 } },
		mediumSizes = { { 2, 1.5, 1.5 }, { 2.5, 1.5, 1.5 }, { 2, 2, 1.5 } },
		smallSizes = { { 1, 1, 1 }, { 1.5, 1, 1 }, { 1.5, 1.5, 1 }, { 1, 1, 1 } },
		solidVolume = 4, -- pieces from this size on block players; smaller ones are walked through
		awayShare = 0.55, -- of the pieces fly on, away from the blast; the rest drop on the shooter's side
		near = 2, -- studs from the wall where pieces land ...
		far = 4.5,
		spread = 2.5, -- ... and how far beside the opening
		margin = 0.75, -- a solid piece keeps this far from the opening's edge
		rise = 2.5, -- studs a thrown piece climbs before it falls
		hardSpeed = 24, -- a big piece landing faster than this breaks, once
		breakSpread = 3.5, -- how far the two halves jump apart
		maxFlying = 60,
		-- Limits on lying pieces. Past them the small and old ones fade first.
		maxLying = 60, -- whole server
		maxPerPlace = 16, -- within `place` studs of each other
		place = 12,
		fadeSeconds = 1.5,
	},

	-- What a grenade leaves on a wall it has not opened yet: chipped, split surface, gone with the wall
	scar = {
		proud = 0.12,
		shade = 0.5, -- of the wall's colour, for the deepest chips and the splits
		up = 2.5,
		splits = 3,
		reach = 3,
		-- The broken patch: from the middle { along, up, long, tall, shade, how far it stands proud }.
		patch = {
			{ -0.75, -0.75, 1.5, 1.5, 0.45, 0.14 },
			{ 0.75, 0, 1, 0.75, 0.55, 0.11 },
			{ -1.75, -0.25, 1, 1.25, 0.72, 0.09 },
			{ -0.25, 0.75, 1.75, 0.75, 0.68, 0.1 },
			{ 0, -1.75, 1.25, 1, 0.75, 0.08 },
			{ 0.5, -0.75, 0.75, 0.75, 0.62, 0.13 },
		},
	},

	-- A blast takes with it what it leaves thinner or lower than this (Destruction/Remnants) ...
	leastBlock = 3.5, -- a doorway leaves jambs no narrower than this
	-- ... and a sign falls once less than this share of the wall behind it is left.
	signHold = 0.8,
	-- Where it then lies (Destruction/SignFall). Studs.
	sign = {
		gaps = { 0.5, 3.5, 7 }, -- tried distances out from the wall
		shifts = { 0, 3, 7, 12 }, -- and to either side, before half the sign's width is added
		doorHeight = 5, -- wall behind it up to this height counts as beside the opening
		walled = 0.84, -- share of that wall which is good enough (an undamaged one has slits)
		upStep = 2, -- ground this far above the building's foot still counts as the ground
		uneven = 0.4, -- ground under it may differ by this much
		fallGravity = 100,
		fallSeconds = { 0.35, 0.9 }, -- shortest and longest fall
	},

	-- The jagged way of breaking (Destruction/Jagged, server/DestructionJagged), for the structures named in
	-- `walls`; the rest of the city keeps the round hole. An empty table switches it off.
	jagged = {
		walls = { ["R1/2"] = true } :: { [string]: boolean },
		least = 1.5, -- what holds no square of this size goes with the blast: no thin uprights stay
		shape = {
			aim = 8,
			width = 5,
			height = 7,
			lintel = { 0, 0.5, 1.5, 2.5, 3.5 },
			lowStumps = { 0, 0, 1 }, -- what stays beside the passage, low and high in turn
			highStumps = { 2.5, 3.5, 5 },
			sideColumns = { 2, 2 },
			columnWidths = { 1.5, 2, 2 },
			notches = 4,
			highRadius = 3.5,
			ring = 2.5,
			shardWidths = { 1.5, 2, 3 },
			shardHeights = { 1.5, 2, 3, 5, 6 },
			shifts = { -0.5, -0.3, 0.3, 0.45 },
			shades = { 0.72, 0.85, 1, 1.18 }, -- of the wall's colour; over 1 is lighter
			moved = 0.55,
			-- A blast that does not open the wall yet (a first grenade): blocks round the hit sink in and darken.
			crack = {
				radius = 3.5,
				widths = { 1.5, 2 },
				heights = { 1.5, 2, 3 },
				shifts = { -0.8, -0.6, -0.4, 0.35 },
				shades = { 0.5, 0.65, 0.8, 1.2 },
				moved = 0.8,
			},
		},
		-- Its rubble, over `debris` below: more of it, mixed, wider spread, and it stays.
		debris = {
			bigCount = 3,
			maxMedium = 4,
			minSmall = 6,
			maxSmall = 9,
			bigSizes = { { 5, 1.5, 1.5 }, { 6, 1, 2 }, { 3, 2.5, 2.5 }, { 3.5, 2, 3 } },
			mediumSizes = { { 2.5, 1.5, 1.5 }, { 2, 2, 2 }, { 3.5, 1, 1.5 } },
			smallSizes = { { 1, 1, 1 }, { 1.5, 1, 1 }, { 1.5, 1.5, 1.5 }, { 1, 0.5, 1.5 } },
			near = 2,
			far = 9,
			spread = 6,
			hardSpeed = 1000, -- slabs do not break again
			maxLying = 100, -- of this kind, whole server
			maxPerPlace = 48,
		},
	},

	-- Client effects
	maxDebris = 250, -- parts in the pool; the oldest are used again
	chipsPerLanding = 14, -- at full speed, for a chunk of 1000 cubic studs
	debrisSeconds = 3,
	debrisFade = 0.8,
	gravity = 120,
}

return Destruction
