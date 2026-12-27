--!strict
-- The one place a shop sign is made. Every second wide shop front with a room behind it gets a living neon sign
-- (tools/city/parts/LiveSigns: one electrical unit, dark when any part of it is hit). The others have a painted board
-- on brackets with a voxel picture and the shop's name: paint, so nothing on it glows. Names and pictures are our own.
local Kit = require("../../kit")
local Lib = require("./Lib")
local LiveSigns = require("../../parts/LiveSigns")

type Rgb = Lib.Rgb

export type Trade = {
	kind: string,
	names: { string },
	colour: Rgb, -- for Neon, which looks brighter than this
	text: Rgb,
	icon: { { number } }, -- boxes on a grid of 6 x 6: a0, y0, a1, y1, and a colour of its own as 3 more numbers
}

local Sign = {}

-- The living sign of each trade: a colour of tools/look/palette.neon and a name from the letters of LiveSigns.
local LIVE = {
	cafe = { "amber", "MOKA" },
	clothes = { "pink", "VELA" },
	noodles = { "orange", "RAMU" },
	electronics = { "cyanHot", "VOLT" },
	flowers = { "lime", "LILA" },
}
local offered = 0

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
			{ 1.7, 0, 2.5, 1.2 },
			{ 3.5, 0, 4.3, 1.2 },
			{ 1.7, 4.8, 2.5, 6 },
			{ 3.5, 4.8, 4.3, 6 },
			{ 0, 1.7, 1.2, 2.5 },
			{ 0, 3.5, 1.2, 4.3 },
			{ 4.8, 1.7, 6, 2.5 },
			{ 4.8, 3.5, 6, 4.3 },
		},
	},
	{
		kind = "flowers",
		names = { "LILA", "BLOOMA", "PETALO" },
		colour = { 116, 180, 70 },
		text = { 190, 244, 136 },
		-- A flower: five coral petals round a yellow centre, a bent stem and one leaf.
		icon = {
			{ 2.35, 4.7, 3.65, 6, 244, 128, 112 },
			{ 0.95, 3.7, 2.25, 5, 244, 128, 112 },
			{ 3.75, 3.7, 5.05, 5, 244, 128, 112 },
			{ 1.45, 2.05, 2.75, 3.35, 244, 128, 112 },
			{ 3.25, 2.05, 4.55, 3.35, 244, 128, 112 },
			{ 2.45, 3.5, 3.55, 4.6, 255, 216, 90 },
			{ 2.75, 1.1, 3.25, 2.05 },
			{ 3.1, 0, 3.6, 1.1 },
			{ 3.6, 0.55, 4.85, 1.35 },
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
	if full and wide >= 9 then
		offered += 1
		if offered % 2 == 1 then
			local x, z = f.point(mid, 0.2)
			local face = if alongZ
				then (if f.way[1] > 0 then "+x" else "-x")
				elseif f.way[2] > 0 then "+z"
				else "-z"
			local live = (LIVE :: any)[trade.kind]
			LiveSigns.place(k, "shop", { face = face :: any, x = x, y = low + 1.5, z = z }, {
				colour = live[1],
				name = live[2],
				pattern = if offered % 6 == 1 then "sequence" else "steady",
			})
			return
		end
	end
	local board = box("UpperShops", "sign board", a0, a1, low, top, 0.35, 0.75, BOARD, STEEL)
	if not board then
		return
	end
	box("UpperShops", "sign rim", a0 - 0.12, a1 + 0.12, low - 0.16, low, 0.4, 0.86, trade.colour, STEEL)
	if full then
		box("UpperShops", "sign rim", a0 - 0.12, a1 + 0.12, top, top + 0.16, 0.4, 0.86, trade.colour, STEEL)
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
		LightInfluence = 1,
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
	local cell = 0.34
	for n, b in trade.icon do
		local own: Rgb? = if b[5] then { b[5], b[6], b[7] } else nil
		if full then
			local u0, u1 = along(0.4 + b[1] * cell), along(0.4 + b[3] * cell)
			box(
				"UpperShops",
				"sign picture",
				math.min(u0, u1),
				math.max(u0, u1),
				low + 0.28 + b[2] * cell,
				low + 0.28 + b[4] * cell,
				0.75,
				0.9 + n * 0.004,
				own or trade.colour,
				STEEL
			)
		else
			k.effect(gui, "Frame", {
				Position = k.r.UDim2.fromScale((0.4 + b[1] * cell) / wide, 1 - (0.28 + b[4] * cell) / 2.6),
				Size = k.r.UDim2.fromScale((b[3] - b[1]) * cell / wide, (b[4] - b[2]) * cell / 2.6),
				BackgroundColor3 = if own
					then k.C.fromRGB(own[1], own[2], own[3])
					else k.C.fromRGB(trade.text[1], trade.text[2], trade.text[3]),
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
