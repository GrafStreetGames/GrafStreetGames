--!strict
-- Players among chunks. A piece big and high enough hurts or kills whoever it lands on (see RubbleDamage);
-- anything else pushes them aside. Nobody is flung or left buried.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChunkRules = require(ReplicatedStorage.Shared.Destruction.ChunkRules)
local CombatConfig = require(ReplicatedStorage.Shared.Config.Combat)
local Config = require(ReplicatedStorage.Shared.Config.Destruction)
local DestructionChunks = require(script.Parent.DestructionChunks)
local DestructionGuards = require(script.Parent.DestructionGuards)
local Escape = require(ReplicatedStorage.Shared.Destruction.Escape)
local Health = require(ReplicatedStorage.Simulation.Combat.Health)
local RubbleDamage = require(ReplicatedStorage.Shared.Destruction.RubbleDamage)
local RubbleRules = require(ReplicatedStorage.Shared.Config.RubbleDamage)

local DestructionPlayers = {}

local settings = Config.player
local stuck: { [Player]: number } = {}
local trapped: { [Player]: number } = {}
local nextLook: { [Player]: number } = {}
local BODY = Vector3.new(settings.body[1], settings.body[2], settings.body[3])

-- The team that rubble spares. Where there is no match, `Player.Team` is unset and everybody is an enemy.
local function teamOf(player: Player): any?
	return if player.Neutral then nil else player.Team
end

-- Taken when the shot lands, so it still holds if that player leaves before the pieces come down.
function DestructionPlayers.causeOf(attacker: Player): RubbleDamage.Cause
	return { who = attacker, team = teamOf(attacker) }
end

-- `share` is a share of full health; 1 kills. `attacker` gets the kill; nil: nobody does.
export type Hurt = (victim: Player, share: number, attacker: Player?) -> ()

local hurt: Hurt = function(victim: Player, share: number, attacker: Player?)
	Health.harm(victim, share * CombatConfig.MaxHealth, attacker, Vector3.yAxis)
end

function DestructionPlayers.OnHurt(handler: Hurt)
	hurt = handler
end

local function rubble(): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local folder = workspace:FindFirstChild("DestructionRubble")
	params.FilterDescendantsInstances = if folder then { folder } else {}
	params.RespectCanCollide = true
	return params
end

local function unstick(player: Player, root: BasePart, delta: number)
	if #workspace:GetPartBoundsInBox(root.CFrame, BODY, rubble()) == 0 then
		stuck[player] = nil
		return
	end
	stuck[player] = (stuck[player] or 0) + delta
	if (stuck[player] :: number) < settings.stuckSeconds then
		return
	end
	local character = root.Parent :: Instance
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true
	local from = root.Position
	local x, y, z = ChunkRules.escape(
		settings.moveRange,
		function(dx: number, dy: number, dz: number): boolean
			local at = from + Vector3.new(dx, dy, dz)
			return #workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(2.5, 5, 2.5), params) == 0
				and workspace:Raycast(at, -Vector3.yAxis * 6, ray) ~= nil
				and workspace:Raycast(from + Vector3.yAxis * dy, Vector3.new(dx, 0, dz), ray) == nil
		end
	)
	if x and y and z then
		(character :: Model):PivotTo((character :: Model):GetPivot() + Vector3.new(x, y, z))
		root.AssemblyLinearVelocity = Vector3.zero
	else
		DestructionChunks.Carve(root.Position, settings.pocket)
	end
	stuck[player] = nil
end

local STAND = 3 -- studs from the floor to the player's centre
local ROOM = Vector3.new(1.8, 4, 1.8) -- the space a player needs to pass, a little above the floor

local function ignored(): { Instance }
	local list: { Instance } = {}
	local guards = DestructionGuards.folder()
	if guards then
		table.insert(list, guards)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

-- Walks and jumps outwards from a player standing at `from` (the floor under them). Returns whether there is a way
-- out, and whether rubble was one of the things in the way.
local function wayOut(from: Vector3): (boolean, boolean)
	local skip = ignored()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	overlap.RespectCanCollide = true
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	ray.RespectCanCollide = true
	local rubbleFolder = workspace:FindFirstChild("DestructionRubble")
	local byRubble = false
	local known: { [string]: boolean } = {}
	local function free(x: number, floor: number, z: number): boolean
		local key = `{x},{math.round(floor * 2)},{z}`
		local answer = known[key]
		if answer == nil then
			local centre = Vector3.new(x, floor + 0.7 + ROOM.Y / 2, z)
			local parts = workspace:GetPartBoundsInBox(CFrame.new(centre), ROOM, overlap)
			answer = #parts == 0
			for _, part in parts do
				byRubble = byRubble or (rubbleFolder ~= nil and part:IsDescendantOf(rubbleFolder :: Instance))
			end
			known[key] = answer
		end
		return answer
	end
	local cell = settings.trapCell
	local out = Escape.wayOut(
		from.Y,
		settings.trapRange,
		600,
		function(fx: number, fz: number, fy: number, tx: number, tz: number): number?
			local x, z = from.X + tx * cell, from.Z + tz * cell
			local ax, az = from.X + fx * cell, from.Z + fz * cell
			-- From head height under a low ceiling, and from jump height over an obstacle.
			for _, up in { 3, settings.trapJump + 0.5 } do
				local hit = workspace:Raycast(
					Vector3.new(x, fy + up, z),
					-Vector3.yAxis * (up + settings.trapDrop),
					ray
				)
				if not hit then
					continue
				end
				local floor = hit.Position.Y
				if floor - fy > settings.trapJump then
					continue
				end
				local top = math.max(fy, floor)
				if free(x, floor, z) and free((ax + x) / 2, top, (az + z) / 2) and free(ax, top, az) then
					return floor
				end
			end
			return nil
		end
	)
	return out, byRubble
end

-- The nearest place on top of the heap or the ground from which there is a way out.
local function freeSpot(at: Vector3): Vector3?
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = ignored()
	ray.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ray.FilterDescendantsInstances
	overlap.RespectCanCollide = true
	for radius = 4, settings.rescueRange, 4 do
		for i = 0, 11 do
			local angle = i * math.pi / 6
			-- Only near the player's own height, or somebody below the promenade would be moved onto it.
			local top = at
				+ Vector3.new(math.cos(angle) * radius, settings.rescueRise, math.sin(angle) * radius)
			local hit = workspace:Raycast(top, -Vector3.yAxis * settings.rescueRise * 2, ray)
			if not hit then
				continue
			end
			-- Not up on the roof of a building that still stands.
			local standing = false
			for _, model in CollectionService:GetTagged("MapStructure") do
				standing = standing or hit.Instance:IsDescendantOf(model)
			end
			local spot = hit.Position
			local centre = spot + Vector3.yAxis * (0.7 + ROOM.Y / 2)
			if standing or #workspace:GetPartBoundsInBox(CFrame.new(centre), ROOM, overlap) > 0 then
				continue
			end
			if wayOut(spot) then
				return spot
			end
		end
	end
	return nil
end

-- Somebody alive but shut in by rubble that has come to rest is moved on top of it.
local function release(player: Player, character: Model, root: BasePart)
	local now = time()
	if now < (nextLook[player] or 0) then
		return
	end
	nextLook[player] = now + settings.trapSeconds
	local around = workspace:GetPartBoundsInBox(CFrame.new(root.Position), Vector3.new(16, 14, 16), rubble())
	if #around == 0 then
		trapped[player] = nil
		return
	end
	for _, part in around do
		local chunk = DestructionChunks.OwnerOf(part)
		if chunk and chunk.phase == "moving" then
			return -- still coming down: looked at once it lies still
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = ignored()
	ray.RespectCanCollide = true
	local floor = workspace:Raycast(root.Position, -Vector3.yAxis * 8, ray)
	if not floor then
		return -- in the air
	end
	local out, byRubble = wayOut(floor.Position)
	if out or not byRubble then
		trapped[player] = nil
		return
	end
	trapped[player] = (trapped[player] or 0) + 1
	if (trapped[player] :: number) < 2 then
		return
	end
	trapped[player] = nil
	local spot = freeSpot(root.Position)
	if spot then
		character:PivotTo(character:GetPivot() + (spot + Vector3.yAxis * STAND - root.Position))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Only chunks that could reach somebody are worth a closer look.
local function anyoneNear(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - position).Magnitude < settings.watchRange then
			return true
		end
	end
	return false
end

local PLAYER = Vector3.new(2, 5, 2)
local HEAD = 2 -- studs from the player's centre to the top of the head

-- Moving chunks that press on the player through the rubble on top of them.
local function pressing(root: BasePart): { DestructionChunks.Chunk }
	local head = root.Position.Y + HEAD
	local tall = RubbleRules.pressHeight
	local spans: { [DestructionChunks.Chunk]: { low: number, high: number } } = {}
	local column = CFrame.new(root.Position.X, head + tall / 2, root.Position.Z)
	for _, part in workspace:GetPartBoundsInBox(column, Vector3.new(PLAYER.X, tall, PLAYER.Z), rubble()) do
		local chunk = DestructionChunks.OwnerOf(part)
		if chunk then
			local low, high = DestructionChunks.partExtent(part)
			local span = spans[chunk]
			if span then
				span.low, span.high = math.min(span.low, low.Y), math.max(span.high, high.Y)
			else
				spans[chunk] = { low = low.Y, high = high.Y }
			end
		end
	end
	local owners: { DestructionChunks.Chunk } = {}
	for chunk in spans do
		table.insert(owners, chunk)
	end
	table.sort(owners, function(a, b)
		return spans[a].low < spans[b].low
	end)
	local sorted = {}
	for i, chunk in owners do
		sorted[i] = spans[chunk]
	end
	local found = {}
	for _, i in RubbleDamage.pressing(head, sorted, RubbleRules.pressGap) do
		if owners[i].phase == "moving" then
			table.insert(found, owners[i])
		end
	end
	return found
end

-- Applies the damage of every moving chunk that touches the player.
local function strike(player: Player, root: BasePart)
	local size = PLAYER + Vector3.one * RubbleRules.reach * 2
	local nearest: { [DestructionChunks.Chunk]: Vector3 } = {}
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(root.Position), size, rubble()) do
		local chunk = DestructionChunks.OwnerOf(part)
		if chunk and chunk.phase == "moving" then
			local at = part.CFrame:PointToObjectSpace(root.Position)
			local half = part.Size / 2
			local away = root.Position - part.CFrame:PointToWorldSpace(at:Max(-half):Min(half))
			local best = nearest[chunk]
			if not best or away.Magnitude < best.Magnitude then
				nearest[chunk] = away
			end
		end
	end
	for _, chunk in pressing(root) do
		nearest[chunk] = nearest[chunk] or -Vector3.yAxis
	end
	local team = teamOf(player)
	for chunk, away in nearest do
		local share = RubbleDamage.strike(chunk.fall, player, away.X, away.Y, away.Z, RubbleRules, team)
		if share > 0 then
			local cause = chunk.fall.cause
			hurt(player, share, if cause then cause.who else nil)
		end
	end
end

-- Practice bots are hurt by falling rubble too: they stand in for enemies. Their health is an attribute.
local function strikeBots()
	for _, bot in workspace:GetChildren() do
		if not bot:IsA("Model") or not bot:GetAttribute("PracticeIndex") then
			continue
		end
		local root = bot.PrimaryPart
		local hp = root and root:GetAttribute("CombatHealth")
		if not root or type(hp) ~= "number" or hp <= 0 then
			continue
		end
		local size = PLAYER + Vector3.one * RubbleRules.reach * 2
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(root.Position), size, rubble()) do
			local chunk = DestructionChunks.OwnerOf(part)
			if chunk and chunk.phase == "moving" then
				local at = part.CFrame:PointToObjectSpace(root.Position)
				local half = part.Size / 2
				local away = root.Position - part.CFrame:PointToWorldSpace(at:Max(-half):Min(half))
				local share = RubbleDamage.strike(chunk.fall, bot, away.X, away.Y, away.Z, RubbleRules, nil)
				if share > 0 then
					root:SetAttribute("CombatHealth", math.max(hp - share * CombatConfig.MaxHealth, 0))
					break
				end
			end
		end
	end
end

function DestructionPlayers.Step(delta: number)
	if Config.rubbleHurtsPlayers then
		strikeBots()
	end
	local boxes = {}
	for _, chunk in DestructionChunks.Moving() do
		if not anyoneNear(chunk.root.Position) then
			continue
		end
		local low, high = DestructionChunks.extentOf(chunk)
		table.insert(boxes, {
			fall = chunk.fall,
			low = low,
			high = high,
			velocity = chunk.root.AssemblyLinearVelocity,
		})
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then
			stuck[player] = nil
			continue
		end
		if not root or not root:IsA("BasePart") then
			continue
		end
		local at = root.Position
		local velocity = root.AssemblyLinearVelocity
		local near = false
		-- Under a piece that can hurt them: nothing moves them out of its way.
		local danger = false
		if Config.rubbleHurtsPlayers then
			local team = teamOf(player)
			for _, box in boxes do
				danger = danger
					or (
						box.low.Y > at.Y
						and at.X > box.low.X - 1.5
						and at.X < box.high.X + 1.5
						and at.Z > box.low.Z - 1.5
						and at.Z < box.high.Z + 1.5
						and RubbleDamage.threatens(
							box.fall,
							box.low.Y - at.Y - 2.5,
							RubbleRules,
							player,
							team
						)
					)
			end
		end
		for _, box in boxes do
			local margin = Vector3.new(3, 4, 3)
			local low, high = box.low - margin, box.high + margin
			if
				at.X > low.X
				and at.X < high.X
				and at.Y > low.Y
				and at.Y < high.Y
				and at.Z > low.Z
				and at.Z < high.Z
			then
				near = true
			end
			-- About to be landed on: push to the nearest side.
			local ahead = box.velocity * settings.lookAhead
			if
				not danger
				and box.velocity.Y < -3
				and box.low.Y > at.Y
				and box.low.Y + ahead.Y < at.Y + 3
				and at.X > box.low.X - 1.5
				and at.X < box.high.X + 1.5
				and at.Z > box.low.Z - 1.5
				and at.Z < box.high.Z + 1.5
			then
				local sides = {
					{ at.X - box.low.X, -Vector3.xAxis },
					{ box.high.X - at.X, Vector3.xAxis },
					{ at.Z - box.low.Z, -Vector3.zAxis },
					{ box.high.Z - at.Z, Vector3.zAxis },
				}
				table.sort(sides, function(a, b)
					return (a[1] :: number) < (b[1] :: number)
				end)
				local ray = RaycastParams.new()
				ray.FilterType = Enum.RaycastFilterType.Exclude
				ray.FilterDescendantsInstances = { character :: Instance }
				ray.RespectCanCollide = true
				for _, side in sides do
					local direction = side[2] :: Vector3
					if not workspace:Raycast(at, direction * ((side[1] :: number) + 2), ray) then
						local push = direction * settings.pushSpeed
						root.AssemblyLinearVelocity = Vector3.new(push.X, velocity.Y, push.Z)
						velocity = root.AssemblyLinearVelocity
						break
					end
				end
				near = true
			end
		end
		if near then
			local side = Vector3.new(velocity.X, 0, velocity.Z)
			if side.Magnitude > settings.pushSpeed or velocity.Y > settings.maxUp then
				side = if side.Magnitude > settings.pushSpeed then side.Unit * settings.pushSpeed else side
				root.AssemblyLinearVelocity =
					Vector3.new(side.X, math.min(velocity.Y, settings.maxUp), side.Z)
			end
		end
		if (near or danger) and Config.rubbleHurtsPlayers then
			strike(player, root)
		end
		unstick(player, root, delta)
		release(player, character :: Model, root)
	end
end

-- A new round: nobody is buried or shut in yet.
function DestructionPlayers.Reset()
	table.clear(stuck)
	table.clear(trapped)
	table.clear(nextLook)
end

Players.PlayerRemoving:Connect(function(player)
	stuck[player] = nil
	trapped[player] = nil
	nextLook[player] = nil
end)

return DestructionPlayers
