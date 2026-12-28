--!strict
-- How hard the parts of a building are to take down: the four strength classes. Plain values only, so the Lune
-- tests can load this file. A piece's class is its `Strength` attribute. Points per bullet are in StructureDamage.

local Strength = {
	-- A "bite" class is voxel-cut: bullets on one spot add up to `points`, which cuts a hole of `radius`.
	bites = {
		weak = { points = 120, radius = 3, forget = 30 },
		normal = { points = 300, radius = 2, forget = 60 },
	} :: { [string]: { points: number, radius: number, forget: number } },
	glassPoints = 30, -- glass and signs are always weak, and take less than a weak wall

	-- A reinforced piece is never cut. It has one pool of points that is only refilled by a reset.
	pool = 20000, -- pillar, core panel. The ring girder is the frame: it only falls with its storey
	floorPool = 15000, -- a reinforced floor bay (role slab or roof)
	-- Share of the pool left at which the piece shows damage
	chipped = 0.67, -- the two cladding blocks nearest the hit fall off
	bare = 0.33, -- all cladding gone, bare steel
	-- A support the fall limits hold back stops at this share of its pool, so it still takes work afterwards
	reserve = 0.1,
	sag = 0.5, -- studs a `SagsWith` floor tile drops when that support is lost
	held = { 40, 42, 48 }, -- colour of a support the fall limits hold back
	-- The bent bar a destroyed pillar leaves: how thick, and how far its knee is out of line
	stump = { thick = 0.8, bend = 1.2 },

	-- What a Burst grenade does to buildings
	burst = {
		weakRadius = 5, -- hole
		weakReach = 5, -- studs from the blast to the part
		normalPoints = 150, -- wear, so two on one spot make a hole
		spot = 5, -- two thrown grenades never lie as close together as two bullets hit
		normalRadius = 3,
		normalReach = 4,
		reinforcedPoints = 600, -- to the nearest reinforced piece in line of sight
		reinforcedReach = 6,
	},

	-- What an RPG's blast does: one breach, in one wall it can see. Its direct hit adds no wear to a wall.
	rocket = {
		weakRadius = 5,
		weakReach = 5,
		normalRadius = 3, -- the ragged edge
		normalReach = 4,
		reinforcedPoints = 600,
		reinforcedReach = 6,
		-- Aimed low on a flat wall, it also clears a doorway down to the wall's foot
		door = { width = 4, height = 6, aim = 7, maxThickness = 4 },
	},

	-- Whole storeys falling, per match
	limits = {
		notBefore = 180, -- seconds after the round starts
		between = 120, -- seconds from one fall to the next
		quota = { tower = 1, building = 2 } :: { [string]: number }, -- by the structure's Kind
	},
}

return Strength
