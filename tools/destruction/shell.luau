--!strict
-- A hollow, breakable building that meets the destruction tagging contract: piers, walls with doors and windows,
-- and a floor slab and roof. For the city generator and the test place. Lune instances; greybox colours.
local roblox = require("@lune/roblox") :: any

local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

export type Options = {
	id: string,
	origin: any, -- CFrame of the low corner, turned only about Y
	width: number, -- along X
	depth: number, -- along Z
	storeys: number,
	style: string?, -- "concrete" (default), "brick" or "cladding"
}

local STOREY, PIER, FLOOR, WALL, TILE = 12, 3, 2, 1, 16
local DOOR, DOOR_HEIGHT, WINDOW, SILL, HEAD = 6, 8, 4, 3, 7
local COLORS: { [string]: { number } } = {
	concrete = { 176, 172, 166 },
	brick = { 160, 98, 80 },
	cladding = { 190, 170, 150 },
	glass = { 120, 180, 200 },
	floor = { 132, 130, 128 },
}

local Shell = {}

local function half(n: number): number
	return math.floor(n * 2) / 2
end

local function box(
	piece: any,
	origin: any,
	mat: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string?
)
	if sx <= 0 or sy <= 0 or sz <= 0 then
		return
	end
	local part = Instance.new("Part")
	part.Name = mat
	part.Anchored = true
	part.TopSurface = roblox.Enum.SurfaceType.Smooth -- the default studs join touching parts
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = origin * CFrame.new(x + sx / 2, y + sy / 2, z + sz / 2)
	local c = COLORS[color or mat] or COLORS.concrete
	part.Color = Color3.fromRGB(c[1], c[2], c[3])
	part.Material = if mat == "glass"
		then roblox.Enum.Material.Glass
		elseif mat == "brick" then roblox.Enum.Material.Brick
		else roblox.Enum.Material.Concrete
	part.Transparency = if mat == "glass" then 0.4 else 0
	part:SetAttribute("Mat", mat)
	part.Parent = piece
end

local function piece(model: any, id: string, role: string, storey: number, restsOn: { string }): any
	local made = Instance.new("Model")
	made.Name = id
	made:SetAttribute("PieceId", id)
	made:SetAttribute("Role", role)
	made:SetAttribute("Storey", storey)
	local joined = table.concat(restsOn, ",")
	assert(#joined <= 50, `RestsOn too long: {joined}`)
	made:SetAttribute("RestsOn", joined)
	made.Parent = model
	return made
end

function Shell.build(options: Options): any
	local origin, width, depth = options.origin, options.width, options.depth
	local style = options.style or "concrete"
	local model = Instance.new("Model")
	model.Name = options.id
	model:AddTag("MapStructure")
	model:SetAttribute("StructureId", options.id)
	model:SetAttribute("Kind", "building")
	model:SetAttribute("Origin", origin)

	local function stations(length: number): { number }
		local spans = math.max(1, math.ceil((length - PIER) / 20))
		local out = {}
		for i = 0, spans do
			table.insert(out, half((length - PIER) * i / spans))
		end
		return out
	end
	local xs, zs = stations(width), stations(depth)

	local ground = piece(model, "f", "foundation", 1, {})
	ground:SetAttribute("Unbreakable", true)
	for x = 0, width - 1, TILE do
		for z = 0, depth - 1, TILE do
			box(
				ground,
				origin,
				"concrete",
				x,
				0,
				z,
				math.min(TILE, width - x),
				1,
				math.min(TILE, depth - z),
				"floor"
			)
		end
	end

	-- Floors and the roof are cut into bays between the piers, so that a corner can come down on its own.
	local function edges(stationsAlong: { number }, length: number): { number }
		local out = { 0 }
		for i = 2, #stationsAlong - 1 do
			table.insert(out, stationsAlong[i] + PIER / 2)
		end
		table.insert(out, length)
		return out
	end
	local ex, ez = edges(xs, width), edges(zs, depth)
	local nx, nz = #ex - 1, #ez - 1
	local function bayId(storey: number, i: number, j: number): string
		local prefix = if storey == options.storeys then "r" else `s{storey}_`
		return `{prefix}{(i - 1) * nz + j}`
	end

	for storey = 1, options.storeys do
		local base = (storey - 1) * STOREY
		local low = if storey == 1 then 1 else base
		local top = base + STOREY - FLOOR
		local piers: { [string]: string } = {} -- "i,j" of the station to the pier's id
		local count = 0
		for i, x in xs do
			for j, z in zs do
				if i ~= 1 and i ~= #xs and j ~= 1 and j ~= #zs then
					continue
				end
				count += 1
				local id = `p{storey}{count}`
				piers[`{i},{j}`] = id
				local under = {}
				if storey == 1 then
					table.insert(under, "f")
				else
					for bi = math.max(i - 1, 1), math.min(i, nx) do
						for bj = math.max(j - 1, 1), math.min(j, nz) do
							table.insert(under, bayId(storey - 1, bi, bj))
						end
					end
				end
				box(piece(model, id, "pier", storey, under), origin, style, x, low, z, PIER, top - low, PIER)
			end
		end

		-- One wall piece per span, along both axes. `put` places a box by its offset along the wall.
		local walls = 0
		local function wall(
			from: number,
			to: number,
			door: boolean,
			put: (string, number, number, number, number) -> ()
		)
			local gap = if door then DOOR else WINDOW
			local a = half((from + to - gap) / 2)
			for u = from, a - 0.5, TILE do
				put(style, u, low, math.min(TILE, a - u), top - low)
			end
			for u = a + gap, to - 0.5, TILE do
				put(style, u, low, math.min(TILE, to - u), top - low)
			end
			if door and storey == 1 then
				put(style, a, low + DOOR_HEIGHT, gap, top - low - DOOR_HEIGHT)
			else
				put(style, a, low, gap, SILL)
				put("glass", a, low + SILL, gap, HEAD - SILL)
				put(style, a, low + HEAD, gap, top - low - HEAD)
			end
		end
		local function span(
			under: string,
			door: boolean,
			from: number,
			to: number,
			place: (any, string, number, number, number, number) -> ()
		)
			walls += 1
			local made = piece(model, `w{storey}_{walls}`, "wall", storey, { under })
			wall(from, to, door, function(mat: string, u: number, y: number, length: number, height: number)
				place(made, mat, u, y, length, height)
			end)
		end
		for side, z in { 0, depth - WALL } do
			for i = 1, nx do
				local under = if storey == 1 then "f" else bayId(storey - 1, i, if side == 1 then 1 else nz)
				span(under, i == 1, xs[i] + PIER, xs[i + 1], function(made, mat, u, y, length, height)
					box(made, origin, mat, u, y, z, length, height, WALL)
				end)
			end
		end
		for side, x in { 0, width - WALL } do
			for j = 1, nz do
				local under = if storey == 1 then "f" else bayId(storey - 1, if side == 1 then 1 else nx, j)
				span(under, j == 1, zs[j] + PIER, zs[j + 1], function(made, mat, u, y, length, height)
					box(made, origin, mat, x, y, u, WALL, height, length)
				end)
			end
		end

		local role = if storey == options.storeys then "roof" else "slab"
		for i = 1, nx do
			for j = 1, nz do
				local under = {}
				for _, station in { { i, j }, { i + 1, j }, { i, j + 1 }, { i + 1, j + 1 } } do
					local id = piers[`{station[1]},{station[2]}`]
					if id then
						table.insert(under, id)
					end
				end
				local slab = piece(model, bayId(storey, i, j), role, storey, under)
				for x = ex[i], ex[i + 1] - 0.5, TILE do
					for z = ez[j], ez[j + 1] - 0.5, TILE do
						local sx, sz = math.min(TILE, ex[i + 1] - x), math.min(TILE, ez[j + 1] - z)
						box(slab, origin, "concrete", x, top, z, sx, FLOOR, sz, "floor")
					end
				end
			end
		end
	end
	return model
end

return Shell
