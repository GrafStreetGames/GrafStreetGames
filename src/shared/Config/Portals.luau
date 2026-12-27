--!strict
-- Every tuning number for portals.
return table.freeze({
	-- Opening, in studs. Characters are about 5 tall and 4 wide with arms.
	Size = Vector2.new(6, 8),

	-- Maps choose where portals go by tagging wall parts with this CollectionService tag.
	WallTag = "PortalWall",
	-- Set to true once maps are tagged. Until then every wall counts.
	RequireMarkedWalls = false,
	-- How far a wall may lean before it counts as floor or ceiling, in degrees from vertical.
	MaxWallTilt = 15,

	PlaceRange = 500,
	-- Seconds between two placements of the same portal.
	PlaceCooldown = 0.25,
	-- How far a portal may slide from the aim point to find room. 5 reaches the corner of a 6 by 8 opening.
	MaxSlide = 5,
	-- Free space needed in front of an opening, so whoever comes out has somewhere to stand.
	Clearance = 3.5,
	-- How far the camera may be from the head before the aim starts at the head instead.
	MaxAimOffset = 8,

	-- How close to a wall a character's middle can get, plus a little. Travel happens at this distance,
	-- because the wall behind a portal is solid. Raise it if characters ever bump into the wall first.
	BodyRadius = 1.3,
	-- How far outside the opening a body may be and still get pulled in.
	EntryForgiveness = 1,

	-- How many portals one shot can pass through.
	MaxShotHops = 4,
})
