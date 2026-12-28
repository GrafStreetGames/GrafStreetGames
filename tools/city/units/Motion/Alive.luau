--!strict
-- The under layer lives: every few dozen studs one clear moving thing on a wall, 4 to 16 studs above the floor, and a
-- different one from its neighbour: an extractor fan turning before a lit duct, a sign that writes itself, a screen with
-- changing pictures, a hatch that opens, goods on a belt, a dripping pipe over a rippling puddle, a lamp that swings.
-- The places are found on the finished map: flat wall only, never a wall-run face, never before a gate. _greybox art.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Palette = require("../../palette")
local Site = require("./Site")
local Smooth = require("../../smooth")

local APART = 46 -- studs between two of them
local DARK = { 26, 30, 40 }
local STEEL = { 74, 82, 96 }
local RUST = { 116, 82, 64 }
local LIGHTS = { { 255, 176, 84 }, { 90, 222, 230 }, { 255, 98, 84 }, { 190, 232, 120 }, { 255, 226, 176 } }
local KINDS = { "fan", "sign", "screen", "drip", "hatch", "belt", "lamp" }
local LAMPS = 3 -- the lamps that carry a real light

return function(k: Kit.Kit, site: Site.Site)
	local CF, V, I = k.CF, k.V, k.I
	local abs, floor = math.abs, math.floor
	local GLOW = Palette.GLOW
	local METAL = { material = "Metal", solid = false, shadow = false }
	local placed: { any } = {}
	local counts: { [string]: number } = {}
	local lamps, made = 0, 0

	-- The doorways of the shop rooms and the passages between them stay bare.
	local openings: { any } = {}
	for _, item in k.unit.Parent:GetDescendants() do
		if item:IsA("BasePart") and (item.Name == "shop passage" or item:HasTag("ShopRoom")) then
			table.insert(openings, item)
		end
	end

	local function marked(p: any, out: any): boolean
		for _, o in openings do
			local d = p - o.CFrame.Position
			if abs(d.Y) < 9 and abs(d.X) < o.Size.X / 2 + 4 and abs(d.Z) < o.Size.Z / 2 + 4 then
				return true
			end
		end
		for _, run in Layout.runs do
			local axis = if string.sub(run.face, 2) == "x" then p.X else p.Z
			local along = if string.sub(run.face, 2) == "x" then p.Z else p.X
			if abs(axis - run.at) < 3 and along > run.from - 8 and along < run.to + 8 then
				return true
			end
		end
		if Smooth.at(p.X, p.Z) then
			return true
		end
		return Layout.gateZone(p.X + out.X * 2, p.Z + out.Z * 2, 6)
	end

	-- A flat enough stretch of wall that faces back along `way`: nine rays must meet it within 0.8 studs of one depth.
	-- What is built there sits at the nearest of them.
	local function wall(from: any, way: any, wide: number, high: number): (any?, number)
		local first = site.ray(from, way, 30)
		if not first or first < 3 then
			return nil, 0
		end
		local side = V.new(-way.Z, 0, way.X)
		local near, far = first, first
		for _, x in { -wide, 0, wide } do
			for _, y in { -high, 0, high } do
				local d = site.ray(from + side * x + V.new(0, y, 0), way, 34)
				if not d then
					return nil, 0
				end
				near, far = math.min(near, d), math.max(far, d)
			end
		end
		if far - near > 0.8 then
			return nil, 0
		end
		return from + way * near, near
	end

	-- Nothing may stand in the space in front, or the new piece would cut into it.
	local function roomy(spot: any, out: any, top: number, wide: number?): boolean
		local side = V.new(-out.Z, 0, out.X)
		for _, x in { -(wide or 3.5), 0, wide or 3.5 } do
			local p = spot + side * x + out * 1.35
			if site.hits(p.X, p.Z, spot.Y - 3.2, spot.Y + top, 1.2) then
				return false
			end
		end
		return true
	end

	local function build(kind: string, at: any, index: number, scale: number)
		made += 1
		counts[kind] = (counts[kind] or 0) + 1
		local rgb = LIGHTS[index % #LIGHTS + 1]
		-- `at` sits on the wall, looking out of it: -z is away from the wall, x along it, y up.
		local function part(where, name, x, y, z, sx, sy, sz, colour, options)
			local size = { sx * scale, sy * scale, sz * scale }
			return k.part(
				where,
				name,
				size,
				at * CF.new(x * scale, y * scale, -z * scale),
				colour,
				options or METAL
			)
		end
		local function glow(where, name, x, y, z, sx, sy, sz, colour)
			return part(where, name, x, y, z, sx, sy, sz, colour, GLOW)
		end
		local function still(name, x, y, z, sx, sy, sz, colour, options)
			return part("Alive", name, x, y, z, sx, sy, sz, colour, options)
		end
		local function frame(w: number, h: number, depth: number)
			-- Odd sizes, so that no face shares a plane with the cladding, joints and rails it stands on.
			still("alive back", 0, 0, -0.29, w + 1.09, h + 1.07, 0.9, DARK)
			still("alive frame", 0, h / 2 + 0.3, depth / 2, w + 1.2, 0.6, depth, STEEL)
			still("alive frame", 0, -h / 2 - 0.3, depth / 2, w + 1.2, 0.6, depth, STEEL)
			still("alive frame", -w / 2 - 0.3, 0, depth / 2 + 0.01, 0.6, h, depth, STEEL)
			still("alive frame", w / 2 + 0.3, 0, depth / 2 + 0.01, 0.6, h, depth, STEEL)
		end
		local range = { range = 230, phase = index * 0.73 }

		if kind == "fan" then
			frame(6, 6, 1.1)
			glow("Alive", "duct light", 0, 0, 0.35, 5.8, 5.8, 0.12, rgb)
			-- The pivot's Y points out of the wall, so that spin turns the blades in its plane.
			local hub = at * CF.new(0, 0, -0.6 * scale) * CF.Angles(-math.pi / 2, 0, 0)
			local group = k.mover("fan", hub, { { "spin", Seconds = 2.2 + index % 3 * 0.7 } }, range)
			part(group, "blade", 0, 0, 0.6, 5.4, 1.5, 0.22, DARK)
			part(group, "blade", 0, 0, 0.62, 1.5, 5.4, 0.22, DARK)
			part(group, "hub", 0, 0, 0.7, 1.3, 1.3, 0.3, RUST)
			for _, y in { -1.6, 0, 1.6 } do
				still("grille", 0, y, 1, 6, 0.18, 0.18, STEEL)
			end
		elseif kind == "sign" then
			-- Five strokes that light one after the other, then all stand, then dark again.
			still("alive board", 0, 0, -0.2, 9, 5.6, 1.2, DARK)
			local strokes = {
				{ -2.8, 0, 0.5, 4 },
				{ -1.2, 1.75, 2.6, 0.5 },
				{ -0.2, 0.2, 0.5, 2.6 },
				{ 1.4, -1.6, 2.6, 0.5 },
				{ 3, 0.4, 0.5, 3.4 },
			}
			if index % 2 == 0 then
				strokes = {
					{ -3, -1, 0.5, 2.4 },
					{ -1.4, 0.4, 0.5, 3.4 },
					{ 0.2, 1.5, 0.5, 1.8 },
					{ 1.8, -0.2, 0.5, 4 },
					{ 3.1, -1.8, 1, 0.5 },
				}
			end
			for i, s in strokes do
				local at0 = (i - 1) * 0.11
				local group = k.mover("sign stroke", at, {
					{ "chase", Seconds = 5.5, At = at0, For = 0.9 - at0, Dim = 0.08 },
				}, { range = 230, phase = index * 0.73 })
				glow(group, "stroke", s[1], s[2], 0.52, s[3], s[4], 0.2, rgb)
			end
		elseif kind == "screen" then
			frame(8, 5, 0.6)
			local screen = still("screen", 0, 0, 0.2, 8, 5, 0.3, DARK)
			local gui = I.new("SurfaceGui")
			gui.Face = k.r.Enum.NormalId.Front
			gui.SizingMode = k.r.Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud, gui.LightInfluence, gui.Brightness = 20, 0, 1.6
			local function block(parent, x, y, w, h, colour)
				local f = I.new("Frame")
				f.BorderSizePixel = 0
				f.Position, f.Size = k.r.UDim2.fromScale(x, y), k.r.UDim2.fromScale(w, h)
				f.BackgroundColor3 = k.C.fromRGB(colour[1], colour[2], colour[3])
				f.Parent = parent
				return f
			end
			local ink = { 16, 22, 34 }
			for n = 1, 3 do
				local page = block(gui, 0, 0, 1, 1, ink)
				page.Name = "Picture " .. n
				page.Visible = n == 1
				local c = LIGHTS[(index + n) % #LIGHTS + 1]
				if n == 1 then -- rising bars
					for i = 0, 5 do
						local h = 0.2 + (i * 3 + index) % 5 * 0.13
						block(page, 0.08 + i * 0.145, 0.9 - h, 0.09, h, c)
					end
				elseif n == 2 then -- a sun over hills
					block(page, 0.62, 0.14, 0.18, 0.28, c)
					block(page, 0.04, 0.66, 0.42, 0.34, LIGHTS[index % #LIGHTS + 1])
					block(page, 0.3, 0.52, 0.34, 0.48, LIGHTS[(index + 3) % #LIGHTS + 1])
					block(page, 0.58, 0.74, 0.38, 0.26, c)
				else -- lines of news
					for i = 0, 4 do
						block(page, 0.08, 0.12 + i * 0.17, 0.3 + (i * 7 + index) % 5 * 0.12, 0.09, c)
					end
				end
			end
			gui.Parent = screen
			local group = k.mover("screen", at, { { "pictures", Seconds = 2.5 + index % 3 } }, range)
			screen.Parent = k.unit.Moving:GetChildren()[#k.unit.Moving:GetChildren()]
			local _ = group
		elseif kind == "drip" then
			still("drip pipe", 0, 7, 0.45, 8, 0.7, 0.7, RUST)
			still("drip joint", 1.5, 7, 0.55, 1, 1, 1, STEEL)
			-- Both ends turn back into the wall, deep enough to meet it.
			for _, x in { -4.2, 4.2 } do
				still("drip elbow", x, 7, -0.1, 0.9, 0.9, 1.9, STEEL)
			end
			local y = at.Position.Y
			local floorAt = site.ray(at.Position + at.LookVector * 1.4, V.new(0, -1, 0), 20)
			local low = if floorAt then y - floorAt else y - 7
			local fall = y + 6.4 - low
			local mouth = CF.new(at.Position + at.LookVector * 1.4 + V.new(1.5, 6.4, 0) - V.new(1.5, 0, 0))
			for i = 0, 1 do
				local group = k.mover("drip", mouth, { { "drop", Studs = fall, Seconds = 1.4 } }, {
					range = 200,
					phase = i * 0.7,
				})
				k.part(group, "drop", { 0.07, 0.95, 0.07 }, mouth, { 142, 172, 194 }, {
					material = "SmoothPlastic",
					clear = 0.5,
					solid = false,
					shadow = false,
				})
			end
			still("drip spout", 0, 6.75, 1.2, 0.4, 0.3, 1.4, RUST)
			local puddle = CF.new(mouth.Position.X, low + 0.11, mouth.Position.Z)
			k.part("Alive", "puddle", { 3.4, 0.06, 3 }, puddle, { 34, 52, 70 }, {
				material = "Glass",
				solid = false,
				shadow = false,
				shine = 0.35,
			})
			for i = 0, 1 do
				local middle = puddle * CF.new(0, 0.06 + i * 0.02, 0)
				local group = k.mover("ripple", middle, {
					{ "ripple", Scale = 3.4, Seconds = 1.4 },
					{ "wane", Seconds = 1.4 },
				}, { range = 160, phase = i * 0.7 })
				for side = 0, 5 do
					local a = side * math.pi / 3
					k.part(
						group,
						"ripple",
						{ 0.4, 0.04, 0.08 },
						middle * CF.Angles(0, a, 0) * CF.new(0, 0, 0.55),
						{ 112, 146, 164 },
						{ material = "SmoothPlastic", clear = 0.55, solid = false, shadow = false }
					)
				end
			end
			-- A few drops jump where it lands, just as the streak gets there.
			for i = 0, 1 do
				local group = k.mover("splash", puddle, {
					{ "chase", Seconds = 1.4, At = 0, For = 0.16, Dim = 0 },
				}, { range = 120, phase = i * 0.7 })
				for side = 0, 3 do
					local a = side * math.pi / 2 + i * 0.7
					k.part(
						group,
						"splash",
						{ 0.08, 0.2 + i * 0.06, 0.08 },
						puddle * CF.Angles(0, a, 0) * CF.new(0, 0.2 + i * 0.05, 0.22 + i * 0.12),
						{ 140, 172, 192 },
						{ material = "SmoothPlastic", clear = 0.45, solid = false, shadow = false }
					)
				end
			end
		elseif kind == "hatch" then
			-- A serving hatch with its shutter going up and down; behind it shelves in warm light.
			frame(8, 5, 1)
			glow("Alive", "hatch light", 0, 0, 0.35, 7.8, 4.8, 0.12, { 255, 196, 122 })
			for _, y in { -1.2, 0.5 } do
				still("hatch shelf", 0, y, 0.34, 7.6, 0.2, 0.3, DARK)
				for i = -3, 3, 2 do
					still("hatch goods", i, y + 0.5, 0.34, 0.9, 0.8, 0.25, if i % 4 == 1 then RUST else STEEL)
				end
			end
			still("hatch box", 0, 4, 0.8, 9.2, 1.4, 1.6, DARK)
			local group = k.mover("shutter", at, { { "lift", Studs = 4.2, Seconds = 3, Wait = 3 } }, range)
			for i = 0, 4 do
				part(group, "hatch slat", 0, -2 + i, 0.72 + (i % 2) * 0.06, 8, 0.94, 0.16, STEEL)
			end
		elseif kind == "belt" then
			-- Goods come out of one mouth in the wall and go into the other.
			still("belt", 0, -1.2, 1, 9, 0.4, 1.8, DARK)
			for _, x in { -5.6, 5.6 } do
				still("belt mouth", x, 0, 1.2, 2.6, 3.4, 2.4, RUST)
				glow("Alive", "belt light", x - math.sign(x) * 1.36, 0.9, 1.2, 0.14, 0.3, 1.6, rgb)
			end
			for i = 0, 2 do
				local group = k.mover("belt goods", at, { { "slide", Studs = 9, Seconds = 4.5 } }, {
					range = 200,
					phase = i * 1.5,
				})
				-- Each a little smaller, so that no two share a face where they are baked.
				local less = i * 0.08
				part(
					group,
					"crate",
					-4.5,
					-0.35,
					1,
					1.3 - less,
					1.2 - less,
					1.2 - less,
					if i == 1 then STEEL else RUST
				)
				glow(group, "crate tag", -4.5, -0.35, 1.66 - less / 2, 0.6 - less, 0.2, 0.08, rgb)
			end
		else
			-- A lamp on a long arm, swinging in the draught: the pool of light moves with it.
			still("lamp arm", 0, 5, 1.05, 0.3, 0.3, 3.1, STEEL)
			local top = at * CF.new(0, 4.9, -2.5)
			local group = k.mover("swing lamp", top, { { "sway", Degrees = 11, Seconds = 3.2 } }, range)
			part(group, "lamp cord", 0, 3.3, 2.5, 0.14, 3.2, 0.14, DARK)
			part(group, "lamp hood", 0, 1.6, 2.5, 2, 0.5, 2, RUST)
			local bulb = glow(group, "lamp bulb", 0, 1.2, 2.5, 1.1, 0.3, 1.1, { 255, 204, 130 })
			-- The light reaches no higher than the slab, so that nothing shines up into the upper city.
			local reach = math.min(20, Layout.UNDER + 2 - bulb.CFrame.Position.Y)
			if lamps < LAMPS and reach > 9 then
				lamps += 1
				k.light(bulb, { 255, 190, 110 }, reach, 1.6)
			end
		end
	end

	local ways = { V.new(1, 0, 0), V.new(-1, 0, 0), V.new(0, 0, 1), V.new(0, 0, -1) }
	local next = 0
	for _, floorY in { 0, Layout.GALLERY, Layout.PLAZA } do
		for x = -434, 434, 14 do
			for z = -448, 448, 14 do
				local from = V.new(x, floorY + 8, z)
				-- Indoors, below the upper city: a floor under the feet and, lower levels aside, a roof somewhere above.
				local down = site.ray(from, V.new(0, -1, 0), 9)
				if not down or down < 7 or site.hits(x, z, floorY + 1, floorY + 9, 1) then
					continue
				end
				if floorY == 0 and not site.ray(from, V.new(0, 1, 0), 24) then
					continue
				end
				for turn = 1, 8 do
					local way = ways[(turn + x + z) % 4 + 1]
					local narrow = turn > 4
					local scale = if narrow then 0.55 else 1
					local face = if narrow then wall(from, way, 2.2, 1.8) else wall(from, way, 4, 3)
					if not face then
						continue
					end
					local spot = face - way * 0.02
					if marked(spot, -way) or not roomy(spot, -way, 3.4 * scale, 3.5 * scale) then
						continue
					end
					local crowded = false
					-- Only what can be seen from here counts: a wall between two keeps neither of them bare.
					local front = spot - way * 1.5
					for _, other in placed do
						local d = other - front
						local far = d.Magnitude
						if far < 16 or (far < APART and not site.ray(front, d.Unit, far - 0.2)) then
							crowded = true
							break
						end
					end
					if crowded then
						continue
					end
					table.insert(placed, spot - way * 1.5)
					next += 1
					-- A drip and a lamp hang from high up; where there is no room for them, something flat goes.
					local kind = KINDS[next % #KINDS + 1]
					if narrow then
						kind = ({ "fan", "screen", "sign" })[next % 3 + 1]
					elseif (kind == "drip" or kind == "lamp") and not roomy(spot, -way, 7.4) then
						kind = if kind == "drip" then "fan" else "screen"
					end
					-- The middle block carries its own signs at the point: counted, so that the rest stays, but not built.
					if not (abs(spot.X) < 16 and abs(spot.Z) < 16) then
						build(kind, CF.lookAlong(spot, -way), next, scale)
					end
					break
				end
			end
		end
	end
	local list = {}
	for _, kind in KINDS do
		table.insert(list, `{counts[kind] or 0} {kind}`)
	end
	print(`  alive below: {made} ({table.concat(list, ", ")})`)
end
