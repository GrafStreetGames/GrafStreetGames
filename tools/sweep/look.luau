--!strict
-- The look of the curved city's buildings, read by both front kits (parts/towers above y 70, street below it):
-- colours, the six companies (all our own) and which tower type and company each lot gets.

export type Colour = { rgb: { number }, material: string, shine: number, clear: number? }
export type Company = { tube: { number }, mark: { string } }
export type Lot = { type: string, company: string? }

local Look = {}

local function c(r: number, g: number, b: number, material: string, shine: number, clear: number?): Colour
	return { rgb = { r, g, b }, material = material, shine = shine, clear = clear }
end

-- Always name a material. The dark walls are matte and lean hard to teal: the low sun is so warm that a plain blue
-- grey turns brown in it, and a smooth or woven surface glares or reads as brick.
Look.colours = {
	run = c(112, 114, 118, "SmoothPlastic", 0.03), -- walls from the street to run height, pad frames
	coal = c(28, 60, 82, "Plaster", 0),
	slate = c(38, 72, 96, "Plaster", 0),
	steel = c(46, 82, 106, "Plaster", 0),
	deep = c(40, 44, 54, "SmoothPlastic", 0), -- waists, grooves, undersides, courses
	stone = c(96, 96, 92, "Plaster", 0), -- warm blocks
	ochre = c(156, 122, 80, "SmoothPlastic", 0),
	copper = c(150, 104, 78, "Metal", 0.08),
	rust = c(118, 80, 64, "SmoothPlastic", 0), -- low buildings only
	bone = c(186, 182, 172, "SmoothPlastic", 0), -- fins and thin slabs, under 5 % of a front
	glass = c(34, 40, 52, "Glass", 0.1), -- dark slots
	clear = c(70, 92, 110, "SmoothPlastic", 0, 0.8), -- before every real room; real glass burns out in the sun
	room = c(146, 112, 78, "SmoothPlastic", 0),
	roomCool = c(104, 110, 118, "SmoothPlastic", 0),
	board = c(12, 18, 26, "Plaster", 0), -- sign boxes: anything smoother washes out in the low sun
	lamp = c(255, 214, 160, "Neon", 0),
	line = c(255, 226, 178, "Neon", 0), -- the pale lines in grooves and under overhangs
} :: { [string]: Colour }

Look.companies = {
	ORVANE = { tube = { 40, 200, 240 }, mark = { ".###.", "#...#", "#.#.#", "#...#", ".###." } },
	TESSUM = { tube = { 255, 150, 30 }, mark = { "#####", "..#..", ".###.", "..#..", ".###." } },
	CALDUS = { tube = { 255, 84, 62 }, mark = { "#...#", "##.##", "#####", ".###.", "..#.." } },
	PALUDE = { tube = { 80, 232, 164 }, mark = { ".#.#.", "#.#.#", ".....", ".#.#.", "#.#.#" } },
	VESKAR = { tube = { 255, 224, 60 }, mark = { "##.##", "#...#", ".....", "#...#", "##.##" } },
	ESTUA = { tube = { 206, 232, 70 }, mark = { "#####", "#....", "###.#", "#....", "#####" } },
} :: { [string]: Company }

-- By lot id without the "t" of the twin, unless the twin differs. Types: HANGER, SPLIT, SHOULDER, STACK, DECK,
-- ROUND. A lot whose tower would end under 170 is built as CRATE whatever stands here.
Look.lots = {
	B1 = { type = "HANGER", company = "TESSUM" },
	B2 = { type = "SPLIT", company = "CALDUS" },
	B3 = { type = "SHOULDER", company = "ORVANE" },
	B4 = { type = "STACK", company = "VESKAR" },
	B5 = { type = "SHOULDER", company = "ORVANE" },
	-- The point halls wear their own colours (A orange, C cyan, D lime, E red): C, its twin A; D, its twin E.
	C = { type = "SHOULDER", company = "ORVANE" },
	Ct = { type = "SHOULDER", company = "TESSUM" },
	D = { type = "SPLIT", company = "ESTUA" },
	Dt = { type = "SPLIT", company = "CALDUS" },
	M1 = { type = "STACK", company = "PALUDE" },
	M2 = { type = "STACK", company = "PALUDE" },
	M3 = { type = "STACK", company = "ORVANE" },
	M4 = { type = "HANGER", company = "TESSUM" },
	M5 = { type = "SHOULDER", company = "VESKAR" },
	M6 = { type = "STACK", company = "VESKAR" },
	M7 = { type = "SHOULDER", company = "ESTUA" },
	M8 = { type = "SHOULDER", company = "TESSUM" },
	M9 = { type = "HANGER", company = "ESTUA" },
	M10 = { type = "SPLIT", company = "TESSUM" },
	M11 = { type = "HANGER", company = "PALUDE" },
	M12 = { type = "SHOULDER", company = "VESKAR" },
	M13 = { type = "STACK", company = "ORVANE" },
	M14 = { type = "SHOULDER", company = "ESTUA" },
	M15 = { type = "STACK", company = "TESSUM" },
	N1 = { type = "HANGER", company = "ESTUA" },
	N2 = { type = "SPLIT", company = "ORVANE" },
	N3 = { type = "SHOULDER", company = "TESSUM" },
	N4 = { type = "STACK", company = "PALUDE" },
	R1 = { type = "HANGER", company = "ORVANE" },
	R1t = { type = "DECK", company = "PALUDE" },
	R2 = { type = "SPLIT", company = "TESSUM" },
	R2t = { type = "DECK", company = "ESTUA" },
	R3 = { type = "SHOULDER", company = "CALDUS" },
	R3t = { type = "STACK", company = "VESKAR" },
	S1 = { type = "HANGER", company = "VESKAR" },
	S2 = { type = "STACK", company = "ESTUA" },
	S3 = { type = "STACK", company = "VESKAR" },
	S4 = { type = "STACK", company = "ORVANE" },
	S5 = { type = "SHOULDER", company = "PALUDE" },
	S6 = { type = "SPLIT", company = "CALDUS" },
	T = { type = "ROUND", company = "PALUDE" },
	V1 = { type = "HANGER", company = "VESKAR" },
	V2 = { type = "SHOULDER", company = "ESTUA" },
} :: { [string]: Lot }

return Look
