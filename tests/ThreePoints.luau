-- The open capture points, through the server's real Objectives module with stand-ins for the engine: three of five
-- on the curved city, changing set, and the old city's three as they always were. Usage: lune run tests/ThreePoints.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function load(path: string, extra: { [string]: any }?): any
	local environment: { [string]: any } = { Vector3 = roblox.Vector3, BrickColor = roblox.BrickColor }
	environment.Color3 = roblox.Color3
	for key, value in extra or {} do
		environment[key] = value
	end
	return luau.load(fs.readFile(path), { debugName = path, environment = environment, injectGlobals = true })()
end

local Config = load("src/shared/Config/Match.luau")
local Rules = load("src/shared/MatchRules.luau")

-- A match on that map's layout: the module, what it published and who stands where.
local function match(map: string)
	local layout = load(`src/shared/Config/Maps/{map}.luau`)
	local published: { [string]: any } = {}
	local children: { [string]: { [string]: any } } = {}
	for _, zone in layout.Zones do
		children[zone.name] = {}
	end
	local standing: { [any]: { zone: any, side: string } } = {}
	local players = {
		GetPlayers = function()
			local list = {}
			for player in standing do
				table.insert(list, player)
			end
			return list
		end,
	}
	local modules: { [string]: any } = {
		Match = Config,
		Current = { Match = layout },
		MatchRules = Rules,
		Roster = {
			side = function(player)
				return standing[player].side
			end,
			count = function() end,
		},
		Spawning = {
			isAlive = function()
				return true
			end,
		},
		State = {
			folder = {
				FindFirstChild = function(_, name: string)
					return children[name]
				end,
			},
			write = function(target: any, name: string, value: any)
				target[name] = value
			end,
			set = function(name: string, value: any)
				published[name] = value
			end,
		},
	}
	local shared = {
		Config = { Match = "Match", Maps = { Current = "Current" } },
		MatchRules = "MatchRules",
	}
	local replicated = {
		WaitForChild = function()
			return shared
		end,
	}
	local objectives = load("src/server/Match/Objectives.luau", {
		game = {
			GetService = function(_, name: string)
				return if name == "Players" then players else replicated
			end,
		},
		script = { Parent = { Roster = "Roster", Spawning = "Spawning", State = "State" } },
		require = function(key: string)
			return assert(modules[key], key)
		end,
	})

	local elapsed, live = 0, false
	local api = { published = published, children = children, objectives = objectives }

	function api.stand(zoneName: string, side: string)
		for _, zone in layout.Zones do
			if zone.name == zoneName then
				local root = {
					Position = zone.center + roblox.Vector3.new(0, 3, 0),
					IsA = function()
						return true
					end,
				}
				standing[{
					Character = {
						FindFirstChildOfClass = function()
							return nil
						end,
						FindFirstChild = function()
							return root
						end,
					},
				}] =
					{ zone = zone, side = side }
			end
		end
	end

	function api.leave()
		table.clear(standing)
	end

	-- Live play up to `to` seconds, in the match's own ticks.
	function api.run(to: number)
		live = true
		while elapsed < to - 1e-6 do
			elapsed += Config.Capture.tick
			objectives.turn(elapsed, Config.Live)
			objectives.step(Config.Capture.tick)
		end
	end

	function api.reset()
		elapsed, live = 0, false
		objectives.reset()
	end

	function api.open(): string
		local names = ""
		for _, zone in layout.Zones do
			if children[zone.name].Open then
				names ..= zone.name
			end
		end
		return names
	end

	objectives.reset()
	assert(not live)
	return api
end

local curved = match("SweepMatch")
assert(curved.open() == "ABC", "warm-up shows the first set")
assert(curved.published.NextOpen == "")

-- A, B and D are held or being taken; D is closed, so nothing happens to it.
curved.stand("A", "North")
curved.stand("B", "South")
curved.stand("D", "North")
curved.run(20)
assert(curved.children.A.Owner == "North" and curved.children.B.Owner == "South")
assert(curved.children.D.Owner == "" and curved.children.D.Progress == 0, "a closed point cannot be captured")

curved.run(295)
assert(curved.published.NextOpen == "D B E" and curved.published.NextIn == 5, "the next set is announced")
curved.leave()
curved.stand("C", "North")
curved.run(299)
assert(curved.children.C.Progress > 0 and curved.children.C.Owner == "", "a capture in progress")

curved.run(300.5)
assert(curved.open() == "BDE" and curved.published.NextOpen == "")
assert(curved.children.B.Owner == "South", "B keeps its owner")
for _, name in { "A", "C" } do
	local child = curved.children[name]
	assert(child.Owner == "" and child.Progress == 0, `{name} lost its owner and progress`)
end
local owners = curved.objectives.owners()
assert(table.concat(owners, ",") == ",South,,,", "closed points give no score")

curved.run(600.5)
assert(
	curved.open() == "ABC" and curved.children.A.Owner == "",
	"back to the first set, closed points start over"
)
assert(curved.children.B.Owner == "South")
curved.run(900)
assert(curved.open() == "ABC", "the last tick does not change the set")

curved.reset()
assert(curved.open() == "ABC" and curved.children.B.Owner == "" and curved.published.NextOpen == "")

local old = match("CityMatch")
assert(old.open() == "ABC")
old.stand("A", "North")
old.stand("C", "South")
old.run(900)
assert(old.open() == "ABC" and old.published.NextOpen == "", "the old city has no change of points")
assert(old.children.A.Owner == "North" and old.children.C.Owner == "South")

print("Three points: all passed.")
