--!strict
-- One voxel person in a pale coat, never team colours. `where` is a walker of the kit, `at` the spot at the feet.
local Kit = require("../../kit")
local Lib = require("./Lib")

local COATS: { Lib.Rgb } = {
	{ 238, 230, 212 },
	{ 214, 214, 210 },
	{ 222, 196, 168 },
	{ 194, 204, 184 },
	{ 232, 214, 164 },
	{ 204, 190, 184 },
}
local SKIN: { Lib.Rgb } = { { 236, 196, 160 }, { 190, 138, 104 }, { 126, 88, 66 } }
local HAIR: { Lib.Rgb } = { { 64, 48, 40 }, { 150, 116, 80 }, { 40, 36, 38 }, { 180, 180, 176 } }
local LEGS: Lib.Rgb = { 138, 134, 132 }

local people = 0

return function(k: Kit.Kit)
	local CF = k.CF
	local look = { material = "SmoothPlastic", solid = false }

	local function person(where: string, at: any, striding: boolean)
		people += 1
		local coat = COATS[people % #COATS + 1]
		local size = 0.92 + people % 5 * 0.035
		local function b(name, w, h, d, x, y, z, rgb)
			k.part(
				where,
				name,
				{ w * size, h * size, d * size },
				at * CF.new(x * size, y * size, z * size),
				rgb,
				look
			)
		end
		local step = if striding then 0.45 else 0
		b("leg", 0.62, 2, 0.75, -0.38, 1, -step, LEGS)
		b("leg", 0.62, 2, 0.75, 0.38, 1, step, LEGS)
		b("coat", 1.6, 1.9, 0.95, 0, 2.9, 0, coat)
		b("head", 1, 1, 1, 0, 4.35, 0, SKIN[people % 3 + 1])
		b("hair", 1.12, 0.45, 1.12, 0, 5, 0.04, HAIR[people % 4 + 1])
	end
	return person
end
