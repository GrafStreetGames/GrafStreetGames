--!strict
-- The lanes of the delivery drones (src/client/CityMotion/Drones): closed loops above head height over the streets,
-- taken only where the finished map leaves them clear. Under City/Motion/Drones, one Configuration for each, with the
-- corners P1.. and how many fly on it.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Site = require("./Site")

return function(k: Kit.Kit, site: Site.Site)
	local V = k.V
	local UP = Layout.UP

	local function ring(x: number, z: number, r: number, corners: number): { any }
		local list = {}
		for i = 0, corners - 1 do
			local a = i / corners * 2 * math.pi
			table.insert(list, V.new(x + r * math.cos(a), 0, z + r * math.sin(a)))
		end
		return list
	end
	local function box(x0: number, z0: number, x1: number, z1: number): { any }
		return { V.new(x0, 0, z0), V.new(x1, 0, z0), V.new(x1, 0, z1), V.new(x0, 0, z1) }
	end

	local function clear(points: { any }, y: number): boolean
		for i, a in points do
			local b = points[i % #points + 1]
			local long = (b - a).Magnitude
			for d = 0, long, 3 do
				local p = a:Lerp(b, d / long)
				-- Under the shuttles' lowest part, which hangs at 55.6.
				if site.hits(p.X, p.Z, y - 1.6, y + 1.6, 2.6) then
					return false
				end
			end
		end
		return true
	end

	local folder = k.I.new("Folder")
	folder.Name = "Drones"
	folder.Parent = k.unit
	local found, missing = 0, {}
	-- Each wish has a few shapes; the first that is clear at some height is taken.
	local wishes: { { name: string, drones: number, shapes: { { any } } } } = {}
	local function wish(name: string, drones: number, shapes: { { any } })
		table.insert(wishes, { name = name, drones = drones, shapes = shapes })
	end
	local round, outer = {}, {}
	for _, r in { 96, 92, 100, 88, 104, 80 } do
		table.insert(round, ring(0, 0, r, 24))
	end
	for _, r in { 140, 146, 134, 152, 122, 160 } do
		table.insert(outer, ring(0, 0, r, 28))
	end
	wish("promenade", 5, round)
	wish("terraces", 4, outer)
	for _, s in { -1, 1 } do
		local courts, streets, ends = {}, {}, {}
		for _, r in { 40, 34, 46, 28, 52, 60 } do
			table.insert(courts, ring(384 * s, 0, r, 14))
		end
		wish(`court {s}`, 2, courts)
		for _, x in { 240, 232, 248, 224, 256, 216 } do
			for _, long in { 190, 120, 80 } do
				table.insert(streets, box(x * s - 5, -long, x * s + 5, long))
			end
		end
		wish(`side street {s}`, 3, streets)
		for _, x in { 0, -20, 20, -40, 40 } do
			for _, far in { 330, 300, 270, 240 } do
				table.insert(ends, box(x - 9, s * 140, x + 9, s * far))
			end
		end
		wish(`end street {s}`, 2, ends)
	end

	for _, w in wishes do
		local done = false
		for _, points in w.shapes do
			for _, high in { 17, 20, 14, 23, 26 } do
				if clear(points, UP + high) then
					local record = k.I.new("Configuration")
					record.Name = w.name
					for i, p in points do
						record:SetAttribute("P" .. i, V.new(p.X, UP + high, p.Z))
					end
					record:SetAttribute("Drones", w.drones)
					record.Parent = folder
					found += 1
					done = true
					break
				end
			end
			if done then
				break
			end
		end
		if not done then
			table.insert(missing, w.name)
		end
	end
	print(
		`  drone lanes: {found} clear`
			.. (if #missing > 0 then `, none for {table.concat(missing, ", ")}` else "")
	)
end
