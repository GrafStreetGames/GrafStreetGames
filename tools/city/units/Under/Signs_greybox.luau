--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Neon signs of the old street, standing in for the
-- living signs. One group per sign: a dark board on brackets, a rim, and an abstract pattern of strokes of which some
-- light up one after another.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local abs = math.abs
	local signs, WAY = Layout.signs, Layout.WAY
	local GLOW, DECOR, hash = Shared.GLOW, Shared.DECOR, Shared.hash
	local part, light, CF = k.part, k.light, k.CF
	local order = {}
	for i, s in signs do
		table.insert(order, { i = i, s = s, d = Layout.radius(s.at[1], s.at[2]) })
	end
	table.sort(order, function(a, b)
		return a.d < b.d
	end)
	for rank, entry in order do
		local i, s = entry.i, entry.s
		local n = WAY[s.face]
		local tall = i % 3 == 0
		local wide, high = if tall then 6 else 13, if tall then 12 else 8
		local mid = if tall then 13.5 else 15.2
		local group = `Sign {i}`
		local function at(along: number, y: number, d: number): any
			return CF.new(s.at[1] + n[1] * d + abs(n[2]) * along, y, s.at[2] + n[2] * d + abs(n[1]) * along)
		end
		local function piece(
			where: string,
			along: number,
			y: number,
			d0: number,
			d1: number,
			w: number,
			h: number,
			rgb,
			o
		)
			local size = if n[1] ~= 0 then { d1 - d0, h, w } else { w, h, d1 - d0 }
			return part(where, "sign", size, at(along, y, (d0 + d1) / 2), rgb, o)
		end
		local board = piece(group, 0, mid, 1.4, 2.1, wide, high, { 16, 15, 22 }, DECOR)
		for _, e in { -1, 1 } do
			piece(group, e * (wide / 2 - 1), mid + high / 2 - 1.2, 0, 1.4, 0.4, 0.4, Shared.STEEL, DECOR)
			piece(group, e * (wide / 2 - 1), mid - high / 2 + 1.2, 0, 1.4, 0.4, 0.4, Shared.STEEL, DECOR)
			piece(group, 0, mid + e * (high / 2 + 0.15), 1.5, 2.3, wide + 0.6, 0.3, Shared.STEEL, DECOR)
			if i % 2 == 0 then
				piece(group, e * (wide / 2 + 0.15), mid, 1.5, 2.3, 0.3, high, Shared.STEEL, DECOR)
			end
		end
		local rgb = { s.rgb[1], s.rgb[2], s.rgb[3] }
		if rank <= 14 then
			-- No more: the whole layer has 120 lights.
			light(
				board,
				{ math.min(255, rgb[1] * 1.5), math.min(255, rgb[2] * 1.5), math.min(255, rgb[3] * 1.5) },
				30,
				1.6
			)
		end
		-- Three rows of blocks: the pattern differs from sign to sign. The first signs light their rows in turn.
		for row = 0, 2 do
			local where: string? = nil
			local y = mid + high * (0.28 - row * 0.28)
			local x = -wide / 2 + 1
			local n2 = 0
			while x < wide / 2 - 1.4 and n2 < 2 + i % 2 do
				local w = math.min(1 + math.floor(hash(i * 3 + row, n2) * 4), wide / 2 - 0.9 - x)
				if hash(i + n2, row * 7) > 0.22 then
					local h = if hash(n2, i + row) > 0.7 then 1.8 else 0.7
					where = where
						or if rank <= 20
							then k.mover(
								`Sign {i} row {row + 1}`,
								at(0, mid, 2),
								{ { "pulse", Dim = 0.2, Seconds = 2.4 + i % 3 * 0.8 } },
								{ phase = -row * 0.6 + i, range = 300 }
							)
							else group
					piece(where :: string, x + w / 2, y, 2.1, 2.35, w, h, rgb, GLOW)
				end
				x += w + 0.7
				n2 += 1
			end
		end
	end
end
