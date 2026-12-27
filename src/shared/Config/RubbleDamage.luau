--!strict
-- How hard falling rubble hits a player. FIRST GUESSES, not playtested. Plain values only, for the Lune tests.
-- A storey is 12 studs with 10 of air, so a ceiling falls only about 5 studs before it reaches a head, and a roof
-- through two storeys about 16. In a whole-building collapse about half the chunks are under 350 cubic studs and about
-- 30% are over 900.

local RubbleDamage = {
	-- Size, in cubic studs of colliding voxels
	minVolume = 64, -- this and smaller never hurt
	lethalVolume = 600, -- this and bigger can kill

	-- Studs fallen before touching the player
	minFall = 2, -- less is a piece settling
	lethalFall = 14, -- more than a storey

	-- Speed towards the player, studs/s. Chunks are capped at 70, reached after 12.5 studs, so this only tells a
	-- square hit from a glancing or braked one: it says nothing about height.
	minSpeed = 20,
	fullSpeed = 50,

	-- When a fall starts and ends
	fallingSpeed = 8, -- slower downward movement is settling or being pushed
	landingShare = 0.5, -- below this share of its fastest descent the piece has landed on something
	landingSeconds = 0.1, -- a landing piece still hits this long, because the contact itself brakes it

	killShare = 0.95, -- a hit worth this share of full health or more kills, so nobody is left with a sliver

	reach = 0.3, -- studs around the player's body that count as touching

	-- A piece landing on rubble that already presses on a player hits them through it
	pressGap = 1, -- studs of air between pieces that still count as pressing
	pressHeight = 40, -- how far up over the player the pile is followed
}

return RubbleDamage
