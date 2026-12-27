--!strict
-- GREYBOX: a finished file named without "_greybox" replaces this one. Buildings above the promenade.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")

return function(k: Kit.Kit)
	local abs = math.abs
	local UP, UNDER, R_RIM, blocks, towers, solidHigh, hit, WAY, busy, inside, radius =
		Layout.UP,
		Layout.UNDER,
		Layout.R_RIM,
		Layout.blocks,
		Layout.towers,
		Layout.solidHigh,
		Layout.hit,
		Layout.WAY,
		Layout.busy,
		Layout.inside,
		Layout.radius
	local EDGE = Palette.EDGE
	local box = k.box
	local LOOK = {
		pale = { { 206, 202, 192 }, { 70, 92, 104 } },
		warm = { { 196, 170, 138 }, { 74, 84, 92 } },
		glass = { { 128, 150, 162 }, { 52, 74, 88 } },
	}
	for i, b in blocks do
		local x0, z0, x1, z1 = b.box[1], b.box[2], b.box[3], b.box[4]
		if b.top > UP then
			local look = LOOK[b.look]
			box("UpperBlocks", b.name, x0, UNDER, z0, x1, b.top, z1, look[1])
			local lip = 0.9 + i % 5 * 0.07
			local out = 0.3 + i % 7 * 0.05
			for y = UP + 20 + i % 5 * 0.3, b.top - 9, 12 do
				box(
					"UpperGlass",
					"band",
					x0 - out,
					y,
					z0 - out,
					x1 + out,
					y + 6,
					z1 + out,
					look[2],
					{ material = "Glass", solid = false, shadow = false }
				)
			end
			box(
				"UpperBlocks",
				"cornice",
				x0 - lip,
				b.top - 2.1,
				z0 - lip,
				x1 + lip,
				b.top + 1,
				z1 + lip,
				EDGE,
				{ solid = false }
			)
			-- Shop fronts at eye height, only on faces that carry no gate and no wall run.
			for face, n in WAY do
				local at = if n[1] ~= 0 then (if n[1] > 0 then x1 else x0) else (if n[2] > 0 then z1 else z0)
				local from, to = if n[1] ~= 0 then z0 else x0, if n[1] ~= 0 then z1 else x1
				if not busy[face .. "/" .. at] and abs(at) < 436 then
					local fit = math.max(1, math.floor((to - from - 4) / 22))
					local each = (to - from - 4) / fit
					for k = 0, fit - 1 do
						local a, c = from + 2 + k * each + 2, from + 2 + (k + 1) * each - 2
						local px = at + n[1] * 2 + n[2] * 0
						local pz = at + n[2] * 2
						local mx = if n[1] ~= 0 then px else (a + c) / 2
						local mz = if n[1] ~= 0 then (a + c) / 2 else pz
						local seen = not hit(solidHigh, mx, mz, 0)
							and radius(mx, mz) > R_RIM
							and abs(mx) < 436
							and abs(mz) < 470
						for _, t in towers do
							if inside(t.box, mx, mz, 0) then
								seen = false
							end
						end
						if seen and c - a > 4 then
							local o = { material = "Glass", solid = false, shadow = false }
							local rgb = if k % 3 == 1 then { 236, 204, 150 } else { 96, 132, 146 }
							if n[1] ~= 0 then
								box("UpperGlass", "shop", at - 0.25, UP + 1, a, at + 0.25, UP + 11, c, rgb, o)
							else
								box("UpperGlass", "shop", a, UP + 1, at - 0.25, c, UP + 11, at + 0.25, rgb, o)
							end
						end
					end
				end
			end
		end
	end
end
