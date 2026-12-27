--!strict
-- The under layer of the city in play.
return {
	-- Terrain water on the parts the bake tags "CityPuddle". `rise` is the surface above the floor, `depth` how far the
	-- water block reaches down: thinner than every floor slab, so that nothing hangs out below.
	puddles = {
		tag = "CityPuddle",
		rise = 0.2,
		depth = 1.8,
	},
}
