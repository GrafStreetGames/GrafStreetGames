-- Where loadouts meet the match: kill credit for gadgets, spawn protection, the kit on a match respawn and the
-- menu above the death card. Runs the real files against stand-in instances; it does not replace a playtest.
-- Usage: lune run tests/LoadoutMatch
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local serverNow = 100
local modules: { [string]: any } = {}
local services: { [string]: any } = {}

local function object(children: { [string]: any }?): any
	local values: { [string]: any } = {}
	local made: any = children or {}
	made.values = values
	function made:GetAttribute(key: string)
		return values[key]
	end
	function made:SetAttribute(key: string, value: any)
		values[key] = value
	end
	function made:FindFirstChild(name: string)
		return made[name]
	end
	function made:WaitForChild(name: string)
		return made[name]
	end
	return made
end

-- A Parent that registers the child under its class, so FindFirstChildOfClass and Destroy work.
local function newInstance(class: string): any
	local made: any = {}
	local parent: any = nil
	function made:Destroy()
		if parent and parent.classes then
			parent.classes[class] = nil
		end
	end
	return setmetatable(made, {
		__newindex = function(self, key, value)
			if key == "Parent" then
				parent = value
				if value and value.classes then
					value.classes[class] = self
				end
			else
				rawset(self, key, value)
			end
		end,
	})
end

local function load(path: string, extra: { [string]: any }?): any
	local environment: { [string]: any } = {
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		BrickColor = roblox.BrickColor,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		time = function()
			return serverNow
		end,
		game = {
			GetService = function(_, name: string)
				return services[name] or {}
			end,
		},
		require = function(key: string)
			return assert(modules[key], key)
		end,
		Instance = { new = newInstance },
		task = {
			spawn = function(run: () -> ())
				run()
			end,
		},
		typeof = function(value: any)
			return if type(value) == "userdata" then "Vector3" else type(value)
		end,
	}
	for key, value in extra or {} do
		environment[key] = value
	end
	return luau.load(fs.readFile(path), { debugName = path, environment = environment, injectGlobals = true })()
end

local shared = object({
	Config = {
		Combat = "Combat",
		Loadout = "Loadout",
		Match = "Match",
		Maps = { Current = "Current" },
	},
	LoadoutInfo = "Info",
	PortalState = "Portal",
	TeamRules = "TeamRules",
	MatchRules = "MatchRules",
})
services.ReplicatedStorage = object({ Shared = shared })
services.Workspace = {
	GetServerTimeNow = function()
		return serverNow
	end,
}
services.RunService = {
	IsServer = function()
		return true
	end,
}

local weapons = {}
for index, name in { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "Katana", "RPG" } do
	weapons[index] = load(`src/shared/Config/Weapons/{name}.luau`)
end
modules.Combat = { Weapons = weapons }
modules.Loadout = load("src/shared/Config/Loadout.luau")
modules.Info = load("src/shared/LoadoutInfo.luau")
modules.Match = load("src/shared/Config/Match.luau")
modules.Current = { Match = load("src/shared/Config/Maps/CityMatch.luau") }
modules.MatchRules = load("src/shared/MatchRules.luau")
modules.TeamRules = load("src/shared/TeamRules.luau")
modules.Portal = function(root)
	return root
end
modules.WeaponState = load("src/simulation/Combat/WeaponState.luau")

-- Deaths: a gadget's name reaches the feed, an unknown one does not.
local fed: any = nil
modules.Roster = {
	side = function()
		return "North"
	end,
	count = function() end,
	info = function()
		return "Thrower", "South"
	end,
}
modules.State = {
	feed = {
		FireAllClients = function(_, message: any)
			fed = message
		end,
	},
}
services.Players = {
	GetPlayerByUserId = function()
		return nil
	end,
}
local parented = { Parent = { Roster = "Roster", State = "State" } }
local Deaths = load("src/server/Match/Deaths.luau", { script = parented })
for name, shown in
	{ Burst = "Burst", Relay = "Relay", Katana = "Katana", RPG = "RPG", Rocket = false } :: { [string]: any }
do
	local humanoid = object()
	humanoid:SetAttribute("CombatEliminatedBy", 2)
	humanoid:SetAttribute("CombatEliminatedWith", name)
	local body = {
		FindFirstChildOfClass = function()
			return humanoid
		end,
	}
	Deaths.record({ UserId = 1, DisplayName = "Victim" } :: any, body :: any, true)
	assert(fed.weapon == (shown or nil), `{name} showed as {fed.weapon}`)
end

-- Spawning: protection, then death and the match's respawn.
local function body(): any
	local character: any = object()
	character.classes = {}
	function character:FindFirstChildOfClass(class: string)
		return character.classes[class]
	end
	local root = object()
	root.Position = roblox.Vector3.new(0, 5, 0)
	function root:IsA(class: string)
		return class == "BasePart"
	end
	character.HumanoidRootPart = root
	local humanoid = object()
	humanoid.Health = 100
	character.classes.Humanoid = humanoid
	return character
end

local player: any = object()
player.UserId = 1
function player:LoadCharacterAsync()
	player.Character = body()
end
services.Players = {
	GetPlayers = function()
		return { player }
	end,
}
services.Workspace.FindFirstChild = function()
	return nil
end
modules.Roster.side = function()
	return "North"
end
local Spawning =
	load("src/server/Match/Spawning.luau", { script = { Parent = { Roster = "Roster" } }, workspace = {} })
Spawning.createPads({
	GetDescendants = function()
		return {}
	end,
})
local function step()
	Spawning.step(false, function() end, function() end)
end
Spawning.add(player)
step()
local first = player.Character
assert(first.classes.ForceField, "a new body is protected")

local Loadout =
	load("src/simulation/Combat/Loadout.luau", { script = { Parent = { WeaponState = "WeaponState" } } })
local function kit(): any
	local character = player.Character
	Loadout.step(player, character, character.classes.Humanoid, character.HumanoidRootPart, serverNow)
	return character.values
end
assert(
	kit().LoadoutPrimary == 1 and first.values.LoadoutSpecial == 7 and first.values.LoadoutGadget == "Burst",
	"beginner kit"
)

serverNow += 1
step()
assert(first.classes.ForceField, "no gadget used: still protected")
first:SetAttribute("GadgetUses", 1)
step()
assert(not first.classes.ForceField, "using a gadget ends protection")

-- Accepted changes apply in combat without granting protection or refilling gadgets.
player:SetAttribute("LoadoutNextPrimary", "Vesper")
player:SetAttribute("LoadoutNextSpecial", "RPG")
player:SetAttribute("LoadoutNextGadget", "Barrier")
assert(
	kit().LoadoutPrimary == 4 and first.values.LoadoutSpecial == 8 and first.values.LoadoutGadget == "Barrier",
	"the accepted kit applies to this life"
)
assert(first.values.GadgetUses == 1 and not first.classes.ForceField, "no refill or renewed protection")
first.classes.Humanoid.Health = 0
step()
assert(player.values.RespawnAt == serverNow + modules.Match.RespawnTime, "dead, waiting")
serverNow += modules.Match.RespawnTime
step()
assert(player.Character ~= first and player.Character.classes.ForceField, "respawned and protected")
assert(
	kit().LoadoutPrimary == 4
		and player.Character.values.LoadoutSpecial == 8
		and player.Character.values.LoadoutGadget == "Barrier",
	"the chosen kit"
)
step()
assert(player.Character.classes.ForceField, "the last life's gadget use does not carry over")

-- The menu stays above the death card, with buttons still big enough to touch.
local ui = { Parent = { UiTheme = "UiTheme" }, Style = "Style" }
modules.UiTheme = load("src/client/UiTheme.luau", { TweenInfo = {
	new = function()
		return {}
	end,
} })
modules.Style = load("src/client/Match/Style.luau", { script = { Parent = ui } })
local DeathCard = load("src/client/Match/DeathCard.luau", { script = { Parent = ui } })
local BUTTON = 48 -- the smallest button of the compact layouts
for _, screen in { { 1920, 1080 }, { 1280, 720 }, { 844, 390 }, { 667, 375 } } do
	local viewport = roblox.Vector2.new(screen[1], screen[2])
	local safe = roblox.Vector2.new(viewport.X, viewport.Y - 58)
	local reserved = DeathCard.space(viewport)
	local small, short, factor = modules.Info.menuFit(safe, reserved)
	local designs = modules.Info.Menu
	local design = if short then designs.short elseif small then designs.compact else designs.wide
	local bottom = (safe.Y - reserved) / 2 + design.Y * factor / 2
	local cardTop = safe.Y - (reserved - 8)
	assert(bottom <= cardTop, `{viewport}: menu ends at {bottom}, card starts at {cardTop}`)
	assert(design.X * factor <= safe.X, `{viewport}: too wide`)
	assert(not small or BUTTON * factor >= 44, `{viewport}: {BUTTON * factor} px buttons`)
end

print("Loadout and match checks passed")
