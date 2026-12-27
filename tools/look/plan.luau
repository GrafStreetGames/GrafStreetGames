--!strict
-- The layout of the look scene: about 220 x 220 studs that three fixed cameras can frame, plus a skyline.
-- North is -z. The plaza floor is y = 0, the walkway deck y = 36, the lower city y = -70.
-- Change a number here, never in a unit.

export type Block = {
	name: string,
	x: number,
	z: number,
	w: number,
	d: number,
	base: number,
	top: number,
	wall: string,
	light: string,
	lit: number,
}
export type Camera = { name: string, from: { number }, at: { number }, fov: number }

local Plan = {}

Plan.floor = { plaza = 0, highway = 6, deck = 36, rail = 44, bridge = 64, lower = -70 }

-- Solid block under the plaza and the western yard.
Plan.podium = { x = -116, z = -180, w = 148, d = 254, bottom = -96 }
Plan.plaza = { x = -60, z = -104, w = 92, d = 178 }
-- Where water stands on the stone: darker and smoother, on the same level as the rest.
Plan.puddles = {
	{ x = -20, z = 20, w = 18, d = 11 },
	{ x = 4, z = -4, w = 14, d = 9 },
	{ x = -44, z = -22, w = 12, d = 18 },
	{ x = 12, z = 36, w = 10, d = 8 },
	{ x = -14, z = -62, w = 20, d = 10 },
}
-- Canopy tree: the shelter in the middle of the plaza.
Plan.canopy = { x = -9, z = -46 }
-- Frame lanterns on the plaza. height is the top of the frame.
Plan.lamps = {
	{ x = -24, z = 24, height = 13 },
	{ x = 26, z = -5, height = 13 },
	{ x = -29, z = -26, height = 13 },
	{ x = 17, z = -40, height = 13 },
	{ x = -27, z = -84, height = 13 },
	{ x = 24, z = -84, height = 13 },
	{ x = -10, z = 62, height = 11 },
}

-- Long pieces running along z, from z1 (north) to z2 (south). top is the walking or driving surface.
Plan.viaduct = { x = -58, w = 12, z1 = -280, z2 = 140, top = 44, thick = 4 }
Plan.highway = { x = 40, w = 20, z1 = -330, z2 = 215, top = 6, thick = 3 }
Plan.deck = { x = 70, w = 12, z1 = -70, z2 = 124, top = 36, thick = 2 }
Plan.deckLink = { x = 82, w = 42, z1 = -26, z2 = -14, top = 36, thick = 2 }
-- Runs along x.
Plan.bridge = { x1 = -68, x2 = 150, z = -106, d = 8, top = 64, thick = 3 }
-- Water tower in the canyon between the deck and the eastern buildings; x and z are its middle.
Plan.tank = { x = 106, z = -66, base = -70, low = 45, high = 60, radius = 7 }

local function block(
	name: string,
	x: number,
	z: number,
	w: number,
	d: number,
	base: number,
	top: number,
	wall: string,
	light: string,
	lit: number
): Block
	return {
		name = name,
		x = x,
		z = z,
		w = w,
		d = d,
		base = base,
		top = top,
		wall = wall,
		light = light,
		lit = lit,
	}
end

-- Full voxel detail.
Plan.near = {
	block("Arcade", -100, -72, 40, 100, 0, 36, "wallWarm", "coral", 0.5),
	block("Corner", -42, -146, 32, 34, 0, 56, "wallBrown", "amber", 0.4),
	block("Landmark", 0, -172, 30, 30, 0, 148, "wallWarm", "amberPale", 0.92),
	block("Stack", -112, -150, 44, 58, 0, 96, "wallSlate", "orange", 0.22),
	block("Terraces", 106, 52, 46, 50, -70, 70, "wallGrey", "amber", 0.3),
	block("Shops", 124, -60, 46, 60, -70, 64, "wallBrown", "orange", 0.35),
	block("Machine", 108, -134, 48, 56, -70, 52, "wallSlate", "mint", 0.2),
	block("Tenement", 64, -190, 26, 30, -70, 104, "wallRust", "orange", 0.3),
	-- South edge of the plaza; they face north.
	block("Quay", -44, 74, 26, 34, 0, 50, "wallBrown", "orange", 0.4),
	block("Press", -2, 74, 24, 30, 0, 64, "wallSlate", "amber", 0.4),
	block("Depot", 23, 79, 15, 30, 0, 44, "wallRust", "coral", 0.4),
	block("Annex", -108, 44, 44, 30, 0, 72, "wallGrey", "amber", 0.35),
}

-- Middle and far: outline, ledges, windows.
Plan.far = {
	block("T01", -172, -260, 44, 40, -70, 190, "wallBlue", "cyan", 0.18),
	block("T02", -90, -268, 40, 36, -70, 230, "wallWarm", "amber", 0.2),
	block("T03", -46, -322, 52, 44, -70, 280, "wallSlate", "cream", 0.24),
	block("T04", 34, -278, 36, 36, -70, 170, "wallBrown", "orange", 0.28),
	block("T05", 100, -262, 44, 44, -70, 214, "wallBlue", "mint", 0.3),
	block("T06", 164, -204, 48, 48, -70, 246, "wallSlate", "amber", 0.18),
	block("T07", 196, -96, 44, 50, -70, 176, "wallBrown", "orange", 0.25),
	block("T08", 210, 16, 50, 44, -70, 226, "wallBlue", "cyan", 0.22),
	block("T09", 130, -400, 64, 50, -70, 330, "wallSlate", "mint", 0.16),
	block("T10", 0, -460, 80, 50, -70, 370, "wallBlue", "amber", 0.12),
	block("T11", -150, -420, 60, 50, -70, 300, "wallSlate", "cyan", 0.16),
	block("T12", -220, -140, 44, 60, -70, 204, "wallWarm", "amber", 0.2),
	block("T13", -200, 20, 50, 50, -70, 140, "wallBrown", "coral", 0.25),
	block("T14", 250, -320, 70, 60, -70, 300, "wallBlue", "orange", 0.14),
	block("T15", -90, 170, 60, 50, -70, 130, "wallSlate", "amber", 0.25),
	block("T16", 110, 190, 60, 60, -70, 176, "wallWarm", "cyan", 0.2),
	block("T17", -36, 190, 44, 44, -70, 236, "wallBlue", "amber", 0.22),
	block("T18", 28, 160, 50, 50, -70, 290, "wallSlate", "cyan", 0.2),
	block("T19", -190, 140, 50, 60, -70, 200, "wallBrown", "coral", 0.25),
	block("T20", 184, 104, 46, 50, -70, 230, "wallWarm", "orange", 0.22),
}

-- Roofs seen from above, on the lower city floor.
Plan.low = {
	block("L01", 34, -120, 26, 40, -70, -14, "wallWarm", "amber", 0.4),
	block("L02", 36, -60, 28, 44, -70, -22, "wallBrown", "orange", 0.45),
	block("L03", 36, 0, 30, 50, -70, -12, "wallGrey", "coral", 0.5),
	block("L04", 36, 66, 34, 50, -70, -20, "wallWarm", "amber", 0.4),
	block("L05", 176, -140, 34, 60, -70, 6, "wallBrown", "orange", 0.4),
	block("L06", 186, -30, 26, 40, -70, 22, "wallSlate", "amber", 0.35),
	block("L07", 166, 60, 40, 40, -70, 10, "wallWarm", "coral", 0.4),
	block("L08", -168, -110, 44, 60, -70, 14, "wallBrown", "amber", 0.4),
	block("L09", -164, -20, 44, 60, -70, 30, "wallWarm", "orange", 0.35),
	block("L10", -166, 70, 46, 60, -70, 8, "wallSlate", "amber", 0.4),
	block("L11", -60, -230, 50, 34, -70, 34, "wallBrown", "orange", 0.4),
	block("L12", 20, -226, 40, 30, -70, 26, "wallWarm", "coral", 0.4),
	block("L13", 100, -200, 50, 40, -70, 20, "wallSlate", "amber", 0.35),
	block("L14", 88, -52, 30, 34, -70, -8, "wallBrown", "amber", 0.45),
	block("L15", 90, -8, 28, 40, -70, 4, "wallWarm", "coral", 0.45),
}

Plan.cameras = {
	{ name = "plaza", from = { 6, 5.5, 44 }, at = { -5, 36, -36 }, fov = 74 },
	{ name = "deck", from = { 80, 45, 46 }, at = { 98, 41, -40 }, fov = 60 },
	{ name = "aerial", from = { 66, 112, 124 }, at = { 10, 66, -60 }, fov = 60 },
	{ name = "walk-arcade", from = { -8, 5, 14 }, at = { -70, 16, -34 }, fov = 70 },
	{ name = "walk-deck", from = { 76, 41, -20 }, at = { 112, 45, -84 }, fov = 70 },
	{ name = "south", from = { -4, 5, -62 }, at = { -34, 11, 20 }, fov = 70 },
	{ name = "deck-west", from = { 72, 41, 70 }, at = { 0, 28, -40 }, fov = 70 },
	{ name = "walk-north", from = { 22, 5, -58 }, at = { -34, 20, -130 }, fov = 70 },
} :: { Camera }

return Plan
