--!strict
--!native
--!optimize 2
-- The portal pad's texture, redrawn a few times a second: round bands of pink that roll across, each with a soft pale
-- crest along its edges. Every pixel takes its colour from a smooth ramp, so the shapes have no steps. It repeats
-- without a seam, so one image serves every sheet. Its sines match the mesh waves in the config, so bright bands sit
-- on the crests.

local AssetService = game:GetService("AssetService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.PortalSurface)

export type Liquid = {
	image: EditableImage,
	-- Draws a quarter of the picture as it was at `time` when begun, and shows it once whole. True when it did.
	step: (time: number) -> boolean,
}

local sin, cos = math.sin, math.cos
local TAU = math.pi * 2
local STEPS = 512
local HIGH = 1.56 -- the most the three waves add up to

local function pack(color: Color3): number
	local r, g, b = (color.R * 255 + 0.5) // 1, (color.G * 255 + 0.5) // 1, (color.B * 255 + 0.5) // 1
	return 0xFF000000 + b * 0x10000 + g * 0x100 + r
end

local function smooth(value: number): number
	local v = math.clamp(value, 0, 1)
	return v * v * (3 - 2 * v)
end

-- The colour for every height of the liquid: the tones from trough to crest melting into each other over a short
-- step, with a pale line where they do.
local function makeRamp(broad: boolean): { number }
	local tones = if broad then Config.BROAD_TONES else Config.TONES
	local pale = if broad then Config.BROAD_LINE else Config.LINE
	local levels = #tones
	local soft = if broad then Config.BROAD_TONE_SOFTNESS else Config.TONE_SOFTNESS
	local line = if broad then Config.BROAD_LINE_WIDTH else Config.LINE_WIDTH
	local ramp = table.create(STEPS, 0)
	for index = 1, STEPS do
		local at = (index - 1) / (STEPS - 1) * levels
		local color = tones[1]
		for edge = 1, levels - 1 do
			color = color:Lerp(tones[edge + 1], smooth((at - edge) / soft + 0.5))
		end
		local nearest = math.clamp(math.floor(at + 0.5), 1, levels - 1)
		-- Stronger on the higher bands.
		local strength = smooth(1 - math.abs(at - nearest) / line) * (0.35 + 0.65 * nearest / (levels - 1))
		ramp[index] = pack(color:Lerp(pale, strength))
	end
	return ramp
end

local Liquid = {}

-- `broad`: the soft tones of a tall pad.
function Liquid.new(broad: boolean?): Liquid
	local pixels = Config.TEXTURE_PIXELS
	local span = Config.TEXTURE_SPAN
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(pixels, pixels) })
	assert(image, "no memory left for the portal texture")

	local ramp = makeRamp(broad == true)
	local canvas = buffer.create(pixels * pixels * 4)
	local bend, first = Config.BEND, Config.WAVES[1]
	-- The sines that depend on the column alone, so a pixel costs a few multiplications and no sine.
	local sins, coss =
		{ table.create(pixels, 0), table.create(pixels, 0), table.create(pixels, 0) },
		{ table.create(pixels, 0), table.create(pixels, 0), table.create(pixels, 0) }
	for wave, across in { first.across, 3 * TAU / span, TAU / span } do
		for column = 1, pixels do
			local x = ((column - 0.5) / pixels - 0.5) * span
			sins[wave][column], coss[wave][column] = sin(across * x), cos(across * x)
		end
	end
	local s1, c1, s2, c2, s3, c3 = sins[1], coss[1], sins[2], coss[2], sins[3], coss[3]
	local scale = (STEPS - 1) / (2 * HIGH)

	local nextRow, began = 0, 0
	local function step(t: number): boolean
		if nextRow == 0 then
			began = t
		end
		for row = nextRow, nextRow + pixels // 4 - 1 do
			local y = (0.5 - (row + 0.5) / pixels) * span
			local bent = bend.height * sin(bend.up * y + bend.speed * began)
			local a = first.up * y - first.speed * began + bent
			local b = 2 * TAU / span * y - 2.1 * began + bent
			local c = -3 * TAU / span * y - 0.8 * began
			local sa, ca, sb, cb, sc, cc = sin(a), cos(a), sin(b), cos(b), sin(c), cos(c)
			local offset = row * pixels * 4
			for column = 1, pixels do
				local swell = s1[column] * ca
					+ c1[column] * sa
					+ 0.34 * (s2[column] * cb + c2[column] * sb)
					+ 0.22 * (s3[column] * cc + c3[column] * sc)
				buffer.writeu32(canvas, offset, ramp[((swell + HIGH) * scale) // 1 + 1])
				offset += 4
			end
		end
		nextRow = (nextRow + pixels // 4) % pixels
		if nextRow ~= 0 then
			return false
		end
		image:WritePixelsBuffer(Vector2.zero, image.Size, canvas)
		return true
	end

	return { image = image, step = step }
end

return Liquid
