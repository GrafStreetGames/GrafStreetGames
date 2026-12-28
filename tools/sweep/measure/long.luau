--!strict
-- Long views on the baked curved city, exact, with where they are. Usage: lune run tools/sweep/measure/long
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local Views = require("../views")

local models = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	table.insert(models, r.deserializeModel(fs.readFile(`assets/maps/sweep/{name}.rbxm`))[1] :: any)
end
local field = Views.field(models, 32.5)
local function report(name: string, list: { Views.Sight })
	table.sort(list, function(a, b)
		return a.length > b.length
	end)
	local over = 0
	for _, s in list do
		if s.length > 300 then
			over += 1
		end
	end
	print(`{name}: {#list} spots, {over} see over 300, longest {math.round(list[1].length)}`)
	-- One example per 60 stud neighbourhood.
	local seen: { any } = {}
	for _, s in list do
		if s.length <= 300 or #seen >= 40 then
			break
		end
		local ex = s.x + s.length * math.cos(math.rad(s.degrees))
		local ez = s.z + s.length * math.sin(math.rad(s.degrees))
		local known = false
		for _, o in seen do
			if (o[1] - s.x) ^ 2 + (o[2] - s.z) ^ 2 < 3600 and (o[3] - ex) ^ 2 + (o[4] - ez) ^ 2 < 3600 then
				known = true
			end
		end
		if not known then
			table.insert(seen, { s.x, s.z, ex, ez })
			print(
				`  {math.round(s.length)}  {math.round(s.x)},{math.round(s.z)} -> {math.round(ex)},{math.round(
					ez
				)}  ({s.degrees} deg)`
			)
		end
	end
end
report("promenade", Views.sample(field, 104, 163, 16.5, 1))
report("streets", Views.sample(field, 244, 640, 40, 2))
for _, pair in { { 82, 97, 219, -416 }, { 99, 0, 256, -432 }, { -82, -97, -219, 416 } } do
	local d = math.deg(math.atan2(pair[4] - pair[2], pair[3] - pair[1]))
	print(
		`from {pair[1]},{pair[2]} towards {pair[3]},{pair[4]}: {math.round(
			Views.reach(field, pair[1], pair[2], d)
		)}`
	)
end
