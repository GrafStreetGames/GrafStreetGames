--!strict
-- What carries the terraces: closed blocks of brick and plate below the promenade, with shutters, ribs, ladders and
-- small high windows on both faces. The solid walls are the scaffold's.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Shared = require("./shared")

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local UNDER, R_T0, R_T1, BRIDGES, radius, off =
		Layout.UNDER, Layout.R_T0, Layout.R_T1, Layout.BRIDGES, Layout.radius, Layout.off
	local part, box, cells, curve, CF = k.part, k.box, k.cells, k.curve, k.CF
	local DECOR, GLOW, hash = Shared.DECOR, Shared.GLOW, Shared.hash
	for _, a in BRIDGES do
		cells(2, -136, -136, 136, 136, function(x, z)
			local d, o = radius(x, z), off(x, z, a)
			return d > R_T0 + 1 and d < R_T1 - 1 and o < 15.4 and "core"
		end, function(_, x0, z0, x1, z1)
			box("UnderWalls", "core", x0, 0, z0, x1, UNDER, z1, Shared.SLATE)
		end)
		for _, s in { { R_T0, R_T0 + 3 }, { R_T1 - 3, R_T1 } } do
			curve(
				"UnderWalls",
				"core wall",
				s[1],
				s[2],
				0,
				UNDER,
				a - 16,
				a + 16,
				4,
				Shared.BRICK,
				{ material = "Concrete" },
				nil
			)
		end
		for _, e in { -1, 1 } do
			local q = rad(a + e * 15.8)
			part(
				"UnderWalls",
				"core end",
				{ R_T1 - R_T0 - 1, UNDER - 0.1, 1.6 },
				CF.new(122 * cos(q), UNDER / 2, 122 * sin(q)) * CF.Angles(0, -q, 0),
				Shared.CONCRETE,
				{}
			)
		end

		for _, face in { { R_T0, -1 }, { R_T1, 1 } } do
			local d, way = face[1], face[2]
			local function on(where, name, mid, side, y0, y1, out, deep, wide, rgb, options: Kit.Options?)
				local q = rad(mid)
				local r = d + way * (out + deep / 2)
				return part(
					where,
					name,
					{ deep, y1 - y0, wide },
					CF.new(r * cos(q) - side * sin(q), (y0 + y1) / 2, r * sin(q) + side * cos(q))
						* CF.Angles(0, -q, 0),
					rgb,
					options or DECOR
				)
			end
			local wide = 2 * d * math.tan(rad(4)) - 0.2
			for i = 0, 7 do
				local mid = a - 16 + i * 4 + 2
				-- Posts, a plinth and a ledge give every face four depths.
				on(
					"UnderWalls",
					"rib",
					mid,
					wide / 2,
					0,
					UNDER - 0.2,
					0,
					1,
					1,
					Shared.STEEL,
					{ material = "Metal", solid = false }
				)
				on("UnderWalls", "plinth", mid, 0, 0, 1.6, 0, 0.6, wide, Shared.TRIM)
				on("UnderWalls", "ledge", mid, 0, 11, 11.8, 0, 1.3, wide, Shared.CONCRETE)
				local kind = math.floor(hash(a + i, way) * 3)
				if kind == 0 then
					on(
						"UnderWalls",
						"shutter",
						mid,
						0,
						1.6,
						9.4,
						0,
						0.3,
						wide - 2,
						Shared.SHUTTER,
						{ material = "Metal", solid = false }
					)
					for r = 0, 3 do
						on(
							"UnderWalls",
							"slat",
							mid,
							0,
							3 + r * 1.6,
							3.3 + r * 1.6,
							0.3,
							0.14,
							wide - 2,
							Shared.TRIM
						)
					end
				elseif kind == 1 then
					on(
						"UnderWalls",
						"plate",
						mid,
						-1.4,
						2,
						8.5,
						0,
						0.3,
						4,
						Shared.PATCH[i % 4 + 1],
						{ material = "CorrodedMetal", solid = false }
					)
					on(
						"UnderWalls",
						"plate",
						mid,
						1.6,
						4,
						10,
						0,
						0.5,
						3.4,
						Shared.PATCH[(i + 1) % 4 + 1],
						{ material = "CorrodedMetal", solid = false }
					)
				else
					on("UnderWalls", "doorway", mid, 0, 1.6, 9, 0, 0.2, 4, { 16, 15, 20 })
					on(
						"Glow",
						"door light",
						mid,
						0,
						9.4,
						9.8,
						0,
						0.4,
						3.4,
						if i % 2 == 0 then Shared.AMBER else Shared.CYAN,
						GLOW
					)
				end
				if hash(i, a + way) > 0.4 then
					for s = -1, 1, 2 do
						if hash(i + s, a) > 0.35 then
							on(
								"Glow",
								"high window",
								mid,
								s * 1.7,
								15,
								18.2,
								0,
								0.25,
								1.8,
								if hash(a, i) > 0.3 then Shared.AMBER else Shared.ORANGE,
								GLOW
							)
						end
					end
					on("UnderWalls", "sill", mid, 0, 14.4, 15, 0, 0.7, 6, Shared.TRIM)
				end
			end
		end
	end
end
