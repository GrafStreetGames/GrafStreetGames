--!strict
-- Connected railings and stairs for the city kit: a thin layer over tools/look/rails.luau (one kit for every rail:
-- posts, hand rail and two lower bars from point to point, one post on every corner and end, an invisible sheet
-- that stops players while shots pass between the bars).
--   local Rails = require("../../parts/Rails")
--   Rails.line(k, { { x, y, z }, ... })            a rail through points on the walking surface
--   Rails.around(k, x0, z0, x1, z1, y, "nsw")      along the edges of a floor (n = low z, s = high z, w = low x, e)
--   Rails.stair(k, flight)                         treads, stringers and both rails of a flight
local Look = require("../../look/rails")

export type Point = Look.Point
export type Options = Look.RunOptions
export type Flight = Look.Flight

local Rails = {}

Rails.high = Look.high
Rails.edge = Look.edge -- distance of a rail from the edge of the slab it stands on

local function adapter(k: any): any
	return k.look("Rails")
end

function Rails.line(k: any, points: { Point }, options: Options?)
	Look.run(adapter(k), points, options)
end

-- One line round the chosen edges of a rectangular floor, which shares its corner posts. `sides` defaults to "news".
function Rails.around(k: any, x0: number, z0: number, x1: number, z1: number, y: number, sides: string?)
	local e = Look.edge
	local a: Point, b: Point = { x0 + e, y, z0 + e }, { x1 - e, y, z0 + e }
	local c: Point, d: Point = { x1 - e, y, z1 - e }, { x0 + e, y, z1 - e }
	local edges = { { "n", a, b }, { "e", b, c }, { "s", c, d }, { "w", d, a } }
	local wanted = sides or "nesw"
	local function has(index: number): boolean
		return string.find(wanted, edges[(index - 1) % 4 + 1][1] :: string, 1, true) ~= nil
	end
	-- Start after a missing side, so that neighbouring sides become one line.
	local first = 1
	for index = 1, 4 do
		if not has(index - 1) then
			first = index
			break
		end
	end
	local line: { Point } = {}
	local closed = has(1) and has(2) and has(3) and has(4)
	for offset = 0, 3 do
		local index = (first + offset - 1) % 4 + 1
		if has(index) then
			if #line == 0 then
				table.insert(line, edges[index][2] :: Point)
			end
			table.insert(line, edges[index][3] :: Point)
		end
		if #line > 0 and (not has(index) or offset == 3) then
			if closed then
				Look.run(adapter(k), line, { to = "joined" })
			else
				Look.run(adapter(k), line)
			end
			line = {}
		end
	end
end

function Rails.stair(k: any, flight: Flight)
	local into = adapter(k)
	Look.flight(into, flight)
	for _, side in { -1, 1 } do
		local foot, head = Look.beside(flight, side)
		Look.run(into, { foot, head })
	end
end

return Rails
