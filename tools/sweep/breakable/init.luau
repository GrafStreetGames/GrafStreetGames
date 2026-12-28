--!strict
-- The breakable fronts and floors of the pieces in plan.luau: one structure per flat piece of the arc, a dark frame
-- that stands (posts 4 deep, floor edges) with fields 2 thick between. Format: docs/ARCHITECTURE.md (destruction).
--
-- A structure's space is its piece's "in" frame (frame.luau) at y 0: z goes from the plaza front to the street
-- front, 76 further on. On a face, `d` is the depth behind that front. Every solid block is on half studs.
local r = require("@lune/roblox")

local Frame = require("./frame")
local Kit = require("../city/kit")
local Look = require("./look")
local Picture = require("./street/Picture")
local Plan = require("./breakable/plan")
local Wall = require("./street/Wall")

local V, CF = r.Vector3, r.CFrame

local Breakable = {}

local DEPTH = 76
local THICK = 2 -- a field; a rocket goes through it every time
local POST, POST_DEEP = 1.5, 4
local LOW = 28
-- Each floor's field: from, to. Between and above them run the floor edges of the frame.
local STOREYS = { { LOW, 40.5 }, { 42, 54.5 }, { 56, 68.5 } }
local TOP = 70
local STAGE = 1

local LAMP = { 255, 214, 160 }
local FLOOR = { 150, 146, 138 }
local DESK = { 92, 66, 48 }
local GLASS = { 150, 180, 190 }

type Tone = Wall.Colour
type Put = (
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	tone: Tone,
	mat: string,
	detail: boolean?
) -> any

local function tone(rgb: { number }, material: string, clear: number?): Tone
	return { rgb = rgb, material = material, shine = 0, clear = clear }
end

local function half(n: number): number
	return math.round(n * 2) / 2
end

-- One structure and the put function of each of its pieces.
local function structure(k: any, id: string, frame: any)
	local model = k.I.new("Model")
	model.Name = "break " .. (id:gsub("/", "."))
	model:AddTag("MapStructure")
	model:SetAttribute("StructureId", id)
	model:SetAttribute("Origin", frame * CF.new(0, LOW, 0))
	model:SetAttribute("Kind", "building")
	model:SetAttribute("ContactSupport", true)
	model:SetAttribute("CutUnit", 2)
	model:SetAttribute("Stage", STAGE)
	model.Parent = k.unit

	return function(pieceId: string, role: string, storey: number, restsOn: string?): Put
		local piece = k.I.new("Model")
		piece.Name = pieceId
		piece:SetAttribute("PieceId", pieceId)
		piece:SetAttribute("Role", role)
		piece:SetAttribute("Storey", storey)
		if restsOn then
			assert(#restsOn <= 50, "RestsOn is too long")
			piece:SetAttribute("RestsOn", restsOn)
		end
		piece.Parent = model
		return function(name, x0, y0, z0, x1, y1, z1, look, mat, detail)
			if not detail then
				for _, v in { x0, y0, z0, x1, y1, z1 } do
					assert(v == half(v), `{id}/{pieceId} {name}: {v} is off the half stud grid`)
				end
			end
			local size = { math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0) }
			local at = frame * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
			local clear = look.clear or 0
			local part = k.part("breakable", name, size, at, look.rgb, {
				material = look.material,
				clear = clear,
				solid = clear < 1 and not (detail and look.material == "Neon"),
				shadow = clear == 0 and look.material ~= "Neon",
			})
			part.Parent = piece
			part:SetAttribute("Mat", mat)
			if detail then
				part:SetAttribute("Detail", true)
			end
			return part
		end
	end
end

local function piece(k: any, lot: any, i: number)
	local s = if i == 1 then 1 elseif i == lot.n then -1 else 0 -- towards the slanted end
	local frame = Frame.piece(lot, i, "in", 0)
	local new = structure(k, `{lot.id}/{i}`, frame)
	local w0 = Frame.chord(lot.r0, lot.step) / 2
	local w1 = Frame.chord(lot.r1, lot.step) / 2
	local f = new("f", "foundation", 0)
	local static = Frame.put(k, frame, "breakable static")

	local deep = tone({ 40, 44, 54 }, "SmoothPlastic")
	local hidden = tone({ 40, 44, 54 }, "SmoothPlastic", 1)
	local glass = tone(GLASS, "Glass", 0.75)
	local neon = tone(LAMP, "Neon")

	for _, side in assert(Plan.faces(lot.id, i)) do
		local into = if side == "in" then 1 else -1
		local function z(d: number): number
			return if side == "in" then d else DEPTH - d
		end
		local lit = Wall.lit(Frame.piece(lot, i, side, 0))
		local colours = Wall.colours
		-- The face's full width, the slanted end included.
		local lo, hi = -w1, w1
		if side == "in" then
			lo, hi = -w0, w0
			if s > 0 then
				hi = w1
			elseif s < 0 then
				lo = -w1
			end
		end
		-- Fields lie between a and b; posts stand just outside them.
		local reach = math.floor((if side == "in" then w0 else w1) - POST)
		local a, b = -reach, reach
		if side == "in" then
			a, b = -math.floor(w0 * 2) / 2 + POST, math.floor(w0 * 2) / 2 - POST
		else
			a, b = -math.floor(w1 * 2) / 2 + POST, math.floor(w1 * 2) / 2 - POST
		end
		-- 4 studs round the portal pad of piece 3 stay whole.
		if i == 2 and side == "out" then
			a = -13.5
		end

		-- A low building has one warm block above the course on each street, as the street kit paints it
		-- (tools/sweep/cyber.luau, `block`).
		local warm = not lot.up and i == (if side == lot.lobby then lot.n else 2)

		-- A field's blocks, cut where the colour behind a figure changes.
		-- How far the field being built stands behind the frame's face.
		local back = 0
		local function wall(put: any, name: string, x0: number, x1: number, y0: number, y1: number)
			if x1 - x0 < 0.01 or y1 - y0 < 0.01 then
				return
			end
			local y = y0
			local high = if warm then colours.ochre else colours.coal
			for _, band in
				{
					{ 35.5, colours.run },
					{ 46, colours.runHigh },
					{ if warm then 48 else 46, colours.coal },
					{ TOP, high },
				}
			do
				local top = math.min(y1, band[1] :: number)
				if top > y then
					put(
						name,
						x0,
						y,
						z(back),
						x1,
						top,
						z(back + THICK),
						Wall.sided(lit, band[2] :: Tone),
						"concrete"
					)
					y = top
				end
			end
		end
		-- A wall with one opening.
		local function around(
			put: any,
			name: string,
			x0: number,
			x1: number,
			y0: number,
			y1: number,
			o0: number,
			o1: number,
			p0: number,
			p1: number
		)
			wall(put, name, x0, o0, y0, y1)
			wall(put, name, o1, x1, y0, y1)
			wall(put, name, o0, o1, y0, p0)
			wall(put, name, o0, o1, p1, y1)
		end
		-- Plain wall outside the frame: the uneven margins and the slanted end.
		local function margin(x0: number, x1: number)
			if x1 - x0 < 0.1 then
				return
			end
			local y = LOW
			for _, band in { { 35.5, colours.run }, { 46, colours.runHigh }, { TOP, colours.coal } } do
				local look = Wall.sided(lit, band[2] :: Tone)
				static("wall", x0, y, z(0), x1, band[1], z(THICK), look.rgb, { material = look.material })
				y = band[1] :: number
			end
		end
		-- The company's signs on the plaza front, on what never breaks: the tall blade on the post at the hall's
		-- corner and the mark flat over the door. A low building has no blade, and one mark (street kit, `low`).
		if side == "in" and s ~= 0 then
			local company = Look.companies[Look.lots[lot.id].company :: string]
			local c = Wall.context(k, frame, "breakable static", hi - lo, i)
			if lot.up then
				Picture.blade(c, -s * (-a * 1 + POST / 2), 50.5, 19.5, 5, company.tube)
			end
			if lot.up or i == 1 then
				Picture.mark(c, company.mark, company.tube, -3 * s, 38.1, 3.9, 0.1)
			end
		end
		margin(lo, a - POST)
		margin(b + POST, hi)
		-- The static floors behind a front begin where the frame's floor edge ends, 4 deep; beside the posts there is
		-- no edge, so fill the slot.
		for _, y in { 42, 56, TOP } do
			for _, x in { { lo, a - POST }, { b + POST, hi } } do
				if x[2] - x[1] >= 0.5 then
					local under = if y == TOP then y - 1 else y - 1.5
					static("floor", x[1], under, z(THICK), x[2], y, z(POST_DEEP), FLOOR)
				end
			end
		end
		f("post", a - POST, LOW - 1, z(0), a, TOP, z(POST_DEEP), deep, "concrete")
		f("post", b, LOW - 1, z(0), b + POST, TOP, z(POST_DEEP), deep, "concrete")
		for n, storey in STOREYS do
			local above = if n == 3 then TOP else STOREYS[n + 1][1]
			f("floor edge", a, storey[2], z(0), b, above, z(POST_DEEP), deep, "concrete")
		end

		-- The door of an end room: on the plaza it is part of the closed ground floor, on the street between fields.
		local door = if s ~= 0 then (if side == "in" then -3 * s else -s) else nil
		local closed = side == "in"
		if not closed then
			f("strip", a, LOW - 1, z(0), b, LOW, z(THICK), hidden, "concrete")
		end
		if door then
			local d0, d1 = door - 5, door + 5
			local head = if closed then static else nil
			if head then
				for _, x in { { a, d0 }, { d1, b } } do
					for _, band in { { LOW, 35.5, colours.run }, { 35.5, STOREYS[1][2], colours.runHigh } } do
						local look = Wall.sided(lit, band[3] :: Tone)
						head("wall", x[1], band[1], z(0), x[2], band[2], z(THICK), look.rgb, {
							material = look.material,
						})
					end
				end
				head(
					"wall",
					d0,
					38,
					z(0),
					d1,
					STOREYS[1][2],
					z(THICK),
					deep.rgb,
					{ material = deep.material }
				)
			else
				f("door head", d0, 38, z(0), d1, STOREYS[1][2], z(THICK), deep, "concrete")
			end
			local lintel =
				f("door light", d0 + 0.6, 37.6, z(0.4), d1 - 0.6, 38, z(0.9), neon, "cladding", true)
			k.light(lintel, LAMP, 20, 1.2)
		end

		-- The fields.
		for n, storey in STOREYS do
			local y0, y1 = storey[1], storey[2]
			-- Above run height the whole field sits back, so that posts and floor edges stand out as a grid.
			back = if n == 3 then 1.5 else 0
			if n == 1 and closed then
				continue
			end
			-- Column edges.
			local columns: { { number } }
			if n == 1 and door then
				columns = { { a, door - 5 }, { door + 5, b } }
			elseif side == "in" then
				columns = if n == 2 then { { a, 0 }, { 0, b } } else { { a, b } }
			else
				local third = half((b - a) / 3)
				columns = { { a, a + third }, { a + third, b - third }, { b - third, b } }
			end
			for c, column in columns do
				local x0, x1 = column[1], column[2]
				-- An infill block stands into this stretch of R1's street wall (tools/sweep/avenue/infill.luau).
				if n == 1 and side == "out" and s < 0 and c == 2 then
					local blocked = Wall.sided(lit, colours.run)
					static(
						"wall",
						x0,
						y0,
						z(0),
						x1,
						y1,
						z(THICK),
						blocked.rgb,
						{ material = blocked.material }
					)
					continue
				end
				local put = new(`{side}{n}{c}`, "wall", n, "f")
				local mid = half((x0 + x1) / 2)
				-- One deep bay a piece (the whole field stays 4 thick, so a rocket still opens a doorway), on the third floor: on the plaza front, or piece 2's street front.
				local bay = n == 3 and (side == "in" or (s == 0 and c == 2))
				if bay then
					local wide = math.floor(math.min(12, x1 - x0 - 1))
					local o0 = mid - wide / 2
					local o1 = mid + wide / 2
					local p0, p1 = 58, 66
					around(put, "wall", x0, x1, y0, y1, o0, o1, p0, p1)
					put("reveal", o0 - 0.5, p0, z(back + THICK), o0, p1, z(back + 3), deep, "concrete")
					put("reveal", o1, p0, z(back + THICK), o1 + 0.5, p1, z(back + 3), deep, "concrete")
					put("reveal", o0, p1, z(back + THICK), o1, p1 + 0.5, z(back + 3), deep, "concrete")
					put("reveal", o0, p0 - 0.5, z(back + THICK), o1, p0, z(back + 3), deep, "concrete")
					put(
						"bay back",
						o0 - 0.5,
						p0 - 0.5,
						z(back + 3),
						o1 + 0.5,
						p1 + 0.5,
						z(back + 4),
						tone(colours.fieldShade.rgb, "SmoothPlastic"),
						"concrete"
					)
					local lamp = put(
						"bay lamp",
						mid - 2,
						p1 - 0.5,
						z(back + 2),
						mid + 2,
						p1,
						z(back + 3),
						neon,
						"cladding",
						true
					)
					k.light(lamp, LAMP, 16, 1.4)
				elseif (n == 2 and (side == "in" or c == 2)) or (n == 3 and c == 2) then
					local wide = if side == "in" then 8 else 7
					local o0, o1 = mid - wide / 2, mid + wide / 2
					-- Set back from y 46 up, where the wall run ends: dark sides 1.5 deep, the glass behind them.
					local p0 = if n == 2 then 46 else 59
					local p1 = p0 + 7
					around(put, "wall", x0, x1, y0, y1, o0, o1, p0, p1)
					local near, far = z(back + THICK), z(back + 3.5)
					put("reveal", o0 - 0.5, p0, near, o0, p1, far, deep, "concrete")
					put("reveal", o1, p0, near, o1 + 0.5, p1, far, deep, "concrete")
					put("reveal", o0, p1, near, o1, p1 + 0.5, far, deep, "concrete")
					put("reveal", o0, p0 - 0.5, near, o1, p0, far, deep, "concrete")
					put("glass", o0 - 0.5, p0, far, o1 + 0.5, p1, z(back + 4), glass, "glass")
				else
					wall(put, "wall", x0, x1, y0, y1)
				end
			end
		end
	end

	if not Plan.floors(lot.id, i) then
		return
	end
	-- The upper floors between the frame's two long joists, in five bays, with the desks and lamps on and under them.
	local x0, x1 = math.min(-5 * s, 8 * s), math.max(-5 * s, 8 * s)
	local cuts = { 4, 17.5, 31, 45, 58.5, 72 }
	local floorTone = tone(FLOOR, "Concrete")
	for n, y in { 42, 56 } do
		local under = y - 1.5
		for _, x in { x0, x1 - 1 } do
			f("joist", x, under - 1, 3, x + 1, under, 73, deep, "concrete")
		end
		for c = 1, 5 do
			local put = new(`b{n + 1}{c}`, "slab", n + 1, "f")
			put("floor", x0, under, cuts[c], x1, y, cuts[c + 1], floorTone, "concrete")
			if c == 3 then
				-- The lamp of the room below hangs under the bay.
				local lamp = put("lamp", -4, under - 0.25, 34, 4, under, 40, neon, "cladding", true)
				k.light(lamp, LAMP, 34, 1.1)
			end
		end
		local from = 20 + (n + 1) * 6
		local desk = new(`d{n + 1}`, "prop", n + 1, `b{n + 1}3`)
		desk(
			"desk",
			math.min(-4 * s, 6 * s),
			y,
			from,
			math.max(-4 * s, 6 * s),
			y + 3.5,
			from + 3,
			tone(DESK, "Concrete"),
			"wood"
		)
	end
end

-- Adds the breakable pieces of team `own` to its model. After Cyber.join: the colours here are final.
function Breakable.join(model: any, layout: any, own: string)
	local k: any = nil
	for _, lot in layout.lots(own) do
		if lot.kind ~= "arc" then
			continue
		end
		for i = 1, lot.n do
			if Plan.faces(lot.id, i) then
				k = k or Kit.new(`{model.Name}_breakable`, model)
				piece(k, lot, i)
			end
		end
	end
end

return Breakable
