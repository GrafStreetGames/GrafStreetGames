--!strict
-- The fronts of the upper shops: five trades take turns along a street (cafe, clothes, noodles, electronics, flowers),
-- each with its own colours, sign and awning. The room behind a front, or the shutter where none fits, is
-- units/Shops/Rooms.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Sign = require("./ShopSign")

type Rgb = Lib.Rgb

local UP = Layout.UP

local AWNINGS: { Rgb } =
	{ { 188, 86, 74 }, { 240, 232, 210 }, { 62, 128, 112 }, { 214, 166, 60 }, { 122, 146, 92 } }

local Shop = {}

Shop.FRAME = { 46, 50, 60 } :: Rgb

type Look = { floor: Rgb, material: string, lamp: Rgb, back: Rgb, shutter: Rgb, goods: { Rgb } }
local LOOKS: { [string]: Look } = {
	cafe = {
		floor = { 150, 104, 66 },
		material = "WoodPlanks",
		lamp = { 184, 140, 92 },
		back = { 148, 110, 76 },
		shutter = { 170, 120, 82 },
		goods = { { 244, 238, 224 }, { 214, 138, 44 }, { 128, 82, 56 }, { 176, 70, 48 } },
	},
	clothes = {
		floor = { 196, 180, 160 },
		material = "Marble",
		lamp = { 176, 164, 144 },
		back = { 140, 124, 112 },
		shutter = { 156, 92, 84 },
		goods = { { 224, 104, 72 }, { 58, 142, 132 }, { 240, 232, 208 }, { 228, 178, 60 } },
	},
	noodles = {
		floor = { 112, 76, 62 },
		material = "WoodPlanks",
		lamp = { 186, 116, 70 },
		back = { 150, 84, 56 },
		shutter = { 140, 70, 58 },
		goods = { { 240, 232, 214 }, { 176, 70, 48 }, { 228, 178, 60 }, { 130, 134, 142 } },
	},
	electronics = {
		floor = { 84, 90, 104 },
		material = "SmoothPlastic",
		lamp = { 90, 160, 180 },
		back = { 62, 112, 130 },
		shutter = { 70, 92, 120 },
		goods = { { 40, 130, 156 }, { 56, 96, 170 }, { 226, 228, 232 }, { 180, 110, 60 } },
	},
	flowers = {
		floor = { 168, 154, 130 },
		material = "Limestone",
		lamp = { 164, 170, 130 },
		back = { 124, 134, 100 },
		shutter = { 84, 126, 110 },
		goods = { { 232, 90, 80 }, { 244, 196, 60 }, { 240, 236, 228 }, { 232, 110, 140 } },
	},
}

-- Which trade this shop is: `turn` counts the shops of the level.
local function tradeOf(turn: number): Sign.Trade
	return Sign.trades[turn % #Sign.trades + 1]
end

function Shop.look(turn: number): Look
	return LOOKS[tradeOf(turn).kind]
end

-- The sign over the front from a0 to a1, and on most of them an awning. `deep`: a room lies behind it.
function Shop.front(
	k: Kit.Kit,
	f: Lib.Face,
	a0: number,
	a1: number,
	ground: number,
	seed: number,
	turn: number,
	deep: boolean
)
	local wide = a1 - a0
	local signWide = math.min(wide - 1.6, 9.4)
	Sign.shop(k, f, (a0 + a1) / 2, UP + ground - 2.55, signWide, tradeOf(turn), turn, deep)

	-- An awning, lifting a little in the wind where one walks close by.
	if seed % 3 ~= 2 then
		local colour = AWNINGS[seed % #AWNINGS + 1]
		local ax, az = f.point((a0 + a1) / 2, 0.2)
		local yaw = math.atan2(f.way[1], f.way[2])
		local long = wide - 0.6
		if
			Lib.clear(
				ax - long / 2 - 2.8,
				UP + 8,
				az - long / 2 - 2.8,
				ax + long / 2 + 2.8,
				UP + 11,
				az + long / 2 + 2.8
			)
		then
			local still = math.abs(ax) > 250 or math.abs(az) > 340
			local group = if still
				then "UpperShops"
				else k.mover(
					"awning",
					k.CF.new(ax, UP + 10.2, az) * k.CF.Angles(0, yaw + math.pi / 2, 0),
					{ { "sway", Degrees = 2.2, Seconds = 4.5 + seed % 5 * 0.4 } },
					{ range = 170, phase = seed * 0.9 }
				)
			local at = k.CF.new(k.V.new(ax, UP + 9.8, az), k.V.new(ax + f.way[1], UP + 9.1, az + f.way[2]))
			local cloth = { material = "Fabric", solid = false }
			k.part(group, "awning", { long, 0.3, 2.8 }, at * k.CF.new(0, 0, -1.3), colour, cloth)
			k.part(
				group,
				"valance",
				{ long, 0.8, 0.2 },
				at * k.CF.new(0, -0.45, -2.75),
				Lib.mix(colour, Shop.FRAME, 0.25),
				cloth
			)
		end
	end
end

return Shop
