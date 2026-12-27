--!strict
-- Wall tones made from one palette colour, so every building stays in its own hue.
local Palette = require("../../palette")
local Types = require("../../types")

type Rgb = Types.Rgb
export type Tone = {
	main: Rgb,
	alt: Rgb, -- neighbouring panel
	deep: Rgb, -- recesses
	light: Rgb, -- ledges, frames
	pale: Rgb, -- the few parts that catch the light
}

local Tone = {}

function Tone.shade(colour: Rgb, factor: number): Rgb
	local out = {}
	for index = 1, 3 do
		out[index] = math.clamp(math.round(colour[index] * factor), 0, 255)
	end
	return out
end

function Tone.mix(a: Rgb, b: Rgb, share: number): Rgb
	local out = {}
	for index = 1, 3 do
		out[index] = math.round(a[index] + (b[index] - a[index]) * share)
	end
	return out
end

-- Colour for a pane that is drawn brighter than 1: a little deeper, so the glow keeps its hue.
function Tone.glow(colour: Rgb): Rgb
	local top = math.max(colour[1], colour[2], colour[3], 1)
	local out = {}
	for index = 1, 3 do
		out[index] = math.round((colour[index] / top) ^ 1.1 * top)
	end
	return out
end

function Tone.of(name: string): Tone
	local wall = assert(Palette.solid[name], `no wall colour named {name}`)
	return {
		main = Tone.shade(wall, 1.1),
		alt = Tone.shade(wall, 1.45),
		deep = Tone.shade(wall, 0.55),
		light = Tone.shade(wall, 2),
		pale = Tone.shade(wall, 2.7),
	}
end

return Tone
