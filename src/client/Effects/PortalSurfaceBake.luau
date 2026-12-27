--!strict
-- Draws the portal sheet's textures once: folded, flowing crest lines that repeat without a seam.
-- Everything is a sum of sine waves with whole repeats across the image, which is what makes it seamless.
-- Yields between slices of work so loading never stalls a frame.

local AssetService = game:GetService("AssetService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.PortalSurface)

-- Flat list, four numbers per wave: repeats across, repeats down, offset, strength.
type Waves = { number }

local WARP_X: Waves = { 1, 1, 0.13, 0.031, 1, -2, 0.61, 0.020, 3, 2, 0.27, 0.010, 2, -5, 0.40, 0.006 }
local WARP_Y: Waves = { 2, -1, 0.37, 0.035, 1, 2, 0.83, 0.018, 4, -1, 0.11, 0.010 }
local CLOUDS: Waves = { 1, 1, 0.2, 1, 2, -1, 0.5, 0.7, 1, -3, 0.9, 0.5, 3, 2, 0.33, 0.4 }
local FADE_CREST: Waves = { 1, -1, 0.6, 1, 2, 1, 0.15, 0.8, 3, -2, 0.45, 0.6 }
local FADE_STRANDS: Waves = { 1, 1, 0.1, 1, 2, -2, 0.65, 0.8, 1, 3, 0.45, 0.6 }
local FADE_VEIN: Waves = { 2, 1, 0.35, 1, 1, -3, 0.85, 0.8, 4, 1, 0.5, 0.5 }
local FADE_CROSS: Waves = { 1, -2, 0.55, 1, 3, 1, 0.05, 0.8, 1, 4, 0.7, 0.5 }
local THICKNESS: Waves = { 2, 3, 0.15, 1, 3, -1, 0.4, 0.8 }
local CREST: Waves = { 1, -2, 0.3, 0.17, 2, 1, 0.71, 0.11, 1, 3, 0.12, 0.08, 4, -3, 0.5, 0.02 }
local STRANDS: Waves = { 1, 2, 0.4, 0.3, 3, -1, 0.1, 0.16, 2, 4, 0.6, 0.06 }
local VEIN: Waves = { 1, -1, 0.8, 0.22, 2, 3, 0.3, 0.1, 4, 1, 0.2, 0.03 }
local CROSS: Waves = { 2, 2, 0.9, 0.2, 3, -1, 0.2, 0.12, 1, 4, 0.66, 0.06 }

local TABLE_SIZE = 4096
local SINE = table.create(TABLE_SIZE, 0)
for i = 1, TABLE_SIZE do
	SINE[i] = math.sin((i - 1) / TABLE_SIZE * 2 * math.pi)
end

local function sum(waves: Waves, u: number, v: number): number
	local total = 0
	for i = 1, #waves, 4 do
		local turn = waves[i] * u + waves[i + 1] * v + waves[i + 2]
		total += waves[i + 3] * SINE[(turn * TABLE_SIZE // 1) % TABLE_SIZE + 1]
	end
	return total
end

-- Distances in the drawing recipe were tuned at 512 pixels.
local TUNED_PIXELS = 512

-- The body fills the sheet and is solid. The veil is only fine veins, see-through in between.
export type Textures = { body: EditableImage, glow: EditableImage, veil: EditableImage }

local function bake(): Textures
	local n = Config.TEXTURE_PIXELS
	local count = n * n
	local sliceStart = os.clock()
	local function breathe()
		if (os.clock() - sliceStart) * 1000 > Config.BAKE_BUDGET then
			task.wait()
			sliceStart = os.clock()
		end
	end

	-- First pass: four phase fields. A bright line sits where a phase passes a whole number.
	local crest, strands = buffer.create(count * 8), buffer.create(count * 8)
	local vein, cross = buffer.create(count * 8), buffer.create(count * 8)
	for row = 0, n - 1 do
		local v = row / n
		for column = 0, n - 1 do
			local u = column / n
			local x, y = u + sum(WARP_X, u, v), v + sum(WARP_Y, u, v)
			local phase = 3 * x + y + 0.1 + sum(CREST, x, y)
			local at = (row * n + column) * 8
			buffer.writef64(crest, at, phase)
			buffer.writef64(strands, at, 3 * phase + sum(STRANDS, u, v))
			buffer.writef64(vein, at, 2 * x + 2 * y + 0.2 + sum(VEIN, x, y))
			buffer.writef64(cross, at, x - 3 * y + 0.55 + sum(CROSS, x, y))
		end
		breathe()
	end

	-- Second pass: distance to the nearest line on both sides, then colour.
	local perPixel = n / TUNED_PIXELS
	local column, row = 0, 0
	-- Returns the line with a soft skirt, and the lit slope behind it.
	local function fold(field: buffer, turns: number, width: number, falloff: number): (number, number)
		local phase = buffer.readf64(field, (row * n + column) * 8)
		local right = buffer.readf64(field, (row * n + (column + 1) % n) * 8) - phase
		local down = buffer.readf64(field, ((row + 1) % n * n + column) * 8) - phase
		-- The phase jumps by whole turns where the image wraps.
		right -= math.round(right)
		down -= math.round(down)
		local usual = turns / TUNED_PIXELS
		local steep = math.sqrt(right * right + down * down) * perPixel
		-- Where the phase levels out, lines would close into rings around a point. Fade them so nothing has a centre.
		local flat = math.clamp((steep / usual - 0.42) / 0.5, 0, 1)
		local slope = math.max(steep, 0.35 * usual)
		local behind = phase % 1
		local ahead = (1 - behind) / slope
		local distance = math.min(behind / slope, ahead) / width
		return flat * (0.72 * math.exp(-distance * distance) + 0.28 * math.exp(-distance * 0.45)),
			math.exp(-behind * falloff) * (1 - math.exp(-ahead / (width * 5)))
	end

	local body, glow, veil = buffer.create(count * 4), buffer.create(count * 4), buffer.create(count * 4)
	local function write(target: buffer, at: number, color: Color3, opacity: number)
		buffer.writeu8(target, at, color.R * 255)
		buffer.writeu8(target, at + 1, color.G * 255)
		buffer.writeu8(target, at + 2, color.B * 255)
		buffer.writeu8(target, at + 3, opacity * 255)
	end
	local deep, high, hot = Config.DEEP, Config.BODY, Config.CREST
	for y = 0, n - 1 do
		row = y
		local v = y / n
		for x = 0, n - 1 do
			column = x
			local u = x / n
			local thick = math.clamp(1 + 0.45 * sum(THICKNESS, u, v), 0.45, 1.9)
			local line, slope = fold(crest, 3.2, 2.3 * thick, 2.6)
			local strand, strandSlope = fold(strands, 9.5, 1.6 * thick, 2.2)
			local fine = fold(vein, 2.9, 1.5 * thick, 3)
			local crossLine, crossSlope = fold(cross, 3.2, 1.6 * thick, 3)
			local fadeCrest = math.clamp(sum(FADE_CREST, u, v) * 0.3125 + 0.55, 0, 1)
			local fadeStrands = math.clamp(sum(FADE_STRANDS, u, v) * 0.375 + 0.3, 0, 1)
			local fadeVein = math.clamp(sum(FADE_VEIN, u, v) * 0.4 + 0.42, 0, 1)
			local fadeCross = math.clamp(sum(FADE_CROSS, u, v) * 0.4 + 0.4, 0, 1)

			local light = 0.3 + 0.085 * sum(CLOUDS, u, v) + 0.42 * slope * (0.4 + 0.6 * fadeCrest)
			light = math.clamp(light + 0.1 * strandSlope * fadeStrands + 0.16 * crossSlope * fadeCross, 0, 1)
			local bright = 0.85 * line * math.max(fadeCrest, 0.08) ^ 1.5 + 0.16 * strand * fadeStrands ^ 1.5
			bright = math.clamp(bright, 0, 1)

			local at = (y * n + x) * 4
			write(body, at, deep:Lerp(high, light):Lerp(hot, bright), 1)
			local level = math.clamp(0.24 + 0.4 * light + 0.6 * bright, 0, 1) * 255 // 1
			buffer.writeu32(glow, at, 0xFF000000 + level * 0x010101)
			local floating = math.clamp(0.6 * fine * fadeVein ^ 1.5 + 0.5 * crossLine * fadeCross ^ 1.5, 0, 1)
			write(veil, at, high:Lerp(hot, 0.35 + 0.65 * floating), floating)
		end
		breathe()
	end

	local size = Vector2.new(n, n)
	local function image(pixels: buffer): EditableImage
		local made = AssetService:CreateEditableImage({ Size = size })
		assert(made, "no memory left for the portal texture")
		made:WritePixelsBuffer(Vector2.zero, size, pixels)
		return made
	end
	return { body = image(body), glow = image(glow), veil = image(veil) }
end

return bake
