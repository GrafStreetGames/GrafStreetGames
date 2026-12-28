--!strict
-- The closed buildings round the points and behind the bases: a flush front with deep bays to the shoulder, a calm
-- tower above. Nothing inside them.
local r = require("@lune/roblox")

local Facade = require("./Facade")
local Frame = require("../frame")

local CF = r.CFrame

local Masses = {}

local SHOULDER = Facade.SHOULDER

local function straight(k: any, lot: any, seed: number)
	local group = `{lot.id}/1`
	local mid = Frame.at(lot.c, lot.a) * CF.new(0, 0, lot.r0 + lot.l / 2)
	local tone = lot.up.tone
	local w, l = lot.w, lot.l
	Facade.put(k, mid, group)(
		"body",
		-w / 2 + 2,
		28,
		-l / 2 + 2,
		w / 2 - 2,
		SHOULDER,
		l / 2 - 2,
		Facade.TONES[tone].deep
	)
	for i, face in Facade.faces(mid, w, l) do
		-- The side faces fit between the front and the back.
		local wide = if i > 2 then l - 4 else w
		Facade.plinth(k, face[1], group, wide, tone, seed + i)
	end
	Facade.tower(k, group, mid, w, l, SHOULDER, lot.up, seed)
end

-- An arc of pieces: each has a front to both sides; the two ends are closed flat.
local function arc(k: any, lot: any, seed: number)
	local tone = lot.up.tone
	local t = Facade.TONES[tone]
	local r0, r1, n = lot.r0, lot.r1, lot.n
	local top = lot.up.top
	local low = SHOULDER + (top - SHOULDER) * 0.6
	for i = 1, n do
		local angle = lot.a0 + (i - 0.5) * lot.step
		local frame = Frame.at(lot.c, angle)
		local group = `{lot.id}/{i}`
		local put = Facade.put(k, frame, group)
		local w0, w1 = Frame.chord(r0, lot.step), Frame.chord(r1, lot.step)
		local mid = (r0 + r1) / 2
		local first, last = i == 1, i == n
		-- The body in two halves, each no wider than its own front.
		for side, w in { w0, w1 } do
			local z0, z1 = if side == 1 then r0 + 2 else mid, if side == 1 then mid else r1 - 2
			local x0 = if last then -w / 2 + 2 else -w / 2
			local x1 = if first then w / 2 - 2 else w / 2
			put("body", x0, 28, z0, x1, SHOULDER, z1, t.deep)
		end
		Facade.plinth(k, Frame.piece(lot, i, "in", 0), group, w0, tone, seed + i)
		Facade.plinth(k, Frame.piece(lot, i, "out", 0), group, w1, tone, seed + i + 2)
		-- Above the shoulder: the lower step over the whole piece, the top step only in the middle pieces.
		local function tier(z0: number, z1: number, a: number, b: number, wide: number, pitch: number)
			put("core", -wide / 2, a, z0 + 1.5, wide / 2, b - 0.1, z1 - 1.5, t.deep)
			Facade.tier(k, group, {
				{ frame * CF.new(0, 0, z0), wide },
				{ frame * CF.new(0, 0, z1) * CF.Angles(0, math.pi, 0), wide },
			}, a, b, tone, seed + i, pitch)
			put("roof", -wide / 2, b, z0, wide / 2, b + 1.5, z1, t.wall)
		end
		tier(r0, r1, SHOULDER, low, w0, 12)
		if not first and not last then
			tier(r0 + 12, r1 - 12, low + 1.5, top, Frame.chord(r0 + 12, lot.step), 12)
		end
	end
	-- The two ends, in their own frames on the radial lines.
	for side, angle in { lot.a0, lot.a0 + n * lot.step } do
		local x = 0
		local turn = if side == 1 then -math.pi / 2 else math.pi / 2
		local face = Frame.at(lot.c, angle) * CF.new(x, 0, (r0 + r1) / 2) * CF.Angles(0, turn, 0)
		local group = `{lot.id}/{if side == 1 then 1 else n}`
		Facade.plinth(k, face, group, r1 - r0 - 4, tone, seed + side)
		Facade.tier(k, group, { { face, r1 - r0 } }, SHOULDER, low, tone, seed + side, 20)
	end
end

function Masses.build(k: any, lot: any, seed: number)
	if not lot.up then
		return
	end
	if lot.kind == "arc" then
		arc(k, lot, seed)
	else
		straight(k, lot, seed)
	end
end

return Masses
