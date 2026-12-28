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
local serverNow = 200
local added = {}
function added:Connect(callback)
	self.fire = callback
end
local server = true

local modules: { [string]: any } = {}
local function load(path: string): any
	local shared =
		{ Config = { Combat = "Combat", Loadout = "Loadout" }, LoadoutInfo = "Info", PortalState = "Portal" }
	local services: { [string]: any } = {
		ReplicatedStorage = { Shared = shared },
		RunService = {
			IsServer = function()
				return server
			end,
		},
		Players = {
			PlayerAdded = added,
			PlayerRemoving = removing,
			GetPlayers = function()
				return {}
			end,
		},
		Workspace = {
			GetServerTimeNow = function()
				return serverNow
			end,
		},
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
for index, name in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "Katana", "RPG" } do
	weapons[index] = load(`src/shared/Config/Weapons/{name}.luau`)
end
modules.Combat = { Weapons = weapons }
modules.Loadout = load("src/shared/Config/Loadout.luau")
modules.Info = load("src/shared/LoadoutInfo.luau")
modules.Portal = function(root)
	return root
end
modules.WeaponState = load("src/simulation/Combat/WeaponState.luau")
local katana = load("src/shared/Config/Specials.luau").Katana

-- The remote: every bad request leaves the player unchanged.
load("src/server/Loadout.server.luau")
local respawn = {}
function respawn:Connect(callback)
	self.fire = callback
end
local player = instance({ CharacterAdded = respawn })
added.fire(player)
local function send(...)
	clock += 2
	remote.send(player, ...)
end
send("Zip", "Beacon", "RPG", "Barrier")
local function validChoice()
	return player.values.LoadoutNextPrimary == "Zip"
		and player.values.LoadoutNextSidearm == "Beacon"
		and player.values.LoadoutNextSpecial == "RPG"
		and player.values.LoadoutNextGadget == "Barrier"
end
assert(validChoice(), "a good request is taken")
local bad: { { any } } = {
	{},
	{ "Relay" },
	{ "Relay", "Beacon" },
	{ "Relay", "Beacon", "Burst" },
	{ "Relay", "Beacon", "Katana", "Burst", "" },
	{ 1, "Beacon", "Katana", "Burst" },
	{ "Relay", true, "Katana", "Burst" },
	{ { "Relay" }, "Beacon", "Katana", "Burst" },
	{ "Beacon", "Beacon", "Katana", "Burst" },
	{ "Relay", "Zip", "Katana", "Burst" },
	{ "Rocket", "Beacon", "Katana", "Burst" },
	{ "relay", "Beacon", "Katana", "Burst" },
	{ string.rep("R", 100000), "Beacon", "Katana", "Burst" },
	{ "Relay", "Beacon", "Katana", "Rocket" },
	{ "Relay", "Beacon", "Katana", "" },
	{ "Relay", "Beacon", "Burst", "RPG" },
	{ "RPG", "Beacon", "Katana", "Burst" },
	{ "Relay", "Katana", "RPG", "Burst" },
	{ "Relay", "Beacon", "Relay", "Burst" },
	{ "Relay", "Beacon", "rpg", "Burst" },
	{ "Relay", "Beacon", { "RPG" }, "Burst" },
	{ "Relay", "Beacon", 8, "Burst" },
	{ "Relay", "Beacon", "", "Burst" },
}
for index, request in bad do
	send(table.unpack(request))
	assert(validChoice(), `bad request {index} changed something`)
end
clock += 2
for call = 1, 100 do
	remote.send(player, if call <= 4 then "Vesper" else "Cadence", "Beacon", "Katana", "Burst")
end
assert(player.values.LoadoutNextPrimary == "Vesper", "only four calls a second count")
clock += 2
for _ = 1, 4 do
	remote.send(player, 1)
end
remote.send(player, "Relay", "Beacon", "RPG", "Burst")
assert(player.values.LoadoutNextPrimary == "Vesper", "malformed calls count toward the rate")

-- Exercise the real request, three-slot inventory and weapon state in sequence.
local Loadout = load("src/simulation/Combat/Loadout.luau")
local function spawn()
	local character, humanoid = instance(), instance()
	local root = instance()
	root.Position = roblox.Vector3.new(0, 5, 0)
	humanoid.Health = 100
	character.HumanoidRootPart = root
	function character:FindFirstChildOfClass(class)
		return if class == "Humanoid" then humanoid else nil
	end
	player.Character = character
	respawn.fire()
	return character, humanoid, root
end
local character, humanoid, root = spawn()
local function step(now: number)
	return Loadout.step(player, character, humanoid, root, now)
end
local function simulate(now, slot, fire, reload)
	local input =
		{ fire = fire == true, reload = reload == true, ads = false, slot = slot or 0, nextWeapon = false }
	return modules.WeaponState.step(humanoid, weapons, input, now, character, step(now), katana)
end
player:SetAttribute("LoadoutNextPrimary", nil)
player:SetAttribute("LoadoutNextSpecial", nil)
local carry = step(0)
assert(
	carry.slots[1] == 1 and carry.slots[2] == 6 and carry.slots[3] == 7 and carry.infiniteReserve,
	"beginner kit"
)
assert(humanoid.values.CombatWeapon == 1)
server = false
character:SetAttribute("LoadoutSpecial", nil)
assert(step(1) == nil, "client waits for the whole inventory")
character:SetAttribute("LoadoutSpecial", 7)
assert(step(1).slots[3] == 7, "client accepts the replicated special")
server = true

send("Relay", "Beacon", "Katana", "Burst")
send("Relay", "Beacon", "fake", "Burst")
assert(player.values.LoadoutReadyAt == nil, "no-ops and invalid kits cannot consume the first swap")
assert(simulate(1, 0, true), "can fire primary")
simulate(1.1, 0, false, true)
local reloadEnd = humanoid.values.CombatReloadUntil
assert(reloadEnd > 1.1)
root.Position = roblox.Vector3.new(150, 5, 0)
root:SetAttribute("PortalTrips", 1)
humanoid:SetAttribute("CombatHurtCount", 1)
character:SetAttribute("GadgetUses", 1)
character:SetAttribute("GadgetReadyAt", 19)
send("Relay", "Beacon", "RPG", "Barrier")
simulate(1.2)
assert(
	character.values.LoadoutSpecial == 8 and character.values.LoadoutGadget == "Barrier",
	"mid-life kit applies immediately"
)
assert(character.values.GadgetUses == 1 and character.values.GadgetReadyAt == 19, "gadget cooldown survives")
assert(
	humanoid.values.CombatReloadUntil == reloadEnd and humanoid.values.CombatAmmo == weapons[1].magazine - 1,
	"unaffected primary keeps its reload"
)
assert(player.values.LoadoutReadyAt == 205, "five second server deadline")
serverNow = 204.99
send("Zip", "Beacon", "Katana", "Burst")
assert(
	step(2).slots[1] == 1
		and player.values.LoadoutNextSpecial == "RPG"
		and player.values.LoadoutNextGadget == "Barrier",
	"reject the entire kit during cooldown"
)
serverNow = 205
assert(step(3).slots[3] == 8, "rejected selection does not queue")
send("Relay", "Beacon", "RPG", "Barrier")
assert(player.values.LoadoutReadyAt == 205, "a duplicate never extends cooldown")
simulate(3, 3)
assert(humanoid.values.CombatWeapon == 8, "draw rocket")
assert(simulate(4, 0, true), "fire rocket")
local shot = humanoid.values.CombatShot
local nextFire = humanoid.values.CombatNextFire
send("Zip", "Beacon", "Katana", "Burst")
simulate(4.1)
assert(
	humanoid.values.CombatWeapon == 7 and humanoid.values.CombatEquipUntil > 4.1,
	"selects replacement in held slot"
)
assert(
	character.values.CombatAmmo8 == 0
		and character.values.CombatReserve8 == 3
		and character.values.CombatReady8 == nextFire,
	"rocket state preserved in inventory"
)
assert(
	humanoid.values.CombatShot == shot and humanoid.values.CombatReloadUntil == 0,
	"switch cancels unfinished reload but preserves shot ID"
)
assert(simulate(5, 0, true), "can attack with replacement Katana")
serverNow = 210
send("Zip", "Beacon", "RPG", "Barrier")
simulate(9.1)
assert(
	humanoid.values.CombatWeapon == 8
		and humanoid.values.CombatAmmo == 0
		and humanoid.values.CombatReserve == 3,
	"swapping back cannot refill rockets"
)
simulate(10)
simulate(13)
assert(
	humanoid.values.CombatAmmo == 1 and humanoid.values.CombatReserve == 2,
	"normal reload consumes one reserve"
)
simulate(13.1, 1)
assert(simulate(14, 0, true), "fire Zip")
local zipAmmo = humanoid.values.CombatAmmo
serverNow = 215
send("Vesper", "Beacon", "RPG", "Barrier")
simulate(14.1)
assert(
	humanoid.values.CombatWeapon == 4 and character.values.CombatAmmo2 == zipAmmo,
	"active primary replaced and ammo saved"
)
serverNow = 220
send("Zip", "Beacon", "RPG", "Barrier")
simulate(19.1)
assert(humanoid.values.CombatAmmo == zipAmmo, "no primary ammo reset")
assert(
	character.values.CombatReserve8 == 3 and character.values.CombatRocketAt == nil,
	"one rocket regenerated after 15 seconds while unequipped"
)
send("Cadence", "Beacon", "Katana", "Burst")
character, humanoid, root = spawn()
assert(
	step(20).slots[1] == 2 and character.values.LoadoutSpecial == 8,
	"rejected request cannot carry to respawn"
)
assert(player.values.LoadoutReadyAt == nil, "a new life starts ready")
send("Vesper", "Beacon", "Katana", "Burst")
assert(step(20).slots[1] == 4 and player.values.LoadoutReadyAt == 225, "first swap available on respawn")
humanoid.Health = 0
send("Breaker", "Beacon", "RPG", "Barrier")
assert(
	player.values.LoadoutNextPrimary == "Breaker" and player.values.LoadoutReadyAt == 225,
	"dead player can choose a kit during cooldown"
)
character, humanoid, root = spawn()
assert(
	step(21).slots[1] == 3 and character.values.LoadoutSpecial == 8 and player.values.LoadoutReadyAt == nil,
	"death selection reaches next life"
)
player:SetAttribute("LoadoutNextSpecial", "invalid")
character, humanoid, root = spawn()
assert(step(22).slots[3] == 7, "invalid saved special falls back to Katana")

-- The menu's bars have to agree with the tags on the cards.
local bars = {}
local guns = {}
for _, weapon in weapons do
	if not modules.Info.isChoice(modules.Loadout.Slots.Special, weapon.name) then
		table.insert(guns, weapon)
	end
end
for _, weapon in guns do
	bars[weapon.name] = modules.Info.bars(weapon, guns, 100)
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
	StructureHits = { blast = function() end },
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
	script = {
		Parent = { Health = "Health", GadgetModels_greybox = "Models", StructureHits = "StructureHits" },
	},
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
