--!strict
-- Play bounds of the city map, in studs. They live outside the model so that a new bake keeps them.
return table.freeze({
	-- Name of the map model in Workspace. Without it these rules do nothing.
	Model = "City",
	-- A player whose root falls below this dies. The lowest floor is the plaza at -24.
	KillHeight = -90,
	-- Inner faces of the invisible walls. They stop players, and shots too, since they collide.
	HalfWidth = 438,
	HalfLength = 478,
	WallBottom = -130,
	WallTop = 700,
})
