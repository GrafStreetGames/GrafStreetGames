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
	draw: (time: number) -> (),
}

local sin, floor = math.sin, math.floor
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

	local function draw(t: number)
		local bend, first = Config.BEND, Config.WAVES[1]
		for row = 0, count - 1 do
			local v = (row + 0.5) / count
			local y = (0.5 - v) * span
			local bent = bend.height * sin(bend.up * y + bend.speed * t)
			for column = 0, count - 1 do
				local x = ((column + 0.5) / count - 0.5) * span
				local swell = sin(first.across * x + first.up * y - first.speed * t + bent)
					+ 0.34 * sin(3 * TAU / span * x + 2 * TAU / span * y - 2.1 * t + bent)
					+ 0.22 * sin(TAU / span * x - 3 * TAU / span * y - 0.8 * t)
				field[row * count + column + 1] =
					math.clamp(floor((swell + 1.56) / 3.12 * levels) + 1, 1, levels)
			end
		end
		for row = 0, count - 1 do
			local top = row * size * rows
			local above = (row - 1) % count * count
			for column = 0, count - 1 do
				local at = row * count + column + 1
				local level = field[at]
				local left = field[row * count + (column - 1) % count + 1]
				local right = field[row * count + (column + 1) % count + 1]
				local up = field[above + column + 1]
				-- The waves run rightwards and down, so a band's front is where the next cell that way is lower.
				local down = field[(row + 1) % count * count + column + 1]
				local fill = tones[level]
				if lucky[at] and level >= 3 and left == level and right < level then
					fill = spark
				end
				local front = right < level
				local side = up ~= level or down < level
				local x = column * size * 4
				for py = 0, size - 1 do
					local start = top + py * rows + x
					for px = 0, size - 1 do
						local lit = level > 1
							and ((front and px >= size - line) or (side and up < level and py < line))
						buffer.writeu32(canvas, start + px * 4, if lit then edge else fill)
					end
				end
			end
		end
		image:WritePixelsBuffer(Vector2.zero, image.Size, canvas)
	end

	return { image = image, draw = draw }
end

return Cells
