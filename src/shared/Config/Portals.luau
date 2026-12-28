--!strict
-- Every tuning number for portals.
return table.freeze({
	-- A player's portals close when they die, which frees their gates. A leaver's always close.
	CloseOnOwnerDeath = true,
	-- Seconds a closing pair waits for somebody who is going through it.
	CloseHold = 1,

	-- Opening, in studs: an upright oval that fits this box. Characters are about 5 tall and 4 wide with arms.
	Size = Vector2.new(6.5, 9),

	-- Portals under the flying shuttles, which then ride along. Off until it has been played. To try it, set the
	-- attribute "UndersidePortals" = true on Workspace before Play.
	UndersidePortals = false,
	-- The two places under a shuttle panel, this far left and right of its middle.
	SlotOffset = 3.5,
	-- From the root's centre to the top of the head, plus a little: a body trips this far below the portal.
	HeadReach = 2.4,
	-- How far below a shuttle's portal the root comes out.
	ExitGap = 2.5,
	-- The least speed out of a pair with an end that faces down.
	MinFlatExit = 8,
	-- The pitch the player looks with on coming out under a shuttle, in degrees.
	ShuttleLook = -60,

	-- Maps choose where portals go by tagging wall parts with this CollectionService tag.
	WallTag = "PortalWall",
	-- Portals go only on designed spots. Off, every upright anchored wall counts.
	RequireMarkedWalls = true,
	-- How far a wall may lean before it counts as floor or ceiling, in degrees from vertical.
	MaxWallTilt = 15,

	PlaceRange = 500,
	-- Seconds between two placements of the same portal.
	PlaceCooldown = 0.25,
	-- How far a portal may slide from the aim point to find room. It has to reach a corner
	-- of the box: 5.6 for 6.5 by 9.
	MaxSlide = 6,
	-- The same on a pad, measured from the aim point: enough to go round a portal or over a joint to the next piece.
	PadSlide = 10,
	-- On marked walls, an opening this close above the floor is lowered onto it, so it can be walked into. A gate
	-- panel aimed at its middle would otherwise leave a step of about 2 studs. 0 turns it off. Open for the team.
	FloorSnap = 2.5,
	-- Free space needed in front of an opening, so whoever comes out has somewhere to stand.
	Clearance = 4,
	-- How far the camera may be from the head before the aim starts at the head instead.
	-- First person needs little. More would let a modified client aim around corners.
	MaxAimOffset = 3,

	-- The wall behind a linked opening lets a body through from this distance. It has to be more than how close a
	-- body can get to a solid wall: 1.51 when running at one, where the head leans forward.
	BodyRadius = 1.75,
	-- How far a body may miss the opening and still be guided in.
	EntryForgiveness = 0.75,
	-- Walls that hold portals, and bodies passing through one, are in these collision groups. They ignore each
	-- other and collide with everything else.
	WallGroup = "PortalWall",
	BodyGroup = "InPortal",

	-- Combat remembers where a player aimed only this close to a linked portal, to turn that aim after a trip.
	-- More than the fastest body can cover in the step before one.
	AimMemoryRange = 20,

	-- How many portals one shot can pass through.
	MaxShotHops = 4,
	-- Coming out of a portal, how far each way along a shot to look for a body standing across the opening, and how
	-- many other parts it may have to step past there.
	ExitProbe = 4,
	ExitProbeParts = 12,
	-- Whose portals let a player's shots through: "Everyone" (as with walking), "Team", "Owner" or "Nobody".
	-- "Team" is the owner alone until there are teams. Open for the team to decide.
	ShotsThrough = "Everyone",
})
