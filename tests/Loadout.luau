-- Runs the server remote and the server side of Combat/Loadout against stand-in
-- instances. It does not replace a playtest. Usage: lune run tests/Loadout
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function instance(children: { [string]: any }?)
	local values: { [string]: any } = {}
	local object: any = children or {}
	object.values = values
	function object:GetAttribute(key: string)
		return values[key]
	end
	function object:SetAttribute(key: string, value: any)
		values[key] = value
	end
	function object:FindFirstChild(name: string)
		return object[name]
	end
	return object
end

local remote: any = {}
function remote:Connect(callback)
	remote.send = callback
end
local removing: any = { Connect = function() end }
local clock = 0

local modules: { [string]: any } = {}
local function load(path: string): any
	local shared =
		{ Config = { Combat = "Combat", Loadout = "Loadout" }, LoadoutInfo = "Info", PortalState = "Portal" }
	local services: { [string]: any } = {
		ReplicatedStorage = { Shared = shared },
		RunService = {
			IsServer = function()
				return true
			end,
		},
		Players = { PlayerRemoving = removing },
	}
	local environment = {
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		os = {
			clock = function()
				return clock
			end,
		},
		typeof = function(value: any)
			return if type(value) == "userdata" then "Vector3" else type(value)
		end,
		game = {
			GetService = function(_, name: string)
				return services[name]
			end,
		},
		script = { Parent = { WeaponState = "WeaponState" } },
		require = function(key: string)
			return assert(modules[key], key)
		end,
		Instance = {
			new = function()
				return { OnServerEvent = remote }
			end,
		},
	}
	return luau.load(fs.readFile(path), { debugName = path, environment = environment, injectGlobals = true })()
end

local weapons = {}
for index, name in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon" } do
	weapons[index] = load(`src/shared/Config/Weapons/{name}.luau`)
end
modules.Combat = { Weapons = weapons }
modules.Loadout = load("src/shared/Config/Loadout.luau")
modules.Info = load("src/shared/LoadoutInfo.luau")
modules.Portal = function(root)
	return root
end
modules.WeaponState = load("src/simulation/Combat/WeaponState.luau")

-- The remote: every bad request leaves the player unchanged.
load("src/server/Loadout.server.luau")
local player = instance()
local function send(...)
	clock += 2
	remote.send(player, ...)
end
send("Zip", "Beacon", "Burst")
assert(player.values.LoadoutNextPrimary == "Zip", "a good request is taken")
local bad: { { any } } = {
	{},
	{ "Relay" },
	{ "Relay", "Beacon" },
	{ "Relay", "Beacon", "Burst", "" },
	{ 1, "Beacon", "Burst" },
	{ "Relay", true, "" },
	{ { "Relay" }, "Beacon", "Burst" },
	{ "Beacon", "Beacon", "Burst" },
	{ "Relay", "Zip", "" },
	{ "Rocket", "Beacon", "Burst" },
	{ "relay", "Beacon", "Burst" },
	{ string.rep("R", 100000), "Beacon", "Burst" },
	{ "Relay", "Beacon", "Rocket" },
	{ "Relay", "Beacon", "" },
}
for index, request in bad do
	send(table.unpack(request))
	assert(player.values.LoadoutNextPrimary == "Zip", `bad request {index} changed something`)
end
clock += 2
for call = 1, 100 do
	remote.send(player, if call <= 4 then "Vesper" else "Cadence", "Beacon", "Burst")
end
assert(player.values.LoadoutNextPrimary == "Vesper", "only four calls a second count")
clock += 2
for _ = 1, 4 do
	remote.send(player, 1)
end
remote.send(player, "Relay", "Beacon", "Burst")
assert(player.values.LoadoutNextPrimary == "Vesper", "malformed calls count toward the rate")

-- The simulation side: spawn, free swap, latch, next life.
local Loadout = load("src/simulation/Combat/Loadout.luau")
local function spawn()
	local character, humanoid = instance(), instance()
	local root = instance()
	root.Position = roblox.Vector3.new(0, 5, 0)
	return character, humanoid, root
end
local character, humanoid, root = spawn()
local function step(now: number)
	return Loadout.step(player, character, humanoid, root, now)
end
player:SetAttribute("LoadoutNextPrimary", nil)
local carry = step(0)
assert(carry.slots[1] == 1 and carry.slots[2] == 6 and carry.infiniteReserve, "beginner kit")
assert(humanoid.values.CombatWeapon == 1 and humanoid.values.CombatEquipUntil == 0)

player:SetAttribute("LoadoutNextPrimary", "Zip")
character:SetAttribute("CombatAmmo6", 3)
carry = step(5)
assert(carry.slots[1] == 2 and humanoid.values.CombatWeapon == 2, "swap at 5 s applies")
assert(character.values.CombatAmmo6 == nil and humanoid.values.CombatEquipUntil > 5, "fresh, with a draw")

humanoid:SetAttribute("CombatAmmo", 7)
step(6)
assert(humanoid.values.CombatAmmo == 7, "the same choice again never refills")

humanoid:SetAttribute("CombatShot", 1)
player:SetAttribute("LoadoutNextPrimary", "Vesper")
carry = step(7)
assert(carry.slots[1] == 2 and humanoid.values.CombatAmmo == 7, "after a shot it waits")

for label, spoil in
	{
		distance = function()
			root.Position = roblox.Vector3.new(41, 5, 0)
		end,
		time = function()
			root.Position = roblox.Vector3.new(8, 5, 0)
			step(101)
		end,
		gadget = function()
			character:SetAttribute("GadgetUses", 1)
		end,
		damage = function()
			humanoid:SetAttribute("CombatHurtCount", 1)
		end,
		portal = function()
			root:SetAttribute("PortalTrips", 1)
		end,
	}
do
	character, humanoid, root = spawn()
	player:SetAttribute("LoadoutNextPrimary", "Relay")
	step(100)
	spoil()
	player:SetAttribute("LoadoutNextPrimary", "Zip")
	carry = step(if label == "time" then 120 else 101)
	assert(carry.slots[1] == 1 and character.values.LoadoutLocked == true, label)
	root.Position = roblox.Vector3.new(0, 5, 0)
	assert(step(102).slots[1] == 1, `{label}: the latch stays shut`)
end

character, humanoid, root = spawn()
player:SetAttribute("LoadoutNextPrimary", "Relay")
step(300)
player:SetAttribute("LoadoutNextPrimary", "Zip")
player:SetAttribute("LoadoutNextGadget", "Barrier")
assert(step(400).slots[1] == 2, "a late starter still gets the free swap")
assert(character.values.LoadoutGadget == "Barrier", "the gadget swaps too")

character, humanoid, root = spawn()
assert(step(200).slots[1] == 2, "the next life takes the choice")

-- The menu's bars have to agree with the tags on the cards.
local bars = {}
for _, weapon in weapons do
	bars[weapon.name] = modules.Info.bars(weapon, weapons, 100)
end
for name, value in bars do
	if name ~= "Vesper" then
		assert(value.range < bars.Vesper.range, "the long range gun leads Range")
	end
	if name ~= "Zip" and name ~= "Breaker" then
		assert(value.range > bars.Zip.range and value.range > bars.Breaker.range, "close guns are shortest")
	end
end

-- Barrier against Burst: a world of boxes whose rays honour exclude lists, so
-- this fails if the barrier's folder is ever excluded again.
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local solids: { any } = {}
local function solid(parent: any, center: any, size: any)
	local part: any = { Position = center, half = size / 2, Parent = parent, Instance = nil }
	table.insert(solids, part)
	return part
end
local function excluded(part: any, list: { any })
	local at = part
	while at do
		if table.find(list, at) then
			return true
		end
		at = at.Parent
	end
	return false
end
local folder: any = nil
local world: any = {}
function world:FindFirstChild()
	return folder
end
function world:Raycast(from: any, move: any, params: any)
	local best: any = nil
	for _, part in solids do
		if excluded(part, params.ExcludeInstances) then
			continue
		end
		local enter, leave, normal = 0, 1, Vector3.zero
		for _, axis in { "X", "Y", "Z" } do
			local origin, step = (from :: any)[axis], (move :: any)[axis]
			local low = (part.Position :: any)[axis] - (part.half :: any)[axis]
			local high = (part.Position :: any)[axis] + (part.half :: any)[axis]
			if math.abs(step) < 1e-9 then
				if origin < low or origin > high then
					leave = -1
				end
				continue
			end
			local a, b = (low - origin) / step, (high - origin) / step
			if math.min(a, b) > enter then
				enter = math.min(a, b)
				local unit = if axis == "X"
					then Vector3.xAxis
					elseif axis == "Y" then Vector3.yAxis
					else Vector3.zAxis
				normal = unit * -math.sign(step)
			end
			leave = math.min(leave, math.max(a, b))
		end
		if enter <= leave and normal ~= Vector3.zero and (not best or enter < best.t) then
			best = { t = enter, Position = from + move * enter, Normal = normal, Instance = part }
		end
	end
	return best
end
function world:GetPartBoundsInBox()
	return {}
end
local roots: { any } = {}
function world:GetPartBoundsInRadius()
	return roots
end

local function combatant(at: any)
	local character: any = instance()
	function character:IsA(class: string)
		return class == "Model"
	end
	function character:FindFirstChildOfClass()
		return {}
	end
	local body: any = { Position = at, Parent = character }
	character.HumanoidRootPart = body
	function body:IsA(class: string)
		return class == "BasePart"
	end
	character.Parent = world
	local someone: any = { Character = character, Parent = nil }
	return someone, character, body
end

local present: () -> ()
local resolved: any = {}
local blamed: any = nil
local grenadeAt: any = nil
local now = 0
local people: { any } = {}
local players: any = {
	GetPlayers = function()
		return people
	end,
}
local shared = { Config = { Loadout = "Loadout", Portals = "Portals" }, PortalRegistry = "Registry" }
local services: { [string]: any } = {
	CollectionService = {
		HasTag = function()
			return false
		end,
	},
	Players = players,
	ReplicatedStorage = { Shared = shared },
	Debris = { AddItem = function() end },
	RunService = {
		IsServer = function()
			return true
		end,
		PostSimulation = {
			Connect = function(_, callback: () -> ())
				present = callback
			end,
		},
	},
}
local parts: { [string]: any } = {
	Loadout = modules.Loadout,
	Portals = { WallTag = "PortalSurface" },
	Registry = {
		getPlaced = function()
			return {}
		end,
		getContainer = function()
			return nil
		end,
	},
	Health = {
		resolve = function(_, _, hits: any, _, weaponName: any)
			resolved, blamed = hits, weaponName
		end,
	},
	Models = {
		burst = function()
			return {
				PivotTo = function(_, at: any)
					grenadeAt = at.Position
				end,
				Destroy = function() end,
			}
		end,
		barrier = function(at: any)
			local model: any = { Destroy = function() end }
			setmetatable(model, {
				__newindex = function(_, key, value)
					if key == "Parent" then
						solid(value, at.Position, modules.Loadout.Gadgets.Barrier.size)
					end
				end,
			})
			return model
		end,
		blast = function()
			return {}
		end,
	},
}
local environment: any = {
	Vector3 = Vector3,
	CFrame = {
		lookAlong = function(at: any, way: any)
			return CFrame.lookAt(at, at + way)
		end,
		new = CFrame.new,
	},
	workspace = world,
	time = function()
		return now
	end,
	game = {
		GetService = function(_, name: string)
			return services[name]
		end,
	},
	script = { Parent = { Health = "Health", GadgetModels_greybox = "Models" } },
	require = function(key: string)
		return assert(parts[key], key)
	end,
	RaycastParams = {
		new = function()
			return { ExcludeInstances = {} }
		end,
	},
	OverlapParams = {
		new = function()
			return {}
		end,
	},
	Instance = {
		new = function()
			local made: any = { Parent = world }
			function made:IsA(class: string)
				return class == "Folder"
			end
			folder = made
			return made
		end,
	},
}
local Gadgets = luau.load(
	fs.readFile("src/simulation/Combat/Gadgets.luau"),
	{ debugName = "Gadgets", environment = environment, injectGlobals = true }
)()
Gadgets.start()

local thrower, throwerBody, throwerRoot = combatant(Vector3.new(0, 3, 0))
local victim, victimBody, victimRoot = combatant(Vector3.new(0, 3, -10))
people = { thrower, victim }
thrower.Parent, victim.Parent = players, players
roots = { victimRoot }
solid(world, Vector3.new(0, -1, 0), Vector3.new(200, 2, 200))

local function throw(from: any, way: any)
	resolved = {}
	throwerBody:SetAttribute("LoadoutGadget", "Burst")
	throwerBody:SetAttribute("GadgetReadyAt", nil)
	throwerBody:SetAttribute("GadgetHeld", false)
	Gadgets.step(thrower, throwerBody, throwerRoot, { Position = from }, true, way.Unit, now)
	local nearest = math.huge
	for _ = 1, 120 do
		now += 1 / 60
		Gadgets.simulate(now, 1 / 60)
		present()
		if grenadeAt then
			nearest = math.min(nearest, grenadeAt.Z)
		end
	end
	grenadeAt = nil
	return nearest, resolved[victimRoot]
end

local drop = Vector3.new(0, -1, 0)
assert(select(2, throw(Vector3.new(0, 2, -1.5), drop)), "in the open the blast reaches")
assert(blamed == "Burst", "the blast is credited to the gadget")

victimBody:SetAttribute("LoadoutGadget", "Barrier")
Gadgets.step(victim, victimBody, victimRoot, { Position = victimRoot.Position }, true, Vector3.zAxis, now)
present()
assert(folder and #solids == 2, "the barrier stands")
local nearest = throw(Vector3.new(0, 4.5, 0), Vector3.new(0, -0.3, -1))
assert(nearest > -3.6, `the grenade bounces off the barrier, reached z {nearest}`)
assert(select(2, throw(Vector3.new(0, 2, -1.5), drop)) == nil, "cover stops the blast")

print("Loadout server checks passed")
