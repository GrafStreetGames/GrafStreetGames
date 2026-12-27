--!strict
-- The under layer of the city in play.
return {
	-- Terrain water on the parts the bake tags "CityPuddle", each the bed of a basin cut out of the floor. `rise` is the
	-- surface above the bed, `depth` how far the water block reaches down: one whole terrain voxel, because a
	-- shallower fill is drawn under the bed and cannot be seen.
	puddles = {
		tag = "CityPuddle",
		rise = 0.55,
		depth = 4,
	},
}
