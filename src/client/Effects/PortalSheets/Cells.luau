--!strict
--!native
--!optimize 2
-- The portal sheet's texture, redrawn a few times a second: square cells in a few flat violet tones, stepped by a wave
-- that rolls across, with a neon line along the front of every band. It repeats without a seam, so one image serves
-- every sheet. Its sines match the mesh waves in the config, so bright bands sit on the crests.

local AssetService = game:GetService("AssetService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.PortalSurface)

export type Cells = {
	image: EditableImage,
	-- Draws a quarter of the picture as it was at `time` when begun, and shows it once whole. True when it did.
	step: (time: number) -> boolean,
}

local sin, cos, floor = math.sin, math.cos, math.floor
local TAU = math.pi * 2

local function pack(color: Color3): number
	local r, g, b = floor(color.R * 255 + 0.5), floor(color.G * 255 + 0.5), floor(color.B * 255 + 0.5)
	return 0xFF000000 + b * 0x10000 + g * 0x100 + r
end

local Cells = {}

function Cells.new(style: Config.Style): Cells
	local pixels, count, line = Config.TEXTURE_PIXELS, style.cells, style.line
	local size = pixels // count
	local span = Config.TEXTURE_SPAN
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(pixels, pixels) })
	assert(image, "no memory left for the portal texture")

	local tones = {}
	for index, color in Config.TONES do
		tones[index] = pack(color)
	end
	local edge, spark = pack(Config.LINE), pack(Config.SPARK)
	local levels = #tones

	local canvas = buffer.create(pixels * pixels * 4)
	local rows = pixels * 4
	local field = table.create(count * count, 1)
	-- A fixed scatter of cells that may light up behind a front.
	local random = Random.new(7)
	local lucky = table.create(count * count, false)
	for index = 1, count * count do
		lucky[index] = random:NextNumber() < style.spark
	end

	local bend, first = Config.BEND, Config.WAVES[1]
	-- The sines that depend on the column alone, so a cell costs three multiplications and no sine.
	local sins, coss =
		{ table.create(count, 0), table.create(count, 0), table.create(count, 0) },
		{ table.create(count, 0), table.create(count, 0), table.create(count, 0) }
	for wave, across in { first.across, 3 * TAU / span, TAU / span } do
		for column = 1, count do
			local x = ((column - 0.5) / count - 0.5) * span
			sins[wave][column], coss[wave][column] = sin(across * x), cos(across * x)
		end
	end

	local function measure(t: number)
		for row = 0, count - 1 do
			local y = (0.5 - (row + 0.5) / count) * span
			local bent = bend.height * sin(bend.up * y + bend.speed * t)
			local a = first.up * y - first.speed * t + bent
			local b = 2 * TAU / span * y - 2.1 * t + bent
			local c = -3 * TAU / span * y - 0.8 * t
			local sa, ca, sb, cb, sc, cc = sin(a), cos(a), sin(b), cos(b), sin(c), cos(c)
			for column = 1, count do
				local swell = sins[1][column] * ca
					+ coss[1][column] * sa
					+ 0.34 * (sins[2][column] * cb + coss[2][column] * sb)
					+ 0.22 * (sins[3][column] * cc + coss[3][column] * sc)
				field[row * count + column] = math.clamp(floor((swell + 1.56) / 3.12 * levels) + 1, 1, levels)
			end
		end
	end

	-- One row of pixels without and one with the band's edge along the top, copied down the cell's height.
	local plain, topped = buffer.create(rows), buffer.create(rows)
	local function paint(row: number)
		local above = (row - 1) % count * count
		local under = (row + 1) % count * count
		for column = 0, count - 1 do
			local at = row * count + column + 1
			local level = field[at]
			local right = field[row * count + (column + 1) % count + 1]
			local up = field[above + column + 1]
			-- The waves run rightwards and down, so a band's front is where the next cell that way is lower.
			local down = field[under + column + 1]
			local fill = tones[level]
			if
				lucky[at]
				and level >= 3
				and field[row * count + (column - 1) % count + 1] == level
				and right < level
			then
				fill = spark
			end
			local front = level > 1 and right < level
			local side = level > 1 and up < level and (up ~= level or down < level)
			for px = 0, size - 1 do
				local offset = (column * size + px) * 4
				local color = if front and px >= size - line then edge else fill
				buffer.writeu32(plain, offset, color)
				buffer.writeu32(topped, offset, if side then edge else color)
			end
		end
		for py = 0, size - 1 do
			buffer.copy(canvas, (row * size + py) * rows, if py < line then topped else plain)
		end
	end

	local nextRow = 0
	local function step(t: number): boolean
		if nextRow == 0 then
			measure(t)
		end
		for row = nextRow, nextRow + count // 4 - 1 do
			paint(row)
		end
		nextRow = (nextRow + count // 4) % count
		if nextRow ~= 0 then
			return false
		end
		image:WritePixelsBuffer(Vector2.zero, image.Size, canvas)
		return true
	end

	return { image = image, step = step }
end

return Cells
