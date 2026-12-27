--!strict
-- What the pieces of the city build with. One kit per unit: it sorts parts into the model and counts them.
--   <Unit>/Cell x z/<group>   standing parts by area, so that streaming and SLIM can swap a whole area at once
--   <Unit>/Moving/<name>      groups that move, made with kit.mover(); the client runtime CityMotion moves them
--   <Unit>/Far/<group>        always sent to every client: only the few large parts that make a silhouette
local r = require("@lune/roblox")

local Layout = require("./layout")
local LookPalette = require("../look/palette")
local Motion = require("./motion")
local Palette = require("./palette")
local Walking = require("../../src/shared/Config/CityWalkers")

type Rgb = Palette.Rgb
export type Options = {
	material: string?,
	solid: boolean?, -- false: players and shots pass
	shadow: boolean?,
	clear: number?, -- transparency
	shine: number?,
	class: string?, -- "WedgePart", "SpawnLocation"; "Part" if left out
	shape: string?, -- "Ball" or "Cylinder" (its axis is x): only for light, holograms and other smooth things
	far: boolean?, -- part of a silhouette: always loaded
}

local CELL = 160
local V, C, I, CF = r.Vector3, r.Color3, r.Instance, r.CFrame
local cos, sin, rad, abs = math.cos, math.sin, math.rad, math.abs
local UP, UNDER, GREEN, EDGE, LEAF2 = Layout.UP, Layout.UNDER, Palette.GREEN, Palette.EDGE, Palette.LEAF2

-- Shadows that would not be seen are not worked out: glow, glass, small pieces and thin trim. Rails and posts keep
-- theirs, however thin: their pattern on a stair is worth it.
local function casts(name: string, size: { number }, o: Options): boolean
	if o.material == "Neon" or (o.clear or 0) > 0.5 then
		return false
	end
	if name:find("rail") or name:find("post") then
		return true
	end
	local x, y, z = size[1], size[2], size[3]
	local longest = math.max(x, y, z)
	local middle = x + y + z - longest - math.min(x, y, z)
	return longest >= 4 and middle >= 0.6
end

local Kit = {}

function Kit.new(unitName: string, root: any)
	local unit = I.new("Folder")
	unit.Name = unitName
	unit.Parent = root
	local count = { parts = 0, lights = 0, shadows = 0, moving = 0, emitters = 0 }
	local folders: { [string]: any } = {}
	local movers: { [string]: any } = {}

	local function child(parent: any, class: string, name: string, key: string): any
		local found = folders[key]
		if not found then
			found = I.new(class)
			found.Name = name
			found.Parent = parent
			folders[key] = found
		end
		return found
	end
	local function home(where: string, at: any, o: Options): any
		if movers[where] then
			if not movers[where]:HasTag(Walking.tag) then
				count.moving += 1
			end
			return movers[where]
		end
		if o.far then
			local far = child(unit, "Model", "Far", "far")
			far.ModelStreamingMode = r.Enum.ModelStreamingMode.Persistent
			return child(far, "Folder", where, "far/" .. where)
		end
		if unitName == "Play" then
			return child(unit, "Folder", where, where)
		end
		local name = `Cell {math.floor(at.X / CELL + 0.5)} {math.floor(at.Z / CELL + 0.5)}`
		local cell = child(unit, "Model", name, name)
		cell.LevelOfDetail = r.Enum.ModelLevelOfDetail.SLIM
		return child(cell, "Folder", where, `{name}/{where}`)
	end
	-- A group that moves. Returns the name to use as `where` for its parts. See motion.luau for the kinds and their values.
	local function mover(name: string, pivot: any, moves: { Motion.Move }, options: Motion.Options?): string
		local key = name
		while movers[key] do
			key ..= "'"
		end
		local model = I.new("Model")
		model.Name = name
		model.Parent = child(unit, "Folder", "Moving", "moving")
		Motion.write(model, pivot, moves, options)
		movers[key] = model
		return key
	end
	-- A person (src/client/CityMotion/Walkers). `values` are its attributes: Pivot, and Path or Radius and Middle,
	-- At, Speed, Phase. Returns the name to use as `where` for its parts.
	local function walker(values: { [string]: any }): string
		local key = "walker"
		while movers[key] do
			key ..= "'"
		end
		local model = I.new("Model")
		model.Name = "walker"
		model.Parent = child(unit, "Folder", "Walkers", "walkers")
		for name, value in values do
			model:SetAttribute(name, value)
		end
		model:AddTag(Walking.tag)
		movers[key] = model
		return key
	end
	-- An effect (ParticleEmitter, Beam, Texture, SurfaceGui...) on a part.
	local function effect(parent: any, class: string, values: { [string]: any }): any
		local item = I.new(class)
		for key, value in values do
			item[key] = value
		end
		item.Parent = parent
		if class == "ParticleEmitter" then
			count.emitters += 1
		end
		return item
	end
	local function part(where, name, size, cf, rgb, options)
		local o = options or {}
		local p = I.new(o.class or "Part")
		p.Name = name
		p.Anchored, p.Locked = true, true
		p.Size = V.new(size[1], size[2], size[3])
		p.CFrame = cf
		p.Color = C.fromRGB(rgb[1], rgb[2], rgb[3])
		p.Material = r.Enum.Material[o.material or "Concrete"]
		if o.shape then
			p.Shape = r.Enum.PartType[o.shape]
		end
		p.TopSurface, p.BottomSurface = r.Enum.SurfaceType.Smooth, r.Enum.SurfaceType.Smooth
		local solid = o.solid ~= false
		p.CanCollide = solid
		if not solid then
			p.CanQuery, p.CanTouch = false, false
		end
		p.CastShadow = o.shadow ~= false and casts(name, size, o)
		p.Transparency = o.clear or 0
		p.Reflectance = o.shine or 0
		p.Parent = home(where, cf.Position, o)
		count.parts += 1
		return p
	end
	local function box(where, name, x0, y0, z0, x1, y1, z1, rgb, options)
		local cf = CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		return part(where, name, { abs(x1 - x0), y1 - y0, abs(z1 - z0) }, cf, rgb, options)
	end
	local function light(parent, rgb, range, bright, shadows: boolean?)
		local l = I.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = C.fromRGB(rgb[1], rgb[2], rgb[3]), range, bright, false
		l.Parent = parent
		count.lights += 1
		if shadows then
			l.Shadows = true
			count.shadows += 1
		end
		return l
	end
	-- Lamps of the under layer hang low and have a short range, so that little glows through into the upper city.
	local function lampLight(parent, rgb, bright)
		light(parent, rgb, 42, bright)
	end
	local function text(parent, words, rgb)
		local t = I.new("TextLabel")
		t.Size = r.UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Text = words
		t.TextColor3 = C.fromRGB(rgb[1], rgb[2], rgb[3])
		t.Parent = parent
		return t
	end
	local function label(words, x, y, z, size, rgb, far)
		local p = box(
			"Labels",
			words,
			x - 1,
			y - 1,
			z - 1,
			x + 1,
			y + 1,
			z + 1,
			rgb,
			{ clear = 1, solid = false, shadow = false }
		)
		local b = I.new("BillboardGui")
		b.Size = r.UDim2.fromScale(size * math.max(1, #words * 0.55), size)
		b.MaxDistance, b.LightInfluence = far, 0
		text(b, words, rgb).TextStrokeTransparency = 0.3
		b.Parent = p
	end

	-- Merge equal cells of a grid into large boxes. The key also says which cells belong together.
	local function cells(size, x0, z0, nx, nz, key, emit)
		local used, k = {}, table.create(nx * nz, false)
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				k[j * nx + i + 1] = key(x0 + (i + 0.5) * size, z0 + (j + 0.5) * size) or false
			end
		end
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				local at = j * nx + i + 1
				local value = k[at]
				if value and not used[at] then
					local w, d = 1, 1
					while i + w < nx and w < 200 and k[at + w] == value and not used[at + w] do
						w += 1
					end
					local grows = true
					while grows and j + d < nz and d < 200 do
						for q = 0, w - 1 do
							local n = at + d * nx + q
							if k[n] ~= value or used[n] then
								grows = false
								break
							end
						end
						if grows then
							d += 1
						end
					end
					for a = 0, d - 1 do
						for b = 0, w - 1 do
							used[at + a * nx + b] = true
						end
					end
					emit(value, x0 + i * size, z0 + j * size, x0 + (i + w) * size, z0 + (j + d) * size)
				end
			end
		end
	end
	-- Smooth curve from turned segments. Neighbours differ a little in height, so that no two tops share a plane.
	local function curve(where, name, r0, r1, y0, y1, a0, a1, step, rgb, options, skip)
		local n = math.floor((a1 - a0) / step + 0.5)
		for i = 0, n - 1 do
			local mid = a0 + (i + 0.5) * step
			if not (skip and skip(mid)) then
				local a, lift = rad(mid), (i % 2) * 0.05
				local at = V.new((r0 + r1) / 2 * cos(a), (y0 + y1 + lift) / 2, (r0 + r1) / 2 * sin(a))
				local long = 2 * r1 * math.tan(rad(step) / 2) + 0.1
				part(
					where,
					name,
					{ r1 - r0, y1 - y0 + lift, long },
					CF.new(at.X, at.Y, at.Z) * CF.Angles(0, -a, 0),
					rgb,
					options
				)
			end
		end
	end
	-- Stairs: an invisible smooth slope carries players, the visible steps lie just below it.
	local function stair(name, low, way, y0, rise, run, wide, rgb, side, floating)
		local n = rise
		local d = V.new(way[1], 0, way[2])
		local base = V.new(low[1], y0, low[2])
		local tread = run / n
		for i = 1, n do
			local bottom = if floating then math.max(0, i - 2.5) else 0
			local mid = base + d * ((i - 0.5) * tread) + V.new(0, (bottom + i - 0.5) / 2, 0)
			part(
				"Stairs",
				name,
				{ wide - 2, i - 0.5 - bottom, tread },
				CF.lookAt(mid, mid + d),
				rgb,
				{ solid = false }
			)
		end
		local mid = base + d * (run / 2) + V.new(0, rise / 2, 0)
		part(
			"Stairs",
			name .. " slope",
			{ wide - 2, rise, run },
			CF.lookAt(mid, mid - d),
			rgb,
			{ class = "WedgePart", clear = 1, shadow = false }
		)
		local a, b = base, base + d * run + V.new(0, rise, 0)
		local long = (b - a).Magnitude
		for _, s in { -1, 1 } do
			local cf = CF.lookAt((a + b) / 2, b)
			part(
				"Stairs",
				name .. " side",
				{ 1, 6, long },
				cf * CF.new(s * (wide / 2 - 0.5), 0.4, 0),
				side,
				{}
			)
		end
	end
	local trees = 0
	local function tree(x, y, z, small)
		trees += 1
		local w = if small then 2 else 3.5
		box("Green", "planter", x - w, y, z - w, x + w, y + 1.6, z + w, EDGE)
		box(
			"Green",
			"trunk",
			x - 0.6,
			y + 1.6,
			z - 0.6,
			x + 0.6,
			y + 9,
			z + 0.6,
			{ 104, 78, 56 },
			{ solid = false }
		)
		local g = 4 + trees % 3 * 0.5
		box(
			"Green",
			"leaves",
			x - g,
			y + 9,
			z - g,
			x + g,
			y + 12.5,
			z + g,
			GREEN,
			{ material = "Grass", solid = false }
		)
		box(
			"Green",
			"leaves",
			x - g + 1.5,
			y + 12.5,
			z - g + 1.5,
			x + g - 1.5,
			y + 15.5,
			z + g - 1.5,
			{ 96, 146, 76 },
			{ material = "Grass", solid = false }
		)
	end
	-- Lets the rail and stair kit (tools/look/rails.luau) and other box-only pieces of tools/look build into this map:
	-- Rails.run(k.look("Rails"), points). Boxes there are given by their lowest corner and size.
	local function look(where: string): any
		local function place(list: any, base: Options)
			return function(_, x, y, z, sx, sy, sz, colour, options: any)
				local o = options or {}
				local cf = CF.new(x + sx / 2, y + sy / 2, z + sz / 2)
				if o.turn then
					cf *= CF.Angles(0, o.turn.yaw, 0) * CF.Angles(o.turn.pitch, 0, 0)
				end
				local rgb = if type(colour) == "string"
					then assert(list[colour], `no colour named {colour}`)
					else colour
				local made = part(where, o.name or "Solid", { sx, sy, sz }, cf, rgb, {
					material = o.material or base.material,
					solid = base.solid ~= false and not o.detail,
					shadow = base.shadow ~= false and o.shadow ~= false,
					clear = o.transparency,
					shine = o.reflectance,
				})
				if o.query == false then
					made.CanQuery = false
				end
			end
		end
		return {
			box = place(LookPalette.solid, { material = "SmoothPlastic" }),
			glow = place(LookPalette.neon, { material = "Neon", solid = false, shadow = false }),
		}
	end

	return {
		r = r,
		V = V,
		C = C,
		I = I,
		CF = CF,
		count = count,
		unit = unit,
		look = look,
		mover = mover,
		walker = walker,
		effect = effect,
		part = part,
		box = box,
		light = light,
		lampLight = lampLight,
		text = text,
		label = label,
		cells = cells,
		curve = curve,
		stair = stair,
		tree = tree,
	}
end

export type Kit = typeof(Kit.new("", nil))

return Kit
