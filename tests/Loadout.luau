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

print("Loadout server checks passed")
