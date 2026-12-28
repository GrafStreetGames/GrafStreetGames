--!strict
-- Solo sparring partners. All decisions and ray hits live on the server.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Combat = require(game:GetService("ReplicatedStorage").Shared.Config.Combat)
local Health = require(script.Parent.Health)
local Rig = require(script.Parent.PracticeRig)

local Pose = require(script.Parent.PracticePose)
local Bots = {}
local UP = Vector3.yAxis
local COUNT = 2
local LOCK = 0.45
local DAMAGE = 10
local INTERVAL = 1.95

type Bot = {
	model: Model,
	root: BasePart,
	muzzle: Attachment,
	animate: (CFrame, Vector3, Vector3, number, number) -> (),
	lastFire: number,
	fill: Frame,
	nextShot: number,
	aim: Vector3?,
	lastSeen: number,
	center: Vector3,
	side: number,
	turnAt: number,
	velocity: Vector3,
	hp: number,
}

local function spawnPoint(target: BasePart, side: number, params: RaycastParams): Vector3?
	local origin = target.Position + UP
	local forward = target.CFrame.LookVector * Vector3.new(1, 0, 1)
	if forward.Magnitude < 0.01 then
		return nil
	end
	for _, angle in { 24, 52, 84, 120, 158 } do
		local dir = CFrame.Angles(0, math.rad(side * angle), 0):VectorToWorldSpace(forward.Unit)
		local hit = workspace:Spherecast(origin, 1.85, dir * 55, params)
		local range = if hit then hit.Distance - 1 else 46
		if range >= 17 then
			local point = origin + dir * range
			local floor = workspace:Raycast(point, -UP * 16, params)
			if
				floor
				and floor.Distance > 2
				and floor.Normal.Y > 0.75
				and not workspace:Raycast(floor.Position, UP * 5.6, params)
			then
				return floor.Position + UP * 3
			end
		end
	end
	return nil
end

local function spawnBot(index: number, target: BasePart, now: number, params: RaycastParams): Bot?
	local side = if index == 1 then 1 else -1
	local point = spawnPoint(target, side, params)
	if not point then
		return nil
	end
	local model = Rig.create(index)
	local root = model.PrimaryPart :: BasePart
	local animate, muzzle = Pose(model)
	root:SetAttribute("CombatHealth", Combat.MaxHealth)
	animate(
		CFrame.lookAt(point, Vector3.new(target.Position.X, point.Y, target.Position.Z)),
		Vector3.zero,
		(target.Position - point).Unit,
		0,
		0
	)
	model.Parent = workspace
	return {
		model = model,
		root = root,
		animate = animate,
		muzzle = muzzle,
		velocity = Vector3.zero,
		lastFire = 0,
		fill = model:FindFirstChild("Fill", true) :: Frame,
		hp = Combat.MaxHealth,
		center = point,
		side = side,
		turnAt = now + 1 + index * 0.4,
		nextShot = now + 1.5 + index,
		lastSeen = now,
		aim = nil,
	}
end

local function fire(bot: Bot, player: Player, aim: Vector3, sight: RaycastParams)
	local from = bot.muzzle.WorldPosition
	if (aim - from).Magnitude < 0.1 then
		return
	end
	local chest = bot.center + UP * 0.5
	if workspace:Raycast(chest, from - chest, sight) then
		return
	end
	bot.lastFire = time()
	local dir = (aim - from).Unit
	local hit = workspace:Raycast(from, dir * 130, sight)
	local distance = if hit then hit.Distance else 130
	local beam = Instance.new("Part")
	beam.Name = "PracticePulse"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanTouch = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 105, 47)
	beam.Size = Vector3.new(0.09, 0.09, math.max(0.05, distance))
	beam.CFrame = CFrame.lookAlong(from + dir * distance * 0.5, dir)
	beam.Parent = workspace
	Debris:AddItem(beam, 0.09)
	local character = player.Character
	if hit and character and hit.Instance:IsDescendantOf(character) then
		Health.harm(player, DAMAGE, nil, -dir)
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and root:GetAttribute("CombatHealth") == 0 then
			humanoid:SetAttribute("PracticeDefeat", bot.model.Name)
		end
	end
end

local function update(
	bot: Bot,
	player: Player,
	target: BasePart,
	now: number,
	dt: number,
	walls: RaycastParams,
	sight: RaycastParams
): boolean
	local hp = bot.root:GetAttribute("CombatHealth") :: number
	if hp <= 0 then
		return false
	end
	if hp ~= bot.hp then
		bot.hp = hp
		bot.fill.Size = UDim2.fromScale(hp / Combat.MaxHealth, 1)
	end
	local goal = target.Position + UP * 0.45
	local delta = goal - bot.center
	local flat = delta * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.01 or delta.Magnitude > 135 or now - bot.lastSeen > 5 then
		return false
	end
	local forward = flat.Unit
	local right = forward:Cross(UP)
	if now >= bot.turnAt then
		bot.side = -bot.side
		bot.turnAt = now + 1.8
	end
	local advance = math.clamp((flat.Magnitude - 31) * 0.9, -11, 16)
	local wanted = forward * advance + right * bot.side * 11
	bot.velocity = bot.velocity:Lerp(wanted, 1 - math.exp(-10 * dt))
	local step = bot.velocity * dt
	local pos = bot.center + step
	local ground = workspace:Raycast(pos + UP * 0.5, -UP * 4.6, walls)
	if
		not ground
		or ground.Normal.Y < 0.75
		or ground.Distance < 2.6
		or (
			step.Magnitude > 0.001
			and workspace:Blockcast(CFrame.new(bot.center), Vector3.new(2, 4, 1.6), step, walls)
		)
	then
		bot.side = -bot.side
		bot.turnAt = now + 1
		bot.velocity = Vector3.zero
	else
		bot.center = ground.Position + UP * 3
	end
	local chest = bot.center + UP * 0.5
	local look = (bot.aim or goal) - chest
	bot.animate(
		CFrame.lookAlong(bot.center, forward),
		bot.velocity,
		if look.Magnitude > 0.01 then look.Unit else forward,
		dt,
		math.clamp(1 - (now - bot.lastFire) / 0.13, 0, 1)
	)
	sight.ExcludeInstances = { bot.model }
	local ray = workspace:Raycast(chest, goal - chest, sight)
	local visible = ray and player.Character and ray.Instance:IsDescendantOf(player.Character)
	if not visible or delta.Magnitude > 105 then
		bot.aim = nil
		bot.nextShot = math.max(bot.nextShot, now + LOCK + 0.35)
	elseif visible then
		bot.lastSeen = now
		if now >= bot.nextShot and bot.aim then
			fire(bot, player, bot.aim, sight)
			bot.aim = nil
			bot.nextShot = now + INTERVAL
		elseif not bot.aim and now >= bot.nextShot - LOCK then
			-- Commit before firing, giving the player time to dodge or find cover.
			bot.aim = goal + target.AssemblyLinearVelocity * 0.12
		end
	end
	return true
end

function Bots.start()
	if RunService:IsStudio() then
		local toggle = Instance.new("RemoteEvent")
		toggle.Name = "TogglePracticeBots"
		local last = -1
		toggle.OnServerEvent:Connect(function()
			if #Players:GetPlayers() == 1 and time() - last > 0.3 then
				last = time()
				workspace:SetAttribute("PracticeBots", workspace:GetAttribute("PracticeBots") == false)
			end
		end)
		toggle.Parent = game:GetService("ReplicatedStorage")
	end
	local active: { [number]: Bot } = {}
	local ready: { [number]: number } = {}
	local current: BasePart? = nil
	local walls = RaycastParams.new()
	walls.RespectCanCollide = true
	local sight = RaycastParams.new()
	sight.CollisionGroup = "Shots"
	RunService.PostSimulation:Connect(function(dt)
		local now = time()
		local setting = workspace:GetAttribute("PracticeBots")
		local enabled = if setting == nil then RunService:IsStudio() else setting == true
		if not enabled and not current then
			return
		end
		local players = Players:GetPlayers()
		local player = players[1]
		local character = player and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local target = if enabled
				and #players == 1
				and character
				and root
				and root:IsA("BasePart")
				and root:GetAttribute("CombatHealth")
				and root:GetAttribute("CombatHealth") ~= 0
			then root
			else nil
		if target ~= current then
			for _, bot in active do
				bot.model:Destroy()
			end
			table.clear(active)
			table.clear(ready)
			current = target
			if target and character then
				walls.ExcludeInstances = { character }
				for i = 1, COUNT do
					ready[i] = now + 1 + i * 0.45
				end
			end
		end
		if not target or not player or dt <= 0 then
			return
		end
		for i = 1, COUNT do
			local bot = active[i]
			if bot then
				if not update(bot, player, target, now, math.min(dt, 0.08), walls, sight) then
					bot.model:Destroy()
					active[i] = nil
					ready[i] = now + Combat.RespawnTime
				end
			elseif now >= ready[i] then
				active[i] = spawnBot(i, target, now, walls)
				ready[i] = now + 1
			end
		end
	end)
end
return Bots
