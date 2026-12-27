--!strict
-- Every tuning number for living signs. Plain values only, so the Lune tests can load this file.
-- No pattern may flash more than three times in one second: lune run test-signs checks it.

return {
	-- Light levels: 1 is the baked look, 0 is a tube without current.
	sequence = {
		step = 0.35, -- seconds between two strokes
		hold = 7, -- seconds with everything lit
		gap = 0.8, -- seconds with everything out
	},
	chase = {
		step = 0.22, -- seconds the dark spot stays on one stroke
		minPeriod = 1.4, -- seconds before the same stroke dims again
		dim = 0.3,
	},
	buzz = {
		slot = 0.5, -- at most one dip in each slot
		burstSlots = 5,
		burstShare = 0.22, -- share of bursts that flicker at all
		dipShare = 0.75, -- share of slots in such a burst that dip
		dip = 0.09, -- seconds
		dim = 0.25,
	},
	page = { hold = 6 }, -- seconds one picture stays

	-- Frame cost. Signs farther away stand still at full light.
	near = 170, -- studs
	nearSlack = 20,
	distanceChecks = 8, -- signs per frame
	strokeChecks = 220, -- strokes per frame
	writes = 60, -- changed properties per frame; a sign that has started is always finished

	-- Colours of dead things
	unlitTube = { 30, 30, 36 }, -- a tube at level 0
	deadGlass = { 66, 69, 76 },

	death = {
		-- { seconds after the hit, light level }. The first is the hit itself. The last flicker that is allowed
		-- glows down until the sign is dead after `seconds`.
		stutter = { { 0, 0 }, { 0.09, 0.8 }, { 0.19, 0 }, { 0.29, 0.55 } },
		seconds = 1.2, -- the last flicker fades out until here
		flashesPerSecond = 3, -- never more; the hit flash counts, and so do dips just before it
		fresh = 1.5, -- a sign that broke longer ago than this is simply dead
		distance = 350, -- studs; farther away it just goes dark
		shows = 6, -- at the same time; more signs just go dark
	},
	sparks = {
		count = 40,
		speed = { 10, 30 },
		life = { 0.2, 0.75 },
		size = 0.7,
		squash = -1.5, -- below 0 draws each spark out into a streak
		brightness = 8,
		drop = 55, -- studs per second squared
		colour = { 255, 214, 150 },
		flashSeconds = 0.1,
		flashRange = 22,
		flashBrightness = 5,
	},
}
