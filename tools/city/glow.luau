--!strict
-- How neon looks, for the whole city in one place (docs/ART_DIRECTION.md, "Neon"). lune run city calls `apply` on
-- every Neon part a piece has built: a line becomes a thin tube in a pale colour, a plate becomes dim print, a window
-- becomes a dim warm pane or dark glass. The class is written on the part (GlowClass), and test-city holds the rules.
local r = require("@lune/roblox")

local Glow = {}

type Rgb = { number }

local C = r.Color3

-- Pale on purpose: a thin pale part shows a white core, a coloured rim and a narrow halo. A pure hue blooms thick.
-- No pink and no violet: those hues belong to portals.
Glow.tubes = {
	red = { 185, 100, 95 },
	orange = { 180, 120, 85 },
	amber = { 175, 145, 100 },
	cyan = { 110, 165, 170 },
	blue = { 105, 140, 185 },
	green = { 115, 165, 130 },
	white = { 165, 160, 150 },
} :: { [string]: Rgb }

Glow.thin = 0.15 -- a tube
Glow.wide = 0.22 -- a tube seen from far: high up, or very long
Glow.far = 0.6 -- the outline of a tower, seen from across the map
local PLATE = 1.6 -- a part wider than this is a face, not a line
local PRINT = 72 -- the brightest channel of dim print
local FILL = 120 -- goods and furniture painted with Neon

-- Removed: random dashes and marks that lead nowhere.
local GONE: { [string]: boolean } = {
	["tunnel stripe"] = true,
	["thrust haze"] = true,
	meter = true,
}
-- Kept, but plain unlit material: a blind, a painted hazard and a crate's tag are not light.
local PAINT: { [string]: boolean } = { blind = true, ["rift hazard"] = true, ["crate tag"] = true }
-- Lamps: the colour is capped, the size stays.
local LENS: { [string]: boolean } = {
	["shop lamp"] = true,
	lens = true,
	["mast lamp"] = true,
	["aerial lamp"] = true,
	["roof lamp"] = true,
	["ring lamp"] = true,
	["gallery lamp"] = true,
	["lamp bulb"] = true,
	["belly lamp"] = true,
	["ceiling lamp"] = true,
	["hanging lamp"] = true,
	["lamp head"] = true,
	["warning lamp"] = true,
	beacon = true,
	thrust = true,
}
-- Windows of towers: dark glass. A few, picked by place, are lit dim and warm. No coloured window blocks or bands.
local TOWER_PANES: { [string]: boolean } = { window = true, ["amber band"] = true, ["lit panel"] = true }
local PANES: { [string]: boolean } = {
	window = true,
	["high window"] = true,
	["deep window"] = true,
	backlit = true,
	room = true,
	transom = true,
	["shop window"] = true,
	["ceiling panel"] = true,
}
-- Faces and marks that are pictures: dim, printed, never blooming.
local PICTURE: { [string]: boolean } = {
	picture = true,
	letter = true,
	mark = true,
	["inlaid mark"] = true,
	["screen picture"] = true,
	["screen stripe"] = true,
	["sign stripe"] = true,
	["billboard rim"] = true,
	sign = true,
	["weight mark"] = true,
}

local function hueName(rgb: Rgb): string
	local h, s = C.fromRGB(rgb[1], rgb[2], rgb[3]):ToHSV()
	h *= 360
	if s < 0.3 then
		return "white"
	elseif h < 15 or h >= 245 then
		return "red"
	elseif h < 29 then
		return "orange"
	elseif h < 65 then
		return "amber"
	elseif h < 165 then
		return "green"
	elseif h < 200 then
		return "cyan"
	end
	return "blue"
end

local function capped(rgb: Rgb, most: number): Rgb
	local top = math.max(rgb[1], rgb[2], rgb[3])
	local k = if top > most then most / top else 1
	return { math.floor(rgb[1] * k), math.floor(rgb[2] * k), math.floor(rgb[3] * k) }
end

local function colourOf(p: any): Rgb
	return { p.Color.R * 255, p.Color.G * 255, p.Color.B * 255 }
end

local function paint(p: any, rgb: Rgb)
	p.Color = C.fromRGB(math.floor(rgb[1]), math.floor(rgb[2]), math.floor(rgb[3]))
end

-- Keeps the two smaller sizes within `most`; the middle of the part stays where it is.
-- `flush` keeps the height of a line that lies on a floor or a coping, so that its top stays off its neighbours' faces.
local function slim(p: any, most: number, height: number?, flush: boolean?)
	local s = { p.Size.X, p.Size.Y, p.Size.Z }
	local longest = 1
	for i = 2, 3 do
		if s[i] > s[longest] then
			longest = i
		end
	end
	for i = 1, 3 do
		if i ~= longest and not (flush and i == 2) then
			s[i] = math.min(s[i], most)
		end
	end
	if height then
		s[2] = math.min(s[2], height)
	end
	p.Size = r.Vector3.new(s[1], s[2], s[3])
end

-- A number from a place, the same for both halves of the city (a half turn maps x, z to -x, -z).
local function pick(p: any): number
	local at = p.CFrame.Position
	return math.floor(math.abs(at.X) * 7 + at.Y * 13 + math.abs(at.Z) * 3) % 10
end

-- The same, for a whole run of panes: one stretch of one floor, both halves alike.
local function room(p: any): number
	local at = p.CFrame.Position
	local run = math.floor(math.abs(at.X) / 16) * 7
		+ math.floor(at.Y / 10) * 13
		+ math.floor(math.abs(at.Z) / 16) * 3
	return run % 10
end

local function off(p: any, rgb: Rgb, class: string)
	p.Material = r.Enum.Material.SmoothPlastic
	paint(p, rgb)
	p:SetAttribute("GlowClass", class)
end

-- `unit` and `piece` say who built the part.
function Glow.apply(p: any, unit: string, piece: string)
	-- The middle column (its own parts, not the plaza floor and stairs it places) and the portal doors belong to
	-- other teams.
	local folder: string = if p.Parent then p.Parent.Name else ""
	local column = folder == "Column" or folder == "Iris ring" or p.Name == "lens" or p.Name == "iris"
	if piece == "Gates" or (piece == "Column" and column) then
		p:SetAttribute("GlowClass", "other team")
		return
	end
	local name: string = p.Name
	local rgb = colourOf(p)
	local s = { p.Size.X, p.Size.Y, p.Size.Z }
	table.sort(s)
	local middle, long, y = s[2], s[3], p.CFrame.Position.Y

	if GONE[name] then
		p.Parent = nil
		return
	end
	if PAINT[name] then
		off(p, capped(rgb, 110), "paint")
		return
	end

	-- A flat lit pane at street height is no window: a closed shutter with slats instead.
	if
		unit == "Under"
		and piece ~= "Inside"
		and piece ~= "Rooms"
		and (name == "window" or name == "room")
		and s[2] > 3.5
		and y < 12
	then
		off(p, { 52, 55, 62 }, "shutter")
		local size = p.Size
		local thinX = size.X < size.Z
		for v = -size.Y / 2 + 0.45, size.Y / 2 - 0.2, 0.85 do
			local slat = p:Clone()
			slat.Name = "slat"
			slat.Size = if thinX
				then r.Vector3.new(size.X + 0.12, 0.2, size.Z - 0.1)
				else r.Vector3.new(size.X - 0.1, 0.2, size.Z + 0.12)
			slat.CFrame = p.CFrame * r.CFrame.new(0, v, 0)
			paint(slat, { 30, 32, 38 })
			slat.Parent = p.Parent
		end
		return
	end

	-- A band round a column: thin in height, as long as the column's face.
	if name == "column line" then
		p.Size = r.Vector3.new(p.Size.X, math.min(p.Size.Y, 0.22), p.Size.Z)
		p:SetAttribute("GlowClass", "band")
		return
	end

	local class: string
	if piece == "Inside" or piece == "Rooms" then
		if name == "light strip" or name == "marquee light" then
			class = "tube"
		elseif LENS[name] then
			class = "lens"
		else
			class = "fill"
		end
	elseif piece == "WallRuns" then
		class = "wallrun"
	elseif piece == "Objectives" and not LENS[name] then
		class = "objective"
	elseif name == "exit strip" then
		class = "exit"
	elseif unit == "Towers" and TOWER_PANES[name] then
		class = "tower pane"
	elseif LENS[name] or (unit == "Towers" and name:find("lamp")) then
		class = "lens"
	elseif PANES[name] and middle > 0.35 then
		class = "window"
	elseif PICTURE[name] then
		class = "print"
	elseif middle > PLATE then
		class = "print"
	else
		class = "tube"
	end

	if class == "fill" then
		paint(p, capped(rgb, FILL))
	elseif class == "tower pane" then
		-- One in seven is a lit room; the rest is glass.
		-- Lit in runs: neighbours on one floor share their light.
		if room(p) < 3 and long < 9 then
			paint(p, { 108, 88, 66 })
			class = "window"
		else
			off(p, { 24, 29, 38 }, "glass")
			p.Reflectance = 0.15
			return
		end
	elseif class == "window" then
		if pick(p) < 3 then
			paint(p, { 128, 102, 74 })
		else
			paint(p, { 92, 76, 62 })
		end
	elseif class == "print" then
		-- Greyed as well as dimmed, so that it reads as print beside the tubes and never as a slab of light.
		local h, sat, v = C.fromRGB(rgb[1], rgb[2], rgb[3]):ToHSV()
		local flat = C.fromHSV(h, math.min(sat, 0.5), v)
		paint(p, capped({ flat.R * 255, flat.G * 255, flat.B * 255 }, PRINT))
	elseif class == "lens" then
		paint(p, capped(rgb, if name:find("mast") or name:find("warning") then 170 else 190))
	elseif class == "wallrun" then
		slim(p, 0.14, 0.1)
		paint(p, { 110, 92, 66 })
	elseif class == "objective" then
		slim(p, if name == "B" then 0.2 else 0.25)
		paint(p, { 175, 140, 70 })
	elseif class == "exit" then
		slim(p, Glow.thin)
	elseif p:GetAttribute("TubeWidth") then
		-- A sign's tube keeps the width it was drawn with (some go right through their board).
		paint(p, Glow.tubes[hueName(rgb)])
	else
		local lies = name == "pad line" or name == "light line" or name == "way line" or name == "arrow"
		local far = unit == "Towers" and y > 60
		slim(
			p,
			if far
				then Glow.far
				elseif name == "way line" then 0.12
				elseif name == "arrow" then 0.2
				elseif y > 50 or long > 20 then Glow.wide
				else Glow.thin,
			if name == "way line" then 0.12 elseif lies then 0.19 else nil,
			lies
		)
		-- A sign's tube is pale, so that it blooms thin. A line that traces an edge or a route keeps its own colour:
		-- thinner, never fewer or duller. Pink and violet become red (they belong to portals).
		local hue, saturation = C.fromRGB(rgb[1], rgb[2], rgb[3]):ToHSV()
		local violet = saturation > 0.25 and hue * 360 >= 245
		-- Room strips light a room, they are no sign: warm and calm.
		if piece == "Inside" or piece == "Rooms" then
			paint(p, { 130, 108, 82 })
		elseif name == "tube" or name == "stroke" or violet then
			paint(p, Glow.tubes[hueName(rgb)])
		end
	end
	p:SetAttribute("GlowClass", class)
end

-- Once the whole city stands: goods of a room behind a closed shutter would stick out through its slats.
function Glow.finish(model: any)
	local shutters = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("GlowClass") == "shutter" and p.Name ~= "slat" then
			table.insert(shutters, p)
		end
	end
	for _, p in model:GetDescendants() do
		if not (p:IsA("BasePart") and p.Name == "goods") then
			continue
		end
		for _, shutter in shutters do
			local at = shutter.CFrame:PointToObjectSpace(p.CFrame.Position)
			local size = shutter.Size
			local thinX = size.X < size.Z
			if
				math.abs(at.Y) < size.Y / 2
				and math.abs(if thinX then at.Z else at.X) < (if thinX then size.Z else size.X) / 2
				and math.abs(if thinX then at.X else at.Z) < 0.4
			then
				p.Parent = nil
				break
			end
		end
	end
end

return Glow
