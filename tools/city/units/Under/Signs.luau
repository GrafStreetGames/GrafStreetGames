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

	-- Blade signs stand out from the walls along the streets, so that they are seen down the whole view. Stand-ins
	-- for the living signs of the city (they are no circuits and never go dark): _greybox.
	local _, long = Shared.walls()
	local taken: { { number } } = {}
	for _, sign in signs do
		table.insert(taken, { sign.at[1], sign.at[2] })
	end
	local bright = { { 206, 70, 54 }, { 46, 168, 180 }, { 214, 146, 58 }, { 186, 190, 92 }, { 204, 98, 42 } }
	local blades = 0
	-- Walls in the courts and along the judged streets get their signs first.
	local hot = { { -384, 0 }, { 384, 0 }, { -94, -200 }, { -80, -150 }, { 250, -110 }, { 0, -300 } }
	local function far(run): number
		local least = math.huge
		for _, p in hot do
			least = math.min(least, (run.x - p[1]) ^ 2 + (run.z - p[2]) ^ 2)
		end
		return least
	end
	local order2 = table.clone(long)
	table.sort(order2, function(a, b)
		if far(a) ~= far(b) then
			return far(a) < far(b)
		end
		return a.x * 1000 + a.z < b.x * 1000 + b.z
	end)
	for _, run in order2 do
		if run.flush or run.tower then
			continue
		end
		for at = run.at - run.wide / 2 + 5, run.at + run.wide / 2 - 5, 9 do
			if blades >= 26 then
				break
			end
			local n = WAY[run.face]
			local x = if n[1] ~= 0 then run.plane else at
			local z = if n[1] ~= 0 then at else run.plane
			local free = Layout.radius(x, z) < 360
			for _, t in taken do
				free = free and (t[1] - x) ^ 2 + (t[2] - z) ^ 2 > 34 * 34
			end
			if not free then
				continue
			end
			blades += 1
			table.insert(taken, { x, z })
			local group = `Blade {blades}_greybox`
			local rgb = bright[blades % #bright + 1]
			local low = 10.2 + (blades % 3) * 0.9
			local function on(
				name: string,
				a0: number,
				a1: number,
				y0: number,
				y1: number,
				d0,
				d1,
				colour,
				options
			)
				Shared.slab(k, group, name, run, at + a0, at + a1, y0, y1, d0, d1, colour, options)
			end
			on("blade", -0.3, 0.3, low, low + 8.4, 0.7, 4.7, { 16, 15, 22 }, DECOR)
			on("blade bracket", -0.15, 0.15, low + 7.05, low + 7.45, 0, 0.7, Shared.STEEL, DECOR)
			on("blade bracket", -0.15, 0.15, low + 0.8, low + 1.2, 0, 0.7, Shared.STEEL, DECOR)
			on("blade rim", -0.45, 0.45, low + 8.4, low + 8.75, 0.7, 4.7, rgb, GLOW)
			on("blade rim", -0.45, 0.45, low - 0.35, low, 0.7, 4.7, rgb, GLOW)
			-- Three marks, one above the other, on both faces.
			for row = 0, 1 do
				local y = low + 1.2 + row * 3.6
				local h = Shared.hash(blades, row)
				local wide = 1.4 + h * 1.8
				for _, side in { -1, 1 } do
					on("blade mark", side * 0.3, side * 0.45, y, y + 0.7, 1.2, 1.2 + wide, rgb, GLOW)
					on(
						"blade mark",
						side * 0.3,
						side * 0.45,
						y + 1,
						y + 1.7,
						4.2 - wide * 0.6,
						4.2,
						rgb,
						GLOW
					)
				end
			end
		end
	end
end
