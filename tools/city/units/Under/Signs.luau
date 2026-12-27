--!strict
-- Neon signs of the old street: a picture in voxels on a dark board held by brackets. One group per sign, so that a
-- sign stays one electrical unit; some pictures breathe slowly. The nearest signs also light the ground below them.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

local PICTURES = { "bowl", "fish", "cup", "bolt", "eye", "drop", "key", "moon", "house", "arrow" }
local LIT = 8

return function(k: Kit.Kit)
	local abs = math.abs
	local signs, WAY = Layout.signs, Layout.WAY
	local GLOW, DECOR = Shared.GLOW, Shared.DECOR
	local part, CF = k.part, k.CF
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
		local mid = 14.5
		local group = `Sign {i}`
		local rgb = { s.rgb[1], s.rgb[2], s.rgb[3] }
		local function piece(
			where: string,
			name: string,
			along: number,
			y: number,
			d0: number,
			d1: number,
			w: number,
			h: number,
			colour,
			options
		)
			local size = if n[1] ~= 0 then { d1 - d0, h, w } else { w, h, d1 - d0 }
			local d = (d0 + d1) / 2
			local at =
				CF.new(s.at[1] + n[1] * d + abs(n[2]) * along, y, s.at[2] + n[2] * d + abs(n[1]) * along)
			return part(where, name, size, at, colour, options)
		end
		-- Along the wall, "left" of the reader is the other way on two of the four faces.
		local flip = if n[1] > 0 or n[2] < 0 then -1 else 1
		local board = piece(group, "board", 0, mid, 1.4, 2.1, 12.6, 10, { 16, 15, 22 }, DECOR)
		for _, e in { -1, 1 } do
			piece(group, "bracket", e * 5, mid + 3.4, 0, 1.4, 0.4, 0.4, Shared.STEEL, DECOR)
			piece(group, "bracket", e * 5, mid - 3.4, 0, 1.4, 0.4, 0.4, Shared.STEEL, DECOR)
			piece(group, "frame", 0, mid + e * 5.2, 1.5, 2.3, 13.2, 0.4, Shared.STEEL, DECOR)
			piece(group, "frame", e * 6.45, mid, 1.5, 2.3, 0.3, 10, Shared.STEEL, DECOR)
		end
		local where = if rank <= 16
			then k.mover(
				`Sign {i} picture`,
				CF.new(s.at[1], mid, s.at[2]),
				{ { "pulse", Dim = 0.45, Seconds = 3 + i % 4 * 0.7 } },
				{ phase = i, range = 300 }
			)
			else group
		local art = Shared.ART[PICTURES[(i - 1) % #PICTURES + 1]]
		Shared.pixels(art, 1.2, function(along, up, wide)
			piece(where, "picture", along * flip, mid + up, 2.1, 2.45, wide, 1.2, rgb, GLOW)
		end)
		if rank <= LIT then
			local tint = {
				math.min(255, rgb[1] * 1.5),
				math.min(255, rgb[2] * 1.5),
				math.min(255, rgb[3] * 1.5),
			}
			Shared.down(k, board, tint, 30, 2, 150)
		end
	end
end
