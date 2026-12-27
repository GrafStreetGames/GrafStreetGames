--!strict
--!native
--!optimize 2
-- The fish in voxels: where every part is and how big, at a time of the lap. Pure, so that Lune can check it against
-- the baked map. `emit` is called for the parts in an order that never changes, so the caller can keep one Part each.

local Path = require("./Path")

export type Emit = (kind: string, seg: number, cf: CFrame, size: Vector3, look: string) -> ()
export type Frame = { cf: CFrame, tuck: number, late: number, roll: number }

local Body = {}

local UP = Vector3.new(0, 1, 0)

-- Sideways amplitude of the swimming wave, `x` from 0 at the nose to 1 at the tail.
function Body.amplitude(config: any, x: number, tuck: number): number
	local w = config.wave
	return (w.base + w.gain * x ^ w.power) * (1 - w.tuckLoss * tuck)
end

-- Sideways offset of the spine `d` studs behind the nose. The wave runs from the nose to the tail.
function Body.wave(config: any, d: number, t: number, tuck: number): number
	local w = config.wave
	local x = math.clamp(d / config.length, 0, 1)
	return Body.amplitude(config, x, tuck) * math.sin(2 * math.pi * (t * w.rate - d / w.long))
end

local function roll(config: any, path: Path.Path, q: number): number
	local bank = config.bank
	local v = Path.value(path, path.speeds, q)
	local tuck = Path.value(path, path.tucks, q)
	local turn = Path.value(path, path.turns, q)
	return math.clamp(turn * v * v / bank.per, -bank.most, bank.most) * (1 - bank.tuckLoss * tuck)
end

-- The spine frames at time `t`: right, up and back of the fish at every segment. `calm` scales the wave.
local places: { Vector3 } = {}
function Body.spine(config: any, path: Path.Path, t: number, calm: number, frames: { Frame })
	local nose = Path.distance(path, t % config.period)
	local segment = config.segment
	-- One place a segment and one past either end; each frame looks from the place behind to the place ahead.
	for j = -1, config.frames do
		local d = j * segment
		local q = nose - d
		local p = Path.at(path, q)
		local ahead = Path.at(path, q + 1) - Path.at(path, q - 1)
		local right = ahead:Cross(UP).Unit
		places[j + 2] = p + right * (Body.wave(config, d, t, Path.value(path, path.tucks, q)) * calm)
	end
	for j = 0, config.frames - 1 do
		local q = nose - j * segment
		local forward = (places[j + 1] - places[j + 3]).Unit
		local right = forward:Cross(UP).Unit
		local bank = roll(config, path, q)
		local up = right:Cross(forward)
		local rolled = right * math.cos(bank) - up * math.sin(bank)
		local behind = q - Path.value(path, path.speeds, q) * config.fins.late
		frames[j + 1] = {
			cf = CFrame.fromMatrix(places[j + 2], rolled, rolled:Cross(forward), -forward),
			tuck = Path.value(path, path.tucks, q),
			late = Path.value(path, path.tucks, behind),
			roll = roll(config, path, behind) - bank,
		}
	end
end

-- The body and the fins, hung on the frames. `beat` is 0 when the fins should not beat.
function Body.pose(config: any, frames: { Frame }, t: number, beat: number, emit: Emit)
	local long = config.segment + 0.02
	-- `seg` is the body segment, the nose 0; fins carry the one they hang on.
	local function add(
		seg: number,
		frame: CFrame,
		x: number,
		y: number,
		z: number,
		size: Vector3,
		look: string
	)
		emit("fish", seg, frame * CFrame.new(x, y, z), size, look)
	end
	local function swell(j: number): number
		return 1 + config.swell * (1 - frames[j + 1].tuck)
	end
	-- Three solid slabs a segment (dark back, flank, pale belly) with one line along the back and one along the belly.
	for index, ring in config.body do
		local j = index - 1
		local g = swell(j)
		local w, top, bottom, sky = ring[1] * g, ring[2] * g, ring[3] * g, ring[4] * g
		local f = frames[index].cf
		local low = bottom * 0.55
		add(j, f, 0, (top + sky) / 2, 0, Vector3.new(w * 1.5, top - sky, long), "back")
		add(j, f, 0, (sky + low) / 2, 0, Vector3.new(w * 2, sky - low, long), "flank")
		add(j, f, 0, (low + bottom) / 2, 0, Vector3.new(w * 1.4, low - bottom, long), "belly")
		add(j, f, 0, top + 0.2, 0, Vector3.new(0.6, 0.45, long), "edge")
		add(j, f, 0, bottom - 0.15, 0, Vector3.new(0.5, 0.35, long), "edge")
		if table.find(config.windows, j) then
			local h = if j % 2 == 0 then -0.3 else -1.3
			add(j, f, 0, h * g, 0, Vector3.new(w * 2 + 0.3, 0.6, 1.1), "window")
		end
	end
	-- Head: a ringed eye on each side, a dropped lower jaw with a dark gap above it and a lit throat.
	local g = swell(2)
	local brow = frames[3].cf
	local wide = config.body[3][1] * g
	for _, s in { -1, 1 } do
		add(2, brow, s * (wide + 0.15), 1.4 * g, 0, Vector3.new(0.3, 3.2, 3.2), "edge")
		add(2, brow, s * (wide + 0.35), 1.4 * g, -0.3, Vector3.new(0.3, 1.7, 1.7), "eye")
	end
	local nose, chin = frames[1].cf, frames[2].cf
	add(0, nose, 0, -3.5 * g, -0.6, Vector3.new(2.8 * g, 0.9, long + 1), "belly")
	add(0, nose, 0, -3.0 * g, -1.0, Vector3.new(2.9 * g, 0.35, long), "edge")
	add(1, chin, 0, -4.0 * g, 0, Vector3.new(4.4 * g, 1.2, long), "belly")
	add(1, chin, 0, -4.7 * g, 0, Vector3.new(0.5, 0.35, long), "edge")
	add(2, brow, 0, -3.6 * g, 0, Vector3.new(5 * g, 2.2, long), "belly")
	add(2, brow, 0, -2.4 * g, -0.6, Vector3.new(2.2, 0.7, 1.6), "finEdge")

	-- The sail: touching columns, swept back, orange-capped.
	for index, height in config.sail do
		local j = index + 3
		local frame = frames[j + 1]
		local high = height * (0.2 + 0.8 * (1 - frame.late))
		local root = frame.cf
			* CFrame.Angles(0, 0, -frame.roll)
			* CFrame.new(0, config.body[j + 1][2] * swell(j), 0.4 * high / 4)
		add(j, root, 0, high / 2, 0, Vector3.new(0.7, high, long), "back")
		add(j, root, 0, high, 0, Vector3.new(0.9, 0.55, long), "edge")
	end
	-- Wing fins: four overlapping strips that make one paddle, orange at the tips.
	local wing = frames[6]
	local tuck, spread = wing.late, 1 - wing.late
	local stroke = config.fins.beat * math.sin(2 * math.pi * t * config.fins.beatRate - 1.2) * spread * beat
	local reaches = { 13, 12, 9.5, 6.5 }
	for _, s in { -1, 1 } do
		for i, full in reaches do
			local reach = full * (0.35 + 0.65 * spread)
			local sweep = 0.45 + i * 0.05 + tuck * (1.0 - 0.05 * i)
			local root = wing.cf
				* CFrame.Angles(0, 0, -wing.roll)
				* CFrame.new(s * 3.6 * swell(5), -2.4, i * 1.7 - 4)
				* CFrame.Angles(0, 0, s * (-0.22 + stroke))
				* CFrame.Angles(0, -s * sweep, 0)
			add(5, root, s * reach / 2, 0, 0, Vector3.new(reach, 0.45, 2), "flank")
			add(5, root, s * reach, 0, 0, Vector3.new(0.9, 0.6, 2), "finEdge")
		end
		local belly = frames[11]
		local high = 3.5 * (0.4 + 0.6 * (1 - belly.late))
		local root = belly.cf
			* CFrame.new(s * 1.6, -3.8 * swell(10), 0)
			* CFrame.Angles(-0.75 - belly.late * 0.5, 0, 0)
			* CFrame.Angles(0, 0, s * 0.5 * (1 - belly.late))
		emit("fish", 10, root * CFrame.new(0, -high / 2, 0), Vector3.new(0.5, high, 2.4), "fin")
	end
	-- Tail: a thick peduncle, then a forked fan of columns. Each hangs on a later frame, so the fan swings behind.
	local peduncle = frames[19].cf
	add(18, peduncle, 0, 0.2, -1.2, Vector3.new(1.8, 4, long + 1), "fin")
	local open = 1 - 0.5 * frames[19].late
	for index, column in config.tail do
		local frame = frames[18 + index + 1].cf
		local up, down = column[1] * open, column[2] * open
		local notch, under = column[3] * open, column[4] * open
		local deep = Vector3.new(0.7, 0, long + 0.15)
		local function piece(from: number, to: number)
			add(18, frame, 0, (from + to) / 2, -1.4, deep + Vector3.new(0, to - from, 0), "fin")
		end
		if notch > 0 then
			piece(notch, up)
			piece(-down, -under)
		else
			piece(-down, up)
		end
		add(18, frame, 0, up, -1.4, Vector3.new(0.95, 0.7, long + 0.15), "finEdge")
		add(18, frame, 0, -down, -1.4, Vector3.new(0.95, 0.7, long + 0.15), "finEdge")
	end
end

-- A number from 0 to 1 that is the same on every client.
local function noise(a: number, b: number): number
	local x = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
	return x - math.floor(x)
end
Body.noise = noise

-- Loose voxels left behind on the path.
function Body.trail(config: any, path: Path.Path, t: number, emit: Emit)
	local trail = config.trail
	local nose = Path.distance(path, t % config.period)
	for i = 0, trail.count - 1 do
		local share = i / (trail.count - 1)
		local q = nose - config.length - share * trail.long
		local out = Vector3.new(noise(i, 1) - 0.5, noise(i, 2) - 0.5, noise(i, 3) - 0.5)
		local far = trail.drift * (0.35 + 0.65 * share)
		local size = trail.size + (trail.last - trail.size) * share
		emit(
			"trail",
			i,
			CFrame.new(Path.at(path, q) + out.Unit * far),
			Vector3.new(size, size, size),
			if i % 3 == 0 then "finEdge" elseif i % 3 == 1 then "fin" else "flank"
		)
	end
end

-- Five voxels of a small fish of length `long`, head towards -z of `frame`.
local function little(frame: CFrame, long: number, wag: number, kind: string, seg: number, emit: Emit)
	local u = long / 7
	local function add(cf: CFrame, x: number, y: number, z: number, look: string)
		emit(kind, seg, cf, Vector3.new(x * u, y * u, z * u), look)
	end
	add(frame * CFrame.new(0, 0, -2.2 * u), 1.3, 1.6, 2, "flank")
	add(frame * CFrame.new(0, 0.2 * u, -0.2 * u), 1.6, 2.1, 2.1, "back")
	add(frame * CFrame.new(0, 1.5 * u, 0), 0.3, 1.2, 1.4, "edge")
	local tail = frame * CFrame.new(0, 0, u) * CFrame.Angles(0, wag, 0)
	add(tail * CFrame.new(0, 0, 0.7 * u), 0.9, 1.1, 1.6, "fin")
	add(tail * CFrame.new(0, 0.2 * u, 2.1 * u), 0.35, 2.8, 1.1, "finEdge")
end

function Body.followers(config: any, path: Path.Path, t: number, calm: number, emit: Emit)
	local nose = Path.distance(path, t % config.period)
	for index, entry in config.followers do
		local q = nose - config.length - entry[1]
		local tuck = Path.value(path, path.tucks, q)
		local p = Path.at(path, q)
		local forward = (Path.at(path, q + 1) - Path.at(path, q - 1)).Unit
		local right = forward:Cross(UP).Unit
		local at = p + (right * entry[2] + right:Cross(forward) * entry[3]) * (1 - tuck)
		local wag = 0.45 * calm * math.sin(2 * math.pi * (t * 1.3 + index / 3))
		little(CFrame.lookAlong(at, forward), 7, wag, "follower", index, emit)
	end
end

-- The echo in the projector's light: a 9-stud copy, fourteen parts, circling over the iris.
function Body.echo(config: any, t: number, emit: Emit)
	local echo = config.echo
	local a = 2 * math.pi * t / echo.turn
	local at = Vector3.new(math.cos(a) * echo.radius, echo.y, math.sin(a) * echo.radius)
	local frame = CFrame.lookAlong(at, Vector3.new(-math.sin(a), 0, math.cos(a)))
	local function add(x: number, y: number, z: number, sx: number, sy: number, sz: number, look: string)
		emit("echo", 0, frame * CFrame.new(x, y, z), Vector3.new(sx, sy, sz), look)
	end
	add(0, 0, -3.8, 0.7, 0.7, 1, "back")
	add(0, 0, -2.6, 1, 1.3, 1.4, "flank")
	add(0, 0, -1.2, 1.1, 1.6, 1.4, "flank")
	add(0, 0, 0.2, 0.9, 1.4, 1.4, "back")
	add(0, 0, 1.6, 0.7, 1, 1.4, "flank")
	add(0, 0, 2.9, 0.4, 0.6, 1.2, "back")
	add(0, 0.2, -3, 1.2, 0.3, 0.3, "window")
	add(0, 1.3, -1.2, 0.2, 1.2, 0.8, "edge")
	add(0, 1.6, -0.2, 0.2, 1.6, 0.8, "edge")
	add(0, 1.1, 0.8, 0.2, 0.9, 0.8, "edge")
	add(0, 1, 4, 0.2, 2, 0.8, "finEdge")
	add(0, -0.7, 4, 0.2, 1.3, 0.8, "finEdge")
	add(1.2, -0.5, -1.4, 1.6, 0.2, 0.7, "flank")
	add(-1.2, -0.5, -1.4, 1.6, 0.2, 0.7, "flank")
end

-- How much of the echo shows: gone while the fish itself dives through the light.
function Body.echoShows(config: any, t: number): number
	local echo, lap = config.echo, t % config.period
	if lap >= echo.gone then
		return math.max(0, 1 - (lap - echo.gone) / echo.fade)
	end
	return math.clamp((lap - echo.back) / echo.fade, 0, 1)
end

return Body
