--!strict
--!native
--!optimize 2
-- The long fins: where every strand starts and where its tip is. Tips share carrier parts, two or three neighbours to
-- one, so that moving the carriers moves every strand. Pure, so that Lune can check it.

local Body = require("./Body")
local Path = require("./Path")

export type Strand = {
	seg: number, -- the body segment the root sits on
	root: Vector3, -- x, y, studs behind the nose
	tip: Vector3,
	index: number, -- in its fish, for the low quality that draws every second one
}
export type Group = { strands: { Strand }, sway: number, phase: number, middle: Vector3, side: number }

local Fins = {}

local UP = Vector3.new(0, 1, 0)

local function vector(list: { number }, mirror: number): Vector3
	return Vector3.new(list[1] * mirror, list[2], list[3])
end

function Fins.groups(config: any, fish: any): { Group }
	local groups: { Group } = {}
	local index = 0
	for _, fan in fish.fans do
		for _, mirror in if fan.both then { -1, 1 } else { 1 } do
			local size = math.ceil(fan.count / math.ceil(fan.count / config.tips.group))
			local group: Group?
			for i = 0, fan.count - 1 do
				local u = i / math.max(1, fan.count - 1)
				local root = vector(fan.root, mirror):Lerp(vector(fan.rootLast, mirror), u)
				local tip = vector(fan.tip, mirror):Lerp(vector(fan.tipLast, mirror), u)
				if fan.weave then
					tip += Vector3.new(if i % 2 == 0 then fan.weave else -fan.weave, 0, 0)
				end
				if not group or i % size == 0 then
					group = {
						strands = {},
						sway = fan.sway,
						phase = index * config.tips.phase,
						middle = Vector3.zero,
						side = config.tips.side + config.tips.more * u,
					}
					table.insert(groups, group)
				end
				local g = group :: Group
				index += 1
				table.insert(g.strands, {
					seg = math.clamp(math.floor(root.Z / fish.segment) + 1, 1, #fish.body),
					root = root,
					tip = tip,
					index = index,
				})
				g.middle = g.middle:Lerp(tip, 1 / #g.strands)
			end
		end
	end
	return groups
end

-- A tip folded for a gap: smaller, and never further from the spine than `config.fold` when fully tucked.
function Fins.fold(config: any, tip: Vector3, tuck: number): Vector3
	local scale = 1 - config.shrink * tuck
	local x, y = tip.X * scale, tip.Y * scale
	local far = math.sqrt(x * x + y * y)
	local most = config.fold + (1 - tuck) * 40
	if far > most then
		x, y = x * most / far, y * most / far
	end
	return Vector3.new(x, y, tip.Z * scale)
end

-- The frame of a group's carrier: at its own distance behind the nose on the path, swaying and late.
function Fins.pose(
	config: any,
	fish: any,
	group: Group,
	path: Path.Path,
	nose: number,
	t: number,
	tuck: number,
	calm: number
): CFrame
	local tips = config.tips
	local middle = Fins.fold(config, group.middle, tuck)
	local q = nose - middle.Z
	local forward = (Path.at(path, q + 1) - Path.at(path, q - 1)).Unit
	local right = forward:Cross(UP).Unit
	local a = 2 * math.pi * tips.rate * (t - tips.late) + group.phase
	local loose = group.sway * calm * (1 - tuck)
	local side = middle.X
		+ group.side * loose * math.sin(a)
		+ Body.wave(fish, group.middle.Z, t, tuck) * calm * (1 - config.shrink * tuck)
	local low, high = 0, 0
	for _, strand in group.strands do
		local off = Fins.fold(config, strand.tip, tuck).Y - middle.Y
		low, high = math.min(low, off), math.max(high, off)
	end
	local height = math.clamp(middle.Y + tips.heave * loose * math.cos(a), tips.bottom - low, tips.top - high)
	local at = Path.at(path, q) + right * side + right:Cross(forward) * height
	return CFrame.fromMatrix(at, right, right:Cross(forward), -forward)
end

-- A strand's two curve aims, in the body's frame: the way and length from the root to its first control point, and from
-- the second control point to the tip.
function Fins.aims(config: any, strand: Strand): (Vector3, Vector3)
	local d = strand.tip - strand.root
	local along = d.Z * config.tips.curve
	return Vector3.new(d.X * config.tips.bulge, d.Y * config.tips.bulge, along), Vector3.new(0, 0, along)
end

return Fins
