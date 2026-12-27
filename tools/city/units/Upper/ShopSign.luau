--!strict
-- The one place a shop sign is made: a dark board on brackets with a thin light rim, a voxel picture of what is sold
-- and the shop's name. Names and pictures are our own. A stand-in until the living signs (world/city-signs) are on
-- this branch: then this function can call LiveSigns.place instead. It neither breaks nor goes dark yet.
local Kit = require("../../kit")
local Lib = require("./Lib")

type Rgb = Lib.Rgb

export type Trade = {
	kind: string,
	names: { string },
	colour: Rgb, -- for Neon, which looks brighter than this
	text: Rgb,
	icon: { { number } }, -- boxes on a grid of 6 x 6: a0, y0, a1, y1
}

local Sign = {}

-- Five kinds of shop. They take turns along a street, so that no two neighbours are alike.
Sign.trades = {
	{
		kind = "cafe",
		names = { "MOKKU", "DEMI", "KOFA BAR" },
		colour = { 214, 138, 44 },
		text = { 255, 208, 128 },
		icon = {
			{ 0.5, 0, 4.5, 3.5 },
			{ 4.5, 1, 6, 1.8 },
			{ 4.5, 2.4, 6, 3.2 },
			{ 1.5, 4.3, 2.3, 6 },
			{ 3, 4.3, 3.8, 5.6 },
		},
	},
	{
		kind = "clothes",
		names = { "LOOMA", "SEAM", "VELA WEAR" },
		colour = { 214, 92, 80 },
		text = { 255, 164, 150 },
		icon = {
			{ 1.5, 0, 4.5, 4.4 },
			{ 0, 2.8, 1.5, 5 },
			{ 4.5, 2.8, 6, 5 },
			{ 1.5, 4.4, 2.4, 5.6 },
			{ 3.6, 4.4, 4.5, 5.6 },
		},
	},
	{
		kind = "noodles",
		names = { "RAMU", "SLURP BAR", "UDO" },
		colour = { 220, 72, 38 },
		text = { 255, 142, 96 },
		icon = { { 0, 2, 6, 3.4 }, { 1, 0, 5, 2 }, { 1.2, 3.9, 2, 6 }, { 3.4, 3.9, 4.2, 6 } },
	},
	{
		kind = "electronics",
		names = { "PIXO", "OHMEN", "TAKTIK" },
		colour = { 48, 170, 190 },
		text = { 130, 236, 244 },
		icon = {
			{ 1.2, 1.2, 4.8, 4.8 },
			{ 2.4, 0, 3.6, 1.2 },
			{ 2.4, 4.8, 3.6, 6 },
			{ 0, 2.4, 1.2, 3.6 },
			{ 4.8, 2.4, 6, 3.6 },
		},
	},
	{
		kind = "flowers",
		names = { "LILA", "BLOOMA", "PETALO" },
		colour = { 116, 180, 70 },
		text = { 190, 244, 136 },
		icon = {
			{ 2.3, 3.2, 3.7, 4.6 },
			{ 0.9, 3.2, 2.3, 4.6 },
			{ 3.7, 3.2, 5.1, 4.6 },
			{ 2.3, 4.6, 3.7, 6 },
			{ 2.6, 0, 3.4, 3.2 },
		},
	},
} :: { Trade }

local BOARD: Rgb = { 34, 36, 44 }
local STEEL = { material = "Metal", solid = false, shadow = false }

-- (mid, low) is the middle of the board's lower edge along the face; it stands 0.35 to 0.75 out.
function Sign.shop(
	k: Kit.Kit,
	f: Lib.Face,
	mid: number,
	low: number,
	wide: number,
	trade: Trade,
	seed: number,
	full: boolean
)
	local function box(group: string, name, p0, p1, y0, y1, d0, d1, rgb, o: Kit.Options?): any
		return f.box(group, name, p0, p1, y0, y1, d0, d1, rgb, o or Lib.DECOR)
	end
	local a0, a1, top = mid - wide / 2, mid + wide / 2, low + 2.6
	local alongZ = f.way[1] ~= 0
	local board = box("UpperShops", "sign board", a0, a1, low, top, 0.35, 0.75, BOARD, STEEL)
	if not board then
		return
	end
	box("Glow", "sign rim", a0 - 0.12, a1 + 0.12, low - 0.16, low, 0.4, 0.86, trade.colour, Lib.GLOW)
	if full then
		box("Glow", "sign rim", a0 - 0.12, a1 + 0.12, top, top + 0.16, 0.4, 0.86, trade.colour, Lib.GLOW)
		box(
			"UpperShops",
			"sign bracket",
			mid - 1.5,
			mid + 1.5,
			low + 0.9,
			low + 1.3,
			-0.1,
			0.35,
			Lib.STEEL,
			STEEL
		)
	end
	local gui = k.effect(board, "SurfaceGui", {
		Face = k.r.Enum.NormalId[if alongZ
			then (if f.way[1] > 0 then "Right" else "Left")
			else (if f.way[2] > 0 then "Back" else "Front")],
		CanvasSize = k.r.Vector2.new(math.floor(wide * 40), 104),
		LightInfluence = 0,
		Brightness = 1.6,
		MaxDistance = 320,
	})
	-- The picture, on the end of the board a reader comes to first: in voxels where one walks close, drawn on the
	-- board elsewhere.
	local way = k.V.new(f.way[1], 0, f.way[2])
	local right = way:Cross(k.V.new(0, 1, 0))
	local flip = (if alongZ then right.Z else right.X) < 0
	-- `u` counts from the reader's left.
	local function along(u: number): number
		return if flip then a0 + u else a1 - u
	end
	local group = "Glow"
	if full and seed % 4 == 0 then
		local x, z = f.point(mid, 0.8)
		group = k.mover(
			"sign",
			k.CF.new(x, low + 1.3, z),
			{ { "pulse", Dim = 0.35, Seconds = 2.4 + seed % 5 * 0.5 } },
			{ range = 220, phase = seed * 0.7 }
		)
	end
	local cell = 0.34
	for n, b in trade.icon do
		if full then
			local u0, u1 = along(0.4 + b[1] * cell), along(0.4 + b[3] * cell)
			box(
				group,
				"sign picture",
				math.min(u0, u1),
				math.max(u0, u1),
				low + 0.28 + b[2] * cell,
				low + 0.28 + b[4] * cell,
				0.75,
				0.9 + n * 0.004,
				trade.colour,
				Lib.GLOW
			)
		else
			k.effect(gui, "Frame", {
				Position = k.r.UDim2.fromScale((0.4 + b[1] * cell) / wide, 1 - (0.28 + b[4] * cell) / 2.6),
				Size = k.r.UDim2.fromScale((b[3] - b[1]) * cell / wide, (b[4] - b[2]) * cell / 2.6),
				BackgroundColor3 = k.C.fromRGB(trade.text[1], trade.text[2], trade.text[3]),
				BorderSizePixel = 0,
			})
		end
	end
	local words = k.text(gui, trade.names[seed % #trade.names + 1], trade.text)
	words.FontFace = k.r.Font.fromEnum(k.r.Enum.Font.Arcade)
	words.Position = k.r.UDim2.fromScale(2.7 / wide, 0.12)
	words.Size = k.r.UDim2.fromScale(1 - 3 / wide, 0.76)
end

return Sign
