--!strict
-- Locked and anchored parts, motion that is written correctly and never strobes, no violet light, decoration that lets
-- shots pass, and moving groups that cannot touch a player.
local Config = require("../../../src/shared/Config/CityMotion")
local Path = require("../../../src/client/Ambient/Path")
local Rules = require("../../../src/client/CityMotion/Rules")
local Shuttles = require("../../../src/shared/Config/Shuttles")
local Space = require("./Space")
local Timetable = require("../../../src/shared/ShuttleTimetable")
local Walking = require("../../../src/shared/Config/CityWalkers")

export type Result = { name: string, ok: boolean, detail: string }

local function hue(colour: any): (number, number)
	local r, g, b = colour.R, colour.G, colour.B
	local high, low = math.max(r, g, b), math.min(r, g, b)
	local d = high - low
	if d < 1e-4 then
		return 0, 0
	end
	local h = if high == r then ((g - b) / d) % 6 elseif high == g then (b - r) / d + 2 else (r - g) / d + 4
	return h * 60, d / high
end

return function(model: any, parts: { Space.Part }): { Result }
	local results: { Result } = {}
	local loose, violet = 0, {}
	local function look(colour: any, name: string)
		local angle, strength = hue(colour)
		if angle > 245 and angle < 310 and strength > 0.15 then
			table.insert(violet, name)
		end
	end
	for _, part in parts do
		local item = part.item
		if not item.Anchored or not item.Locked then
			loose += 1
		end
		if item.Material.Name == "Neon" then
			look(item.Color, part.name)
		end
	end
	table.insert(results, { name = "locked and anchored", ok = loose == 0, detail = `{loose} parts are not` })

	local groups, moving, faults = 0, 0, {}
	for _, item in model:GetDescendants() do
		if item:IsA("Light") then
			look(item.Color, "light")
		end
		if not item:HasTag(Config.tag) then
			continue
		end
		groups += 1
		local kinds = string.split(item:GetAttribute("Motion") or "", ",")
		for _, kind in kinds do
			if not Config.kinds[kind] then
				table.insert(faults, `{item.Name}: {kind}?`)
			end
		end
		if typeof(item:GetAttribute("Pivot")) == "nil" then
			table.insert(faults, `{item.Name}: no pivot`)
		end
		local carried = item:GetDescendants()
		table.insert(carried, item)
		local held = 0
		for _, part in carried do
			if part:IsA("BasePart") then
				held += 1
				if part.CanCollide or part.CanTouch or part.CanQuery then
					table.insert(faults, `{item.Name}: {part.Name} is solid`)
					break
				end
			end
		end
		moving += held
		if held == 0 then
			table.insert(faults, `{item.Name}: empty`)
		elseif held > Config.partsPerFrame then
			table.insert(faults, `{item.Name}: {held} parts in one group`)
		end
	end
	table.insert(results, {
		name = "motion",
		ok = #faults == 0 and groups > 0,
		detail = `{groups} groups with {moving} parts; {if #faults > 0
			then table.concat(faults, "; ")
			else "all valid"}`,
	})
	table.insert(results, {
		name = "no violet light",
		ok = #violet == 0,
		detail = if #violet == 0 then "hue 245 to 310 is free for portals" else table.concat(violet, ", "),
	})

	-- People may be walked through and shot through.
	local people, solid = 0, {}
	for _, item in model:GetDescendants() do
		if item:HasTag(Walking.tag) then
			people += 1
			for _, part in item:GetDescendants() do
				if part:IsA("BasePart") and (part.CanCollide or part.CanQuery or part.CanTouch) then
					table.insert(solid, part.Name)
					break
				end
			end
		end
	end
	table.insert(results, {
		name = "people",
		ok = #solid == 0 and people > 0,
		detail = `{people} of them, {#solid} solid`,
	})

	-- The shuttles: where the bake put them is where the timetable starts, they stop at their stops, never jump, and
	-- the two halves of the fleet are each other turned half round.
	local late = {}
	for name, entry in Shuttles.fleet do
		local route = Shuttles.routes[entry.route] :: any
		local period, docks, was = Timetable.period(route), 0, Timetable.pose(route, entry.mirror, 0)
		local twin = Timetable.pose(route, not entry.mirror, 17)
		local own = Timetable.pose(route, entry.mirror, 17)
		if math.abs(own.x + twin.x) + math.abs(own.z + twin.z) > 0.01 then
			table.insert(late, `{name} is not mirrored`)
		end
		for tick = 1, math.ceil(period * 60) do
			local now = Timetable.pose(route, entry.mirror, tick / 60)
			local moved = math.sqrt((now.x - was.x) ^ 2 + (now.z - was.z) ^ 2)
			if moved > (route.cruise + 1) / 60 then
				table.insert(late, `{name} jumps at {tick / 60}`)
				break
			end
			if now.docked and not was.docked then
				docks += 1
			end
			was = now
		end
		if docks < #route.stops - 1 then
			table.insert(late, `{name} stops {docks} times, not {#route.stops}`)
		end
	end
	table.insert(results, {
		name = "shuttle timetable",
		ok = #late == 0,
		detail = if #late == 0
			then string.format(
				"loop %.1f s, cross %.1f s, smooth and mirrored",
				Timetable.period(Shuttles.routes.loop :: any),
				Timetable.period(Shuttles.routes.cross :: any)
			)
			else table.concat(late, "; "),
	})

	-- The clockwork itself: no strobe, no jumps.
	local wrong = {}
	for _, quiet in { 2, 7, 15 } do
		local changes, last = {}, 1
		for tick = 0, 600 * 60 do
			local level = Rules.flicker(tick / 60, quiet, 0)
			if level < last then
				table.insert(changes, tick / 60)
			end
			last = level
		end
		for index = 4, #changes do
			if changes[index] - changes[index - 3] < 1 then
				table.insert(wrong, `flicker with quiet {quiet} flashes over 3 times a second`)
				break
			end
		end
	end
	local function steady(name: string, most: number, at: (number) -> number)
		for tick = 1, 200 * 60 do
			local jump = math.abs(at(tick / 60) - at((tick - 1) / 60))
			if jump > most then
				table.insert(wrong, string.format("%s jumps by %.3f at %.2f s", name, jump, tick / 60))
				return
			end
		end
	end
	steady("sway", 0.05, function(t)
		return Rules.sway(t, 5)
	end)
	steady("lift", 0.01, function(t)
		return Rules.lift(t, 9, 4)
	end)
	steady("spin", 0.02, function(t)
		return math.sin(Rules.spin(t, 24, 30))
	end)
	for name, cycle in Config.cycles do
		for state = 1, #cycle do
			steady(`state {state} of {name}`, 0.03, function(t)
				return Rules.stage(t, cycle, { [state] = true }, Config.stageFade)
			end)
		end
	end
	for name, lane in Config.paths do
		local path = Path.new(lane.points, lane.corner)
		for at = 1, math.floor(path.length) - 1 do
			local x0, z0 = Path.at(path, at - 1)
			local x1, z1 = Path.at(path, at)
			if math.abs(x1 - x0) + math.abs(z1 - z0) > 1.6 then
				table.insert(wrong, `path {name} jumps at {at}`)
				break
			end
		end
	end
	table.insert(results, {
		name = "motion mathematics",
		ok = #wrong == 0,
		detail = if #wrong == 0 then "smooth, at most three flashes a second" else table.concat(wrong, "; "),
	})
	return results
end
