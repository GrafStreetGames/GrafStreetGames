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
function Body.spine(config: any, path: Path.Path, t: number, calm: number, frames: { Frame })
	local nose = Path.distance(path, t % config.period)
	local function place(d: number): Vector3
		local q = nose - d
		local p = Path.at(path, q)
		local ahead = Path.at(path, q + 1) - Path.at(path, q - 1)
		local right = ahead:Cross(UP).Unit
		return p + right * (Body.wave(config, d, t, Path.value(path, path.tucks, q)) * calm)
	end
	for j = 0, config.frames - 1 do
		local d = j * config.segment
		local q = nose - d
		local forward = (place(d - 1) - place(d + 1)).Unit
		local right = forward:Cross(UP).Unit
		local bank = roll(config, path, q)
		local up = right:Cross(forward)
		local rolled = right * math.cos(bank) - up * math.sin(bank)
		local behind = q - Path.value(path, path.speeds, q) * config.fins.late
		frames[j + 1] = {
			cf = CFrame.fromMatrix(place(d), rolled, rolled:Cross(forward), -forward),
			tuck = Path.value(path, path.tucks, q),
			late = Path.value(path, path.tucks, behind),
			roll = roll(config, path, behind) - bank,
		}
	end
end

-- The body and the fins, hung on the frames. `beat` is 0 when the fins should not beat.
function Body.pose(config: any, frames: { Frame }, t: number, beat: number, emit: Emit)
	local long = config.segment - 0.1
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
	for index, ring in config.body do
		local j = index - 1
		local w, top, bottom, sky = ring[1], ring[2], ring[3], ring[4]
		local f = frames[index].cf
		add(j, f, 0, (top + sky) / 2, 0, Vector3.new(w * 1.5, top - sky, long), "back")
		add(j, f, 0, (sky + bottom * 0.55) / 2, 0, Vector3.new(w * 2, sky - bottom * 0.55, long), "flank")
		add(j, f, 0, bottom * 0.775, 0, Vector3.new(w * 1.3, -bottom * 0.45, long), "belly")
		add(j, f, 0, top + 0.2, 0, Vector3.new(0.5, 0.4, long), "edge")
		add(j, f, 0, bottom - 0.15, 0, Vector3.new(0.4, 0.3, long), "edge")
		local before = if index > 1 then config.body[index - 1][4] else sky
		for _, s in { -1, 1 } do
			add(j, f, s * (w + 0.1), sky, 0, Vector3.new(0.25, 0.3, long), "edge")
			-- The risers of the skyline between two segments of different height.
			if math.abs(before - sky) > 0.3 then
				local size = Vector3.new(0.25, math.abs(before - sky), 0.3)
				add(j, f, s * (w + 0.1), (before + sky) / 2, -config.segment / 2, size, "edge")
			end
		end
		if table.find(config.windows, j) then
			for _, h in if j % 3 ~= 0 then { -1.2, 0.6 } else { -0.6 } do
				add(j, f, 0, h * (if w > 3 then 1 else 0.6), 0, Vector3.new(w * 2 + 0.5, 0.8, 1.1), "window")
			end
		end
	end
	-- Head: eyes under a blunt brow, an open jaw and a lamp at the throat.
	local brow, nose = frames[3].cf, frames[1].cf
	add(2, brow, 0, 0.9, 0.4, Vector3.new(7.4, 1.8, 1.8), "eye")
	add(2, brow, 0, 0.9, 0.3, Vector3.new(7.8, 0.9, 0.9), "window")
	add(0, nose, 0, -1.3, -2.2, Vector3.new(2.8, 0.8, 2.4), "belly")
	add(0, nose, 0, 1.0, -2.4, Vector3.new(2.6, 1.0, 2.2), "back")
	add(0, nose, 0, 1.6, -2.4, Vector3.new(2.7, 0.25, 2.3), "edge")

	-- A slat from `root`, along its own up or right, with a bright tip.
	local function slat(seg: number, root: CFrame, along: Vector3, size: Vector3, tip: Vector3, look: string)
		emit("fish", seg, root * CFrame.new(along / 2), size, look)
		emit("fish", seg, root * CFrame.new(along), tip, "edge")
	end
	for index, height in config.sail do
		local j = index + 3
		local frame = frames[j + 1]
		local tuck = frame.late
		local high = height * (0.12 + 0.88 * (1 - tuck))
		local root = frame.cf
			* CFrame.Angles(0, 0, -frame.roll)
			* CFrame.new(0, config.body[j + 1][2], 0)
			* CFrame.Angles(0.55 + 0.75 * tuck, 0, 0)
		slat(
			j,
			root,
			Vector3.new(0, high, 0),
			Vector3.new(0.6, high, 1.9),
			Vector3.new(0.8, 0.7, 2.1),
			if j % 2 == 1 then "back" else "flank"
		)
	end
	local wing = frames[6]
	local tuck, spread = wing.late, 1 - wing.late
	local stroke = config.fins.beat * math.sin(2 * math.pi * t * config.fins.beatRate - 1.2) * spread * beat
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			local reach = (18 - 2.2 * i) * (0.35 + 0.65 * spread)
			local sweep = 0.35 + i * 0.2 + tuck * (1.1 - 0.1 * i)
			local droop = -0.18 + stroke * (1 + 0.15 * i) / 1.75
			local root = wing.cf
				* CFrame.Angles(0, 0, -wing.roll)
				* CFrame.new(s * 3.6, -1.6, i * 1.0 - 1.5)
				* CFrame.Angles(0, 0, s * droop)
				* CFrame.Angles(0, -s * sweep, 0)
			slat(
				5,
				root,
				Vector3.new(s * reach, 0, 0),
				Vector3.new(reach, 0.5, 1.5),
				Vector3.new(0.8, 0.7, 1.7),
				if i % 2 == 1 then "flank" else "back"
			)
		end
		local belly = frames[11]
		for i = 0, 2 do
			local high = (4 - i) * (0.4 + 0.6 * (1 - belly.late))
			local root = belly.cf
				* CFrame.new(s * 1.6, -3.6, i * 1.1)
				* CFrame.Angles(-0.75 - belly.late * 0.5, 0, 0)
				* CFrame.Angles(0, 0, s * 0.5 * (1 - belly.late))
			emit("fish", 10, root * CFrame.new(0, -high / 2, 0), Vector3.new(0.5, high, 1), "belly")
		end
	end
	-- Tail: a long upper and a short lower lobe. Each slat hangs on a later frame than the last, so the tips lag.
	local fold = frames[19].late
	for _, lobe in { { 1, 7, 23 }, { -1, 5, 15 } } do
		local side, count, first = lobe[1], lobe[2], lobe[3]
		for i = 0, count - 1 do
			local reach = (first - i * 2.2) * (1 - 0.58 * fold)
			local lean = (1.0 - 0.14 * i) * (1 - 0.62 * fold)
			local at = math.min(config.frames - 1, 18 + i // 3)
			local root = frames[at + 1].cf
				* CFrame.new(0, side * 0.5, (18 - at) * config.segment + i * 0.9)
				* CFrame.Angles(side * (math.pi / 2 - lean), 0, 0)
			slat(
				18,
				root,
				Vector3.new(0, side * reach, 0),
				Vector3.new(0.7, reach, 1.5),
				Vector3.new(0.9, 0.8, 1.7),
				if (i % 2 == 0) == (side > 0) then "back" else "flank"
			)
		end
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
			if i % 3 == 0 then "edge" elseif i % 3 == 1 then "flank" else "back"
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
	add(tail * CFrame.new(0, 0, 0.7 * u), 0.9, 1.1, 1.6, "flank")
	add(tail * CFrame.new(0, 0.2 * u, 2.1 * u), 0.35, 2.8, 1.1, "edge")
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

-- The echo in the projector's light: a 9-stud copy, fourteen parts, circling over the emitter.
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
	add(0, 1, 4, 0.2, 2, 0.8, "edge")
	add(0, -0.7, 4, 0.2, 1.3, 0.8, "edge")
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
