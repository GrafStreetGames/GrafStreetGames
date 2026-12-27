--!strict
-- How hard falling rubble hits a player. Plain values only, for the Lune tests.
-- A storey is 12 studs with 10 of air, and a ceiling touches a head after only 2 to 5 studs of fall. The aim: a
-- whole building coming down on somebody on its ground floor usually kills, a corner falling right above costs about
-- 30 to 60 health, and a small piece or a short fall does nothing. Set from contacts logged in Studio.

local RubbleDamage = {
	-- Size, in cubic studs of colliding voxels
	minVolume = 100, -- this and smaller never hurt
	lethalVolume = 300, -- this and bigger can kill

	-- Studs fallen before touching the player
	minFall = 1, -- less is a piece settling
	lethalFall = 5, -- a storey coming down

	-- Speed towards the player, studs/s. Chunks are capped at 70, reached after 12.5 studs, so this only tells a
	-- square hit from a glancing or braked one: it says nothing about height.
	minSpeed = 10,
	fullSpeed = 40,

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
