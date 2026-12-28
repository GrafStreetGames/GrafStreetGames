--!strict
-- Loads characters onto their team's pads, watches for deaths and gives spawn protection.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared.Config.Match)
local Layout = require(shared.Config.Maps.Current).Match
local PortalState = require(shared.PortalState)
local Roster = require(script.Parent.Roster)
local TeamRules = require(shared.TeamRules)

type Life = {
	-- "waiting" for the first load or a respawn, "alive", or "dead" until the next load.
	status: string,
	loading: boolean,
	generation: number, -- raised by a reload, so a load that began before it does not count
	tries: number,
	nextTry: number, -- server time
	character: Model?,
	hadRoot: boolean,
	spawnedAt: number,
	spawnPosition: Vector3?,
	shots: number,
	trips: number,
	arrived: ((Player) -> ())?, -- runs once, when the body asked for by a reload is there
}

local Spawning = {}

local lives: { [Player]: Life } = {}
local pads: { [string]: { SpawnLocation } } = { North = {}, South = {} }
local reserved: { [SpawnLocation]: number } = {}

-- Called once: the match's own pads replace the ones in the map, which are neutral.
function Spawning.createPads(city: Instance)
	for _, item in city:GetDescendants() do
		if item:IsA("SpawnLocation") then
			item.Enabled = false
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "MatchSpawns"
	for side, info in Config.Teams :: { [string]: { brick: BrickColor } } do
		-- North is -z. The south base is the north base turned by 180 degrees.
		local turn = if side == "North" then 1 else -1
		for _, x in Layout.Spawns.x do
			for _, z in Layout.Spawns.z do
				local pad = Instance.new("SpawnLocation")
				pad.Name = side
				pad.Anchored = true
				pad.CanCollide = false
				pad.CanTouch = false
				pad.CanQuery = false
				pad.Transparency = 1
				pad.Size = Vector3.new(6, 1, 6)
				local at = Vector3.new(x * turn, Layout.Spawns.floor + 0.5, z * turn)
				-- Towards the enemy, or where the map names doorways, towards the nearest of them.
				local towards = at + Vector3.new(0, 0, turn)
				local doors = (Layout.Spawns :: any).doors :: { number }?
				if doors then
					local door = doors[1]
					for _, other in doors do
						if math.abs(other - x) < math.abs(door - x) then
							door = other
						end
					end
					towards = Vector3.new(door * turn, at.Y, (Layout.Spawns :: any).doorZ * turn)
				end
				pad.CFrame = CFrame.lookAt(at, towards)
				pad.Neutral = false
				pad.TeamColor = info.brick
				pad.AllowTeamChangeOnTouch = false
				pad.Duration = 0
				pad.Parent = folder
				table.insert(pads[side], pad)
			end
		end
	end
	folder.Parent = Workspace
end

local function new(): Life
	return {
		status = "waiting",
		loading = false,
		generation = 0,
		tries = 0,
		nextTry = 0,
		hadRoot = false,
		spawnedAt = 0,
		shots = 0,
		trips = 0,
	}
end

-- Makes the player one of ours: they get a character as soon as the next step.
function Spawning.add(player: Player)
	lives[player] = new()
	player:SetAttribute("RespawnAt", 0)
end

function Spawning.remove(player: Player)
	lives[player] = nil
end

function Spawning.isAlive(player: Player): boolean
	local life = lives[player]
	return life ~= nil and life.status == "alive" and life.character == player.Character
end

-- The living body, also when the player has already let go of it, as on leaving.
function Spawning.body(player: Player): Model?
	local life = lives[player]
	return if life and life.status == "alive" then life.character else nil
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function choosePad(player: Player, side: string, now: number): SpawnLocation
	local list = pads[side]
	local positions, taken = {}, {}
	for index, pad in list do
		positions[index] = pad.Position
		taken[index] = (reserved[pad] or 0) > now
	end
	local bodies, enemies = {}, {}
	for _, other in Players:GetPlayers() do
		local root = other ~= player and Spawning.isAlive(other) and rootOf(other.Character :: Model)
		if root then
			table.insert(bodies, root.Position)
			if Roster.side(other) ~= side then
				table.insert(enemies, root.Position)
			end
		end
	end
	local pad = list[TeamRules.pickPad(positions, bodies, enemies, taken, Config.Pads.bodyRadius)]
	reserved[pad] = now + Config.Pads.reserve
	return pad
end

local function protect(character: Model)
	if not character:FindFirstChildOfClass("ForceField") then
		local field = Instance.new("ForceField")
		field.Visible = false
		field.Parent = character
	end
end

local function unprotect(character: Model)
	local field = character:FindFirstChildOfClass("ForceField")
	if field then
		field:Destroy()
	end
end

local function load(player: Player, life: Life)
	local side = Roster.side(player)
	if side == "" then
		return
	end
	life.loading = true
	local generation = life.generation
	task.spawn(function()
		local previous = player.Character
		local pad = choosePad(player, side, Workspace:GetServerTimeNow())
		player.RespawnLocation = pad
		-- The client turns its camera this way. It cannot read it from the body, which follows the old camera.
		player:SetAttribute("SpawnFacing", pad.CFrame.LookVector)
		local ok, problem = pcall(player.LoadCharacterAsync, player)
		life.loading = false
		if lives[player] ~= life then
			return
		end
		if life.generation ~= generation or Roster.side(player) ~= side then
			-- Reloaded or moved while loading: this body may stand in the wrong base. Load again.
			life.status = "waiting"
			return
		end
		local character = player.Character
		if not ok or not character or character == previous then
			life.tries += 1
			local delay = Config.LoadRetry[math.min(life.tries, #Config.LoadRetry)]
			life.nextTry = Workspace:GetServerTimeNow() + delay
			warn(`Spawn of {player.UserId} failed (try {life.tries}): {problem}`)
			return
		end
		life.status = "alive"
		life.tries = 0
		life.character = character
		life.hadRoot = false
		life.spawnedAt = Workspace:GetServerTimeNow()
		life.spawnPosition = nil
		life.shots = 0
		life.trips = 0
		player:SetAttribute("RespawnAt", 0)
		protect(character)
		local arrived = life.arrived
		life.arrived = nil
		if arrived then
			arrived(player)
		end
	end)
end

local function isDead(character: Model, life: Life): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		life.hadRoot = true
	elseif life.hadRoot then
		-- The engine destroys parts that fall below its limit.
		return true
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	return humanoid.Health <= 0 or (root ~= nil and root:GetAttribute("CombatHealth") == 0)
end

-- Protection ends with the first shot, gadget or portal trip, far from the spawn, or after its time.
local function stepProtection(character: Model, life: Life, now: number)
	if not character:FindFirstChildOfClass("ForceField") then
		return
	end
	local root = rootOf(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local shots = humanoid:GetAttribute("CombatShot")
	local gadgets = character:GetAttribute("GadgetUses") -- starts empty on each new body
	local trips = PortalState(root):GetAttribute("PortalTrips")
	local spawnPosition = life.spawnPosition or root.Position
	life.spawnPosition = spawnPosition
	if
		(type(shots) == "number" and shots > life.shots)
		or (type(gadgets) == "number" and gadgets > 0)
		or (type(trips) == "number" and trips > life.trips)
		or (root.Position - spawnPosition).Magnitude > Config.Protection.distance
		or now - life.spawnedAt >= Config.Protection.seconds
	then
		unprotect(character)
	end
end

-- Server steps. `frozen` (the end screen) keeps everyone protected.
-- `onDeath` runs once for each character that dies; `beforeLoad` just before a respawn.
function Spawning.step(frozen: boolean, onDeath: (Player, Model, boolean?) -> (), beforeLoad: (Player) -> ())
	local now = Workspace:GetServerTimeNow()
	for player, life in lives do
		local character = player.Character
		if life.status == "alive" then
			-- Gone without a replacement is dead too.
			if not character or character ~= life.character or isDead(character, life) then
				life.status = "dead"
				life.nextTry = now + Config.RespawnTime
				player:SetAttribute("RespawnAt", life.nextTry)
				if life.character then
					onDeath(player, life.character)
				end
			elseif frozen then
				protect(character)
			else
				stepProtection(character, life, now)
			end
		elseif not life.loading and now >= life.nextTry then
			if life.status == "dead" and life.tries == 0 then
				beforeLoad(player)
			end
			load(player, life)
		end
	end
end

-- Everyone gets a new character, spread over a moment.
function Spawning.reloadAll(gap: number, arrived: ((Player) -> ())?)
	local now = Workspace:GetServerTimeNow()
	local index = 0
	for player, life in lives do
		life.status = "waiting"
		life.generation += 1
		life.tries = 0
		life.arrived = arrived
		life.nextTry = now + index * gap
		player:SetAttribute("RespawnAt", 0)
		index += 1
	end
end

return Spawning
