--!strict
--!native
--!optimize 2
-- A fish's body in voxels: where every slab is and how big, at a time. Pure, so that Lune can check it against the
-- baked map. `emit` is called for the parts in an order that never changes, so the caller can keep one Part each.

local Path = require("./Path")

export type Emit = (seg: number, cf: CFrame, size: Vector3, look: string) -> ()
export type Frame = { cf: CFrame, tuck: number, scale: number }

local Body = {}

local UP = Vector3.new(0, 1, 0)

-- Sideways swimming wave `d` studs behind the nose: small at the head, wide at the tail, running backwards.
function Body.wave(fish: any, d: number, t: number, tuck: number): number
	local w = fish.wave
	local x = math.clamp(d / (#fish.body * fish.segment), 0, 1)
	local amplitude = (w.base + w.gain * x ^ w.power) * (1 - w.tuckLoss * tuck)
	return amplitude * math.sin(2 * math.pi * (t * w.rate - d / w.long))
end

-- One frame a segment, nose first, at the middle of the segment. `nose` is how far along the path the nose is, and
-- `calm` scales the wave.
function Body.spine(
	config: any,
	fish: any,
	path: Path.Path,
	nose: number,
	t: number,
	calm: number,
	frames: { Frame }
)
	local tuck = Path.value(path, path.tucks, nose - #fish.body * fish.segment / 2)
	local scale = 1 - config.shrink * tuck
	local long = fish.segment * scale
	local function place(d: number): Vector3
		local q = nose - d * scale
		local ahead = Path.at(path, q + 1) - Path.at(path, q - 1)
		return Path.at(path, q) + ahead:Cross(UP).Unit * (Body.wave(fish, d, t, tuck) * scale * calm)
	end
	local before = place(0)
	for j = 1, #fish.body do
		local after = place(j * fish.segment)
		local forward = (before - after).Unit
		local right = forward:Cross(UP).Unit
		local q = nose - (j - 0.5) * long
		local v = Path.value(path, path.speeds, q)
		local bank = fish.bank
		local roll = math.clamp(Path.value(path, path.turns, q) * v * v / bank.per, -bank.most, bank.most)
			* (1 - bank.tuckLoss * tuck)
		local rolled = right * math.cos(roll) - right:Cross(forward) * math.sin(roll)
		frames[j] = {
			cf = CFrame.fromMatrix((before + after) / 2, rolled, rolled:Cross(forward), -forward),
			tuck = tuck,
			scale = scale,
		}
		before = after
	end
end

-- The thickness of the two caps of a segment, and the height of the flank between them: its top and its bottom.
function Body.caps(config: any, ring: { number }): (number, number, number)
	local cap = config.cap
	local thick = if ring[2] - ring[3] > cap.tall then cap.thick else cap.small
	return thick, ring[2] - thick, ring[3] + thick
end

-- Three touching slabs a segment (flank, deep back, pale belly), thin bright lines along the back's and the belly's
-- edges, one faint line a flank, the solid blocks (jaw, sail, tail fin) and the eyes. The flank of segment `seg` is the
-- first part emitted for it, with the look "flank": the fins hang their strands on it.
function Body.pose(config: any, fish: any, frames: { Frame }, emit: Emit)
	local scale = frames[1].scale
	local function slab(
		seg: number,
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		look: string
	)
		emit(
			seg,
			frames[seg].cf * CFrame.new(x * scale, y * scale, z * scale),
			Vector3.new(sx, sy, sz) * scale,
			look
		)
	end
	local long = fish.segment + 0.02
	local line = config.line
	local scan = config.scan
	for seg, ring in fish.body do
		local w = ring[1]
		local thick, top, bottom = Body.caps(config, ring)
		local half = w * config.cap.width
		slab(seg, 0, (top + bottom) / 2, 0, w * 2, top - bottom, long, "flank")
		slab(seg, 0, ring[2] - thick / 2, 0, half * 2, thick, long, "back")
		slab(seg, 0, ring[3] + thick / 2, 0, half * 2, thick, long, "belly")
		for _, s in { -1, 1 } do
			slab(seg, s * half, ring[2], 0, line, line, long, "edge")
			slab(seg, s * half, ring[3], 0, line, line, long, "edge")
			slab(seg, s * (w + 0.05), bottom + (top - bottom) * scan.at, 0, 0.1, scan.high, long, "scan")
		end
	end
	for _, block in fish.blocks do
		local mid = (block.d0 + block.d1) / 2
		local seg = math.clamp(math.floor(mid / fish.segment) + 1, 1, #fish.body)
		local z = mid - (seg - 0.5) * fish.segment
		local deep = block.d1 - block.d0
		slab(seg, 0, (block.y0 + block.y1) / 2, z, block.wide, block.y1 - block.y0, deep, block.look)
		if block.line then
			local y = if block.line > 0 then block.y1 else block.y0
			slab(seg, 0, y, z, block.wide + 0.1, line, deep, "edge")
		end
	end
	local eye = config.eye
	local w = fish.body[eye.segment][1]
	for _, s in { -1, 1 } do
		slab(eye.segment, s * (w + 0.1), eye.y, 0, 0.5, eye.size, eye.size, "eye")
		slab(eye.segment, s * (w + 0.4), eye.y, -0.2, 0.4, eye.pupil, eye.pupil, "pupil")
	end
end

return Body
