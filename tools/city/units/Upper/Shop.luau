--!strict
-- The fronts of the upper shops: the six kinds of Shops/Inside take turns along a street, each with its own sign and
-- awning. The room behind a front, or the shutter where none fits, is units/Shops/Rooms.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local NeonFrame = require("../../parts/NeonFrame")
local Sign = require("./ShopSign")

type Rgb = Lib.Rgb

local UP = Layout.UP

local AWNINGS: { Rgb } =
	{ { 188, 86, 74 }, { 240, 232, 210 }, { 62, 128, 112 }, { 214, 166, 60 }, { 122, 146, 92 } }

local Shop = {}

Shop.FRAME = { 46, 50, 60 } :: Rgb

-- The colour of each trade's closed shutter.
local SHUTTERS: { [string]: Rgb } = {
	noodles = { 150, 82, 62 },
	parts = { 74, 104, 128 },
	clinic = { 120, 160, 154 },
	arcade = { 72, 84, 132 },
	clothes = { 166, 124, 108 },
	repair = { 160, 130, 70 },
}

-- Which trade this shop is: `turn` counts the shops of the level.
local function tradeOf(turn: number): Sign.Trade
	return Sign.trades[turn % #Sign.trades + 1]
end

function Shop.look(turn: number): { kind: string, shutter: Rgb }
	local kind = tradeOf(turn).kind
	return { kind = kind, shutter = SHUTTERS[kind] }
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
	-- The entrance, lit in the trade's own colour.
	NeonFrame.door(function(name, b0, b1, y0, y1, d0, d1)
		f.box(
			"UpperShops",
			name,
			b0,
			b1,
			y0,
			y1,
			d0,
			d1,
			tradeOf(turn).colour,
			{ material = "Neon", solid = false }
		)
	end, a0 - 0.37, a1 + 0.37, UP, UP + 8.04)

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
