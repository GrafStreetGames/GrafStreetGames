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
	PlaceCooldown = 0.25,

	-- How many portals one shot can pass through.
	MaxShotHops = 4,
})
