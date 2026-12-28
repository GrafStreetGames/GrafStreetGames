--!strict
-- The street zone of the curved city, y 28 to 70: the flush wall, shops, doors, canopies, box rooms, picture signs
-- and blades. One call per flat face; it works from a frame and a spec alone, with no map in it.
--   Street.front(k, frame, spec): number    frame = middle of the face at y 0 (frame.luau), returns parts used
--   Street.head(k, lot, which): number      a slanted end of an arc lot up to y 70, its run wall unmarked
-- Spec is design/cyberpunk-buildings.md, section 7, with two optional overrides added: `canopy` (else by the seed:
-- odd faces) and `mark` (this face carries the company's mark at the hall).
local r = require("@lune/roblox")

local Blade = require("./street/Blade")
local Box = require("./street/Box")
local Canopy = require("./street/Canopy")
local Frame = require("./frame")
local Look = require("./look")
local Picture = require("./street/Picture")
local Wall = require("./street/Wall")

local V, CF = r.Vector3, r.CFrame

export type Keep = { x0: number, x1: number, y0: number, y1: number, kind: string }
export type Spec = {
	group: string,
	width: number,
	seed: number,
	use: string, -- "plaza", "avenue" or "street"
	company: string?,
	floors: boolean?, -- the lot has floors to fight on
	run: boolean?, -- a run wall: no openings of its own
	shell: boolean?, -- false: the wall exists already, only dress it
	keep: { Keep }?,
	canopy: boolean?,
	mark: boolean?,
	-- A low building: nothing stands out of the wall (no blade, box or canopy), and `block` paints the face above
	-- the course as one warm block.
	low: boolean?,
	block: boolean?,
	-- On a low building the company's mark hangs over the hall's door and at most once more: over this face's door.
	niche: boolean?,
	-- For the many closed fronts off the ring, where parts are short: "plain" is the flush wall with its joints and
	-- little else, "quiet" adds a canopy or a blade, "shops" adds windows and a door too.
	lean: string?,
}

-- How deep a canopy stands, by the street it looks on.
local DEEP: { [string]: number } = { plaza = 10, avenue = 7, street = 7 }
local LOBBY_DEEP = 12
local HALL_BEAM = 4.2

local Street = {}

-- What keeps a flush wall from being one plain sheet: upright seams below run height, and above the course long dark
-- slots of glass. Paint only; nothing steps out.
local function panels(c: Wall.Ctx): { Wall.Paint }
	local half = c.width / 2
	local list: { Wall.Paint } = {}
	local function paint(x0, x1, y0, y1, tone: Wall.Colour)
		table.insert(list, { x0 = x0, x1 = x1, y0 = y0, y1 = y1, tone = tone })
	end
	local n = math.max(1, math.floor(c.width / 14))
	for i = 0, n do
		local x = math.clamp(-half + i * c.width / n, -half + 2, half - 2)
		paint(x - 0.5, x + 0.5, Wall.BAND, Wall.RUN_TOP, Wall.colours.coal)
	end
	paint(-half, half, 37.6, 38.1, Wall.colours.coal)
	for _, y in { 51.5, 61, 65.6 } do
		paint(-half + 2, half - 2, y, y + 2.4, Wall.colours.slot)
	end
	return list
end

type Bay = { x: number, kind: number, half: number }

-- Up to three large bays on the free wall below run height: a shutter, the company's mark printed, or a small tube
-- sign in a case behind glass. Everything stays in the wall's plane; the case is a hole with its glass flush.
local function planBays(c: Wall.Ctx, holes: { Wall.Rect }, company: any, low: boolean?): { Bay }
	local list: { Bay } = {}
	for n = 1, 3 do
		local wide = 12
		local x = Wall.room(c, wide, 30, 43, 0.6)
		if not x then
			wide = 9
			x = Wall.room(c, wide, 30, 43, 0.4)
		end
		if not x then
			break
		end
		-- 0 a shutter, 1 the company's mark in tubes in a case, 2 the same smaller in the accent, 3 a vent panel.
		local kind = (c.seed + n) % 4
		if kind == 1 and not company then
			kind = 0
		end
		if low and (kind == 1 or kind == 2) then
			kind = if n % 2 == 0 then 0 else 3
		end
		table.insert(list, { x = x, kind = kind, half = wide / 2 })
		if kind == 1 or kind == 2 then
			table.insert(holes, { x0 = x - 3.5, x1 = x + 3.5, y0 = 36, y1 = 43 })
		end
		Wall.take(c, x - wide / 2, x + wide / 2, Wall.LOW, 44)
	end
	return list
end

local function drawBays(c: Wall.Ctx, bays: { Bay }, company: any, accent: { number })
	local colours = Wall.colours
	for _, bay in bays do
		local x, half = bay.x, bay.half
		local inner = half - 0.6
		-- The dark surround that makes it read as a bay.
		Wall.print(c, x - half, x - inner, Wall.BAND, 44, colours.deep, nil, 0.08)
		Wall.print(c, x + inner, x + half, Wall.BAND, 44, colours.deep, nil, 0.08)
		Wall.print(c, x - half, x + half, 43.4, 44, colours.deep, nil, 0.08)
		if bay.kind == 0 then
			Wall.print(c, x - inner, x + inner, Wall.BAND, 43.4, colours.shutter)
			for y = Wall.BAND + 1.4, 42.5, 1.6 do
				Wall.print(c, x - inner, x + inner, y, y + 0.35, colours.deep, nil, 0.1)
			end
		elseif bay.kind == 3 then
			Wall.print(c, x - inner + 0.8, x + inner - 0.8, 37, 42.4, colours.board)
			for y = 37.6, 41.6, 1.3 do
				Wall.print(c, x - inner + 1.4, x + inner - 1.4, y, y + 0.5, colours.steel, nil, 0.1)
			end
		else
			local h = { x0 = x - 3.5, x1 = x + 3.5, y0 = 36, y1 = 43 }
			Wall.reveal(c, h, 2)
			Wall.box(c, "case back", h.x0, h.x1, h.y0, h.y1, -2.4, -2, colours.board)
			Wall.box(c, "case sill", h.x0, h.x1, h.y0 - 0.4, h.y0, -2.4, -0.1, colours.deep)
			local own = bay.kind == 1 and company
			Picture.mark(
				c,
				if company then company.mark else Look.companies.PALUDE.mark,
				if own then company.tube else accent,
				x,
				if own then 37 else 36.5,
				if own then 5 else 6,
				-1.1
			)
			Wall.glass(c, h)
		end
	end
end

-- The shops of a closed lot: a door 10 x 10 and one or two wide windows.
local function shops(c: Wall.Ctx, holes: { Wall.Rect }, windows: { Wall.Rect }, doors: { Wall.Rect })
	local half = c.width / 2
	if half < 9 then
		return
	end
	local side = if c.seed % 2 == 0 then 1 else -1
	local at = side * (half - 8)
	local door = { x0 = at - 5, x1 = at + 5, y0 = Wall.LOW, y1 = Wall.LOW + 10 }
	table.insert(holes, door)
	table.insert(doors, door)
	-- What is left beside the door.
	local x0, x1 = -half + 3, at - 8
	if side < 0 then
		x0, x1 = at + 8, half - 3
	end
	local n = if x1 - x0 >= 30 then 2 else 1
	local step = (x1 - x0) / n
	local wide = math.min(16, step - 2)
	if wide < 6 then
		return
	end
	for i = 1, n do
		local mid = x0 + (i - 0.5) * step
		local window = { x0 = mid - wide / 2, x1 = mid + wide / 2, y0 = 30.5, y1 = 42 }
		table.insert(holes, window)
		table.insert(windows, window)
	end
end

function Street.front(k: any, frame: any, spec: Spec): number
	local c = Wall.context(k, frame, spec.group, spec.width, spec.seed)
	local half = spec.width / 2
	local holes: { Wall.Rect }, frames: { Wall.Paint } = {}, {}
	local windows: { Wall.Rect }, doors: { Wall.Rect } = {}, {}
	local planned: { Keep } = spec.keep or {}
	local lobby, pad = false, nil :: Keep?

	for _, keep in planned do
		if keep.kind == "lobby" then
			lobby = true
			Wall.take(c, keep.x0, keep.x1, keep.y0, keep.y1)
			continue
		end
		if keep.kind == "pad" then
			pad = keep
			table.insert(holes, keep)
			table.insert(frames, {
				x0 = keep.x0 - 4,
				x1 = keep.x1 + 4,
				y0 = keep.y0,
				y1 = keep.y1 + 4,
				tone = Wall.colours.run,
			})
			Wall.take(c, keep.x0 - 4, keep.x1 + 4, keep.y0, keep.y1 + 4)
		else
			table.insert(holes, keep)
			Wall.take(c, keep.x0 - 0.5, keep.x1 + 0.5, keep.y0 - 0.5, keep.y1 + 0.5)
		end
	end

	local shell = spec.shell ~= false
	local own: { Wall.Rect }, shut: { Wall.Rect } = {}, {}
	if shell and not spec.floors and not spec.run and not pad and (not spec.lean or spec.lean == "shops") then
		shops(c, holes, own, shut)
		for _, h in shut do
			Wall.take(c, h.x0 - 0.5, h.x1 + 0.5, h.y0, h.y1 + 0.5)
		end
		for _, h in own do
			Wall.take(c, h.x0, h.x1, h.y0, h.y1)
		end
	end

	local company = if spec.company then Look.companies[spec.company] else nil
	local accent: { number } = if company then company.tube else { 255, 160, 40 }
	if shell then
		-- A niche over the planned door for the company's mark: depth goes inwards.
		local niche: Wall.Rect? = nil
		for _, keep in planned do
			if
				keep.kind == "door"
				and company
				and spec.use == "plaza"
				and (not spec.low or spec.niche)
				and keep.y0 < Wall.LOW + 1
			then
				local mid = (keep.x0 + keep.x1) / 2
				niche = { x0 = mid - 3, x1 = mid + 3, y0 = keep.y1 + 0.8, y1 = keep.y1 + 6.8 }
				table.insert(holes, niche :: Wall.Rect)
			end
		end
		local bays = if spec.run
				or spec.lean
				or spec.floors == nil and #planned > 0
			then {}
			else planBays(c, holes, company, spec.low)
		local paints = if spec.lean then {} else panels(c)
		if spec.block then
			-- Over the dark slots, so the block reads as one shape.
			table.insert(paints, {
				x0 = -half + 1,
				x1 = half - 1,
				y0 = Wall.COURSE_TOP,
				y1 = Wall.TOP,
				tone = Wall.colours.ochre,
			})
		end
		-- Last, so that the frame round a pad stays calm.
		for _, paint in frames do
			table.insert(paints, paint)
		end
		Wall.shell(c, holes, paints)
		-- Joints as single strips on the wall: large panels for a few parts.
		if spec.lean and #holes == 0 then
			local n = math.max(1, math.floor(c.width / 17))
			for i = 1, n - 1 do
				local x = -c.width / 2 + i * c.width / n
				Wall.print(c, x - 0.5, x + 0.5, Wall.BAND, Wall.RUN_TOP, Wall.colours.coal)
			end
			Wall.print(c, -c.width / 2 + 2, c.width / 2 - 2, 59, 62, Wall.colours.slot)
		end
		drawBays(c, bays, company, accent)
		for _, keep in planned do
			if keep.kind == "window" then
				Wall.glass(c, keep)
			elseif keep.kind == "door" then
				Wall.door(c, keep, false, accent)
			elseif keep.kind == "bridge" then
				Wall.reveal(c, keep, 2.4)
			end
		end
		for i, h in own do
			Wall.glass(c, h)
			Wall.interior(c, h, c.seed + i, true, accent)
			-- A thin tube in the head of the window, inside the glass line.
			Wall.box(
				c,
				"shop tube",
				h.x0 + 0.6,
				h.x1 - 0.6,
				h.y1 - 0.7,
				h.y1 - 0.45,
				-1.2,
				-0.95,
				Wall.colours.line,
				nil,
				accent
			)
		end
		for _, h in shut do
			Wall.door(c, h, true, accent)
		end
		if niche and company then
			Wall.box(c, "niche", niche.x0, niche.x1, niche.y0, niche.y1, -3, -2, Wall.colours.board)
			Picture.mark(c, company.mark, company.tube, (niche.x0 + niche.x1) / 2, niche.y0, 6, -1.4)
		end
	end

	-- A low building has no canopy: nothing stands out of it. Its mark over the door lies flat on the hall's beam,
	-- whose face is this far out of the lot's front.
	if lobby and spec.low then
		if spec.mark and company then
			Picture.mark(c, company.mark, company.tube, 0, 55, 6, HALL_BEAM + 0.3)
		end
		return c.parts
	end

	if lobby then
		-- One flat bay of the hall's canopy. Turned bays cross at their ends: every other one ends a hair lower.
		Canopy.build(c, -half, half, 56, LOBBY_DEEP, (spec.seed % 2) * 0.04, accent)
		if spec.mark and company then
			Picture.mark(c, company.mark, company.tube, 0, 48, 8, LOBBY_DEEP + 0.6)
			Wall.box(
				c,
				"mark hanger",
				-0.3,
				0.3,
				56,
				58,
				LOBBY_DEEP - 0.2,
				LOBBY_DEEP + 0.2,
				Wall.colours.steel
			)
		end
		return c.parts
	end

	-- The streets lie in the towers' shade: a flush line of light under the course washes its wall and road, so
	-- that a figure is seen there. Nothing stands proud of the wall.
	if spec.lean == "plain" then
		return c.parts
	end
	if spec.use ~= "plaza" and spec.lean ~= "quiet" then
		for _, x in if spec.width > 24 then { -spec.width / 4, spec.width / 4 } else { 0 } do
			local wash = Wall.box(
				c,
				"street wash",
				x - 4,
				x + 4,
				45.2,
				45.5,
				-0.2,
				0.06,
				Wall.colours.line,
				nil,
				accent
			)
			c.k.light(wash, { 214, 232, 255 }, 34, 2.4)
		end
	end

	if spec.low then
		return c.parts
	end

	local canopy = if spec.canopy ~= nil then spec.canopy else spec.seed % 2 == 1
	local canopyY = if spec.floors then 56 else 48
	if pad then
		canopyY = math.max(canopyY, pad.y1 + 4)
	end
	if canopy and canopyY + Canopy.THICK <= Wall.TOP then
		local long = math.clamp(spec.width - 2, 14, 34)
		if long <= spec.width then
			local x = if spec.width - long < 2 then 0 else (spec.width - long) / 2 - 1
			Canopy.build(c, x - long / 2, x + long / 2, canopyY, DEEP[spec.use] or 7, nil, accent)
		end
	end

	-- Every face without a canopy carries a blade: they are the colour of the street.
	local blade = not canopy or (not spec.floors and spec.seed % 3 == 0)
	local box = not spec.lean
		and spec.use ~= "plaza"
		and spec.seed % (if spec.use == "avenue" then 4 else 3) == 1
	local picture = not spec.lean and (spec.seed % 2 == 1 or spec.use == "street" and spec.seed % 3 == 2)
	local lowest = if pad then pad.y1 + 4 else 0

	if blade then
		Blade.place(c, math.max(lowest, 50.5), if spec.seed % 4 < 2 then 1 else -1, accent)
	end
	if box then
		local y = math.max(lowest, 56)
		for _, wide in { 20, 17, 14 } do
			if y + Box.HIGH <= Wall.TOP then
				local x = Wall.room(c, wide, y, y + Box.HIGH, 1.5)
				if x then
					Box.build(c, x, wide, y, spec.seed)
					break
				end
			end
		end
	end
	if picture then
		-- Under the canopy of a lot with floors if there is room, else higher up.
		for _, y in if spec.floors then { 48.6, 59.6 } else { 57, 62 } do
			if y >= lowest and y + 7 <= Wall.TOP then
				local x = Wall.room(c, 10, y, y + 7)
				if x then
					Picture.flat(c, x, y, accent)
					break
				end
			end
		end
	end
	return c.parts
end

-- A slanted end of an arc lot: solid wedges in the wall's bands, plain for running.
function Street.head(k: any, lot: any, which: number): number
	local h = if which == 0 then lot.head0 else lot.head1
	if not h then
		return 0
	end
	local i = if which == 0 then 1 else lot.n
	local s = if which == 0 then 1 else -1
	local frame = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step)
	local x = s * Frame.chord(lot.r1, lot.step) / 2
	local out = if h.wide == "out" then 1 else -1
	local ry, rz = V.new(s, 0, 0), V.new(0, 0, out)
	local depth = lot.r1 - lot.r0
	local colours = Wall.colours
	local bands = {
		{ Wall.LOW, Wall.FOOT, colours.coal },
		{ Wall.FOOT, Wall.BAND, colours.run },
		{ Wall.BAND, Wall.RUN_TOP, colours.runHigh },
		{ Wall.RUN_TOP, Wall.COURSE_TOP, colours.deep },
		{ Wall.COURSE_TOP, Wall.TOP, colours.coal },
	}
	for _, band in bands do
		local y0, y1, tone = band[1] :: number, band[2] :: number, band[3] :: Wall.Colour
		-- The slanted face looks between its street and the end: dark if either of those is in the sun.
		tone = Wall.sided(
			s * frame.RightVector.X < -0.3 or (if out > 0 then -1 else 1) * frame.LookVector.X < -0.3,
			tone
		)
		local at =
			CF.fromMatrix(V.new(x + s * h.w / 2, (y0 + y1) / 2, (lot.r0 + lot.r1) / 2), ry:Cross(rz), ry, rz)
		Frame.wedge(k, frame, `{lot.id}/{i}`, "end wall", V.new(y1 - y0, h.w, depth), at, tone.rgb, {
			material = tone.material,
			shine = tone.shine,
		})
	end
	return #bands
end

return Street
