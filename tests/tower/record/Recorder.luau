--!strict
-- Records the shatter in Studio (server of a playtest, command bar): one box per shard, started in the band's pose and speed at
-- its strike, simulated live on the server of a playtest against the city (StepPhysics does nothing in Edit). Returns the text of src/shared/Destruction/TowerRecording.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local TowerFall = require(ReplicatedStorage.Shared.Destruction.TowerFall)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)

local DT = 1 / 60
local GRAVITY = 110

return function(seed: number): (string, { [string]: any })
	local tower = workspace:WaitForChild("City"):WaitForChild("TowerTessum")
	local random = Random.new(seed)
	local restore: { () -> () } = {}
	local function set(instance: any, property: string, value: any)
		local old = instance[property]
		instance[property] = value
		table.insert(restore, function()
			instance[property] = old
		end)
	end
	for _, part in tower:GetDescendants() do
		if part:IsA("BasePart") then
			local stump = part.Parent ~= nil and part.Parent.Name == "Stump"
			set(part, "CanCollide", stump)
		end
	end
	set(workspace, "Gravity", GRAVITY)
	-- rails, posts and cables would hold slabs up in mid-air: the heap crushes them, so they do not collide here
	for _, part in workspace.City:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not part:IsDescendantOf(tower) then
			local s = part.Size
			local thin = (if s.X < 2.5 then 1 else 0)
				+ (if s.Y < 2.5 then 1 else 0)
				+ (if s.Z < 2.5 then 1 else 0)
			if thin >= 2 then
				set(part, "CanCollide", false)
			end
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "TowerRecording_boxes"
	folder.Parent = workspace

	local waiting = {}
	for _, band in TowerModel.read(tower) do
		for _, shard in band.shards do
			if shard.size.Y > 0 then
				table.insert(
					waiting,
					{ band = band, shard = shard, start = TowerFall.strikeTime(Config, band.fall) }
				)
			end
		end
	end

	local moving: { any } = {}
	local parts: { BasePart } = {}
	local time = 0
	local physical = PhysicalProperties.new(2.4, 0.8, 0)
	while time < Config.recordEnd do
		for i = #waiting, 1, -1 do
			local w = waiting[i]
			if w.start <= time + DT then
				table.remove(waiting, i)
				local bandCFrame = TowerModel.bandCFrame(Config, w.band, w.start)
				local vx, vy, spin = TowerFall.strikeSpeed(Config, w.band.fall)
				local part = Instance.new("Part")
				part.Name = w.shard.name
				part.Size = (w.shard.size * Config.colliderShare):Max(Vector3.one)
				part.CFrame = bandCFrame * w.shard.offset
				part.CustomPhysicalProperties = physical
				part.Parent = folder
				local out = part.Position - bandCFrame.Position
				-- the sinking blade bursts outwards, so its storeys do not stack up where they stood
				local burst = if w.band.fall.side == "E"
					then (if random:NextNumber() < 0.6 then -1 else 1) * random:NextNumber(6, 26)
					else 0
				part.AssemblyLinearVelocity = Vector3.new(
					vx * 0.3 + random:NextNumber(-9, 9) + out.X * 0.25 + burst,
					math.max(vy * 0.1, -8) + random:NextNumber(0, 7),
					out.Z * 0.4 + random:NextNumber(-8, 8)
				)
				part.AssemblyAngularVelocity = Vector3.new(
					random:NextNumber(-1.2, 1.2),
					random:NextNumber(-0.8, 0.8),
					math.rad(spin) * 0.5 + random:NextNumber(-1.2, 1.2)
				)
				table.insert(moving, { part = part, start = w.start, samples = {}, still = 0 })
				table.insert(parts, part)
			end
		end
		time += RunService.Heartbeat:Wait()
		for _, m in moving do
			local part = m.part
			local due = m.start + #m.samples * Config.recordStep
			if not m.done and time + DT / 2 >= due then
				table.insert(m.samples, part.CFrame)
				local slow = part.AssemblyLinearVelocity.Magnitude < 1.2
					and part.AssemblyAngularVelocity.Magnitude < 0.5
				m.still = if slow then m.still + 1 else 0
				if m.still >= 6 or part.Position.Y < -20 or time > m.start + 9.5 then
					m.done = true
					part.Anchored = true
					table.remove(parts, table.find(parts, part) :: number)
				end
			end
		end
	end

	local lines = {}
	local heap = { count = 0, high = 0, west = math.huge, lost = 0 }
	for _, m in moving do
		local numbers, last = {}, { 0, 0, 0, 0, 0, 0 }
		for _, cframe in m.samples do
			local axis, angle = cframe:ToAxisAngle()
			local p, turn = cframe.Position, axis * angle
			local now = {
				math.round(p.X * 10),
				math.round(p.Y * 10),
				math.round(p.Z * 10),
				math.round(turn.X * 100),
				math.round(turn.Y * 100),
				math.round(turn.Z * 100),
			}
			for k = 1, 6 do
				table.insert(numbers, now[k] - last[k])
			end
			last = now
		end
		table.insert(lines, string.format('\t\t["%s"] = "%s",', m.part.Name, table.concat(numbers, ",")))
		local at = m.part.Position
		heap.count += 1
		heap.high = math.max(heap.high, at.Y)
		heap.west = math.min(heap.west, at.X)
		if at.Y < 0 then
			heap.lost += 1
		end
	end
	table.sort(lines)
	folder:Destroy()
	for i = #restore, 1, -1 do
		restore[i]()
	end
	local text = "-- Generated by tests/tower/record/Recorder.luau. Do not edit.\nreturn {\n\tstep = "
		.. Config.recordStep
		.. ",\n\tshards = {\n"
		.. table.concat(lines, "\n")
		.. "\n\t},\n}\n"
	heap.bytes = #text
	return text, heap
end
