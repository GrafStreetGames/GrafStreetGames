--!strict
-- How hard falling rubble hits a player. FIRST GUESSES, not playtested. Plain values only, for the Lune tests.
-- A storey is 14 studs. In a whole-building collapse about half the chunks are under 350 cubic studs and about
-- 30% are over 900.

local RubbleDamage = {
	-- Size, in cubic studs of colliding voxels
	minVolume = 64, -- this and smaller never hurt
	lethalVolume = 900, -- this and bigger can kill

	-- Studs fallen before touching the player
	minFall = 8, -- about what a ground-floor ceiling falls before it reaches a head
	lethalFall = 24, -- about two storeys

	-- Speed towards the player, studs/s. Chunks are capped at 70, reached after 12.5 studs, so this only tells a
	-- square hit from a glancing or braked one: it says nothing about height.
	minSpeed = 25,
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
