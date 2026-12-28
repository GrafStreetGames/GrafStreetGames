--!strict
-- Only in the destruction test place. Set the workspace attribute `Measure` to shoot every target at once, each
-- with one gun at its real rate and reloads, every shot hitting, through the same queue real bullets use. The
-- seconds each held come out as workspace attributes `Held_<gun>_<target>` and in the output.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StructureHits = require(ReplicatedStorage.Simulation.Combat.StructureHits)
local weapons = ReplicatedStorage.Shared.Config.Weapons

local GUNS = { "Relay", "Zip", "Breaker", "Vesper", "Cadence", "Beacon", "Burst" }
local TARGETS = { "weak", "normal", "pillar", "floor" }

local function find(id: string): Model?
	local model = workspace:FindFirstChild(id, true)
	return if model and model:IsA("Model") then model else nil
end

-- The next place to shoot: a spot of the 4 x 6 opening still shut, or the middle of a support still there.
local function aim(model: Model, target: string): (BasePart?, Vector3)
	local origin = model:GetAttribute("Origin") :: CFrame
	local piece =
		model:FindFirstChild(if target == "pillar" then "p" elseif target == "floor" then "v" else "w")
	if not piece then
		return nil, Vector3.zero
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { piece }
	local points = {}
	if target == "weak" or target == "normal" then
		for _, x in { 4.5, 5.5, 3.5, 6.5 } do
			for _, y in { 3.5, 4.5, 2.5, 5.5, 1.5, 6.5 } do
				table.insert(points, Vector3.new(x, y, -6))
			end
		end
	else
		local width = if target == "pillar" then 5 else 8
		table.insert(points, Vector3.new(width / 2, 5, -6))
	end
	for _, at in points do
		local hit = workspace:Raycast(
			origin:PointToWorldSpace(at),
			origin:VectorToWorldSpace(Vector3.zAxis * 16),
			params
		)
		if hit then
			return hit.Instance :: BasePart, hit.Position
		end
	end
	return nil, Vector3.zero
end

local function shoot(player: Player, gun: string, target: string, model: Model)
	local burst = gun == "Burst"
	local weapon = if burst then nil else require(weapons:FindFirstChild(gun) :: ModuleScript) :: any
	local direction = (model:GetAttribute("Origin") :: CFrame):VectorToWorldSpace(Vector3.zAxis)
	local start = time()
	local due, shots, grenades = start, 0, 0
	while time() - start < 900 do
		while time() < due do
			task.wait()
		end
		-- A round reset puts a fresh copy in its place: nothing about this one is worth recording.
		if not model.Parent then
			warn(`HELD {gun} {target}: aborted, the target was replaced`)
			return
		end
		local part, at = aim(model, target)
		if not part then
			break
		end
		if burst then
			-- Two grenades on a spot, then the next spot that is still shut.
			StructureHits.blast(player, at - direction)
			grenades += 1
			due += 18
		else
			for _ = 1, weapon.pellets do
				StructureHits.queue(player, gun, part, at, -direction, direction)
			end
			shots += 1
			local gap = if shots % weapon.burst == 0
				then 60 / weapon.rpm - (weapon.burst - 1) * weapon.burstDelay
				else weapon.burstDelay
			due += if shots % weapon.magazine == 0 then math.max(gap, weapon.reloadTime) else gap
		end
	end
	local held = math.round((time() - start) * 10) / 10
	workspace:SetAttribute(`Held_{gun}_{target}`, held)
	print(
		`HELD {gun} {target}: {held} s, {if burst then grenades else shots} {if burst
			then "grenades"
			else "shots"}`
	)
end

workspace:GetAttributeChangedSignal("Measure"):Connect(function()
	local on = workspace:GetAttribute("Measure") == true
	workspace:SetAttribute("DestructionNoFallLimits", on or nil)
	local player = Players:GetPlayers()[1]
	if not player or not on then
		return
	end
	-- The warm-up ends with a reset, which would replace the targets half way.
	local match = ReplicatedStorage:FindFirstChild("MatchState")
	if match and match:GetAttribute("Phase") ~= "Live" then
		warn("Measure: wait for the live round, then set Measure again")
		workspace:SetAttribute("Measure", false)
		return
	end
	for name in workspace:GetAttributes() do
		if name:sub(1, 5) == "Held_" then
			workspace:SetAttribute(name, nil)
		end
	end
	for _, gun in GUNS do
		for _, target in TARGETS do
			local model = find(`range{gun}_{target}`)
			if model then
				task.spawn(shoot, player, gun, target, model)
			end
		end
	end
end)
