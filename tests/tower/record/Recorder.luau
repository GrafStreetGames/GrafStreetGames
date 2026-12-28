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
			local parent = if part.Parent then part.Parent.Name else ""
			set(part, "CanCollide", parent == "Stump" or parent == "Ramp")
		end
	end
	set(workspace, "Gravity", GRAVITY)
	-- rails, posts and cables would hold slabs up in mid-air: the heap crushes them, so they do not collide here
	for _, part in workspace.City:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not part:IsDescendantOf(tower) then
			-- a lift is gone when the heap lands, so nothing may rest on it
			local model = part:FindFirstAncestorWhichIsA("Model")
			while model and model ~= workspace.City and not model:GetAttribute("Lift") do
				model = model:FindFirstAncestorWhichIsA("Model")
			end
			if model and model:GetAttribute("Lift") then
				set(part, "CanCollide", false)
				continue
			end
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

	local own = (tower:GetAttribute("Frame") :: CFrame?) or CFrame.identity
	local moving: { any } = {}
	local time = 0
	local physical = PhysicalProperties.new(2.4, 0.8, 0)
	while time < Config.recordEnd do
		for i = #waiting, 1, -1 do
			local w = waiting[i]
			if w.start <= time + DT then
				table.remove(waiting, i)
				local bandCFrame = TowerModel.bandCFrame(Config, w.band, w.start)
				local vx, vy, spin = TowerFall.strikeSpeed(Config, w.band.fall)
				-- the shard's real shape, welded: it rests on what is seen, with no air under it
				local pose = bandCFrame * w.shard.offset
				local part: BasePart? = nil
				local pieces: { BasePart } = {}
				local from = CFrame.identity
				for _, piece in TowerModel.solids(Config, w.band, w.shard) do
					local made = Instance.new("Part")
					made.Name = w.shard.name
					made.Size = (piece.size - Vector3.one * 0.35):Max(Vector3.one * 0.2)
					made.CFrame = pose * piece.at
					made.CustomPhysicalProperties = physical
					made.Parent = folder
					table.insert(pieces, made)
					if part then
						local weld = Instance.new("WeldConstraint")
						weld.Part0, weld.Part1 = part, made
						weld.Parent = made
					else
						part, from = made, piece.at:Inverse()
					end
				end
				if not part then
					continue
				end
				local out = part.Position - bandCFrame.Position
				-- the sinking blade bursts outwards, so its storeys do not stack up where they stood
				local burst = if w.band.fall.side == "E"
					then (if random:NextNumber() < 0.6 then -1 else 1) * random:NextNumber(6, 26)
					else 0
				part.AssemblyLinearVelocity = Vector3.new(
					vx * 0.3 + random:NextNumber(-9, 9) + out.X * 0.25 + burst,
					math.max(vy * 0.1, -8) + random:NextNumber(0, 7),
					out.Z * 0.25 + random:NextNumber(-6, 6)
				)
				part.AssemblyAngularVelocity = Vector3.new(
					random:NextNumber(-0.6, 0.6),
					random:NextNumber(-0.5, 0.5),
					math.rad(spin) * 0.3 + random:NextNumber(-0.6, 0.6)
				)
				local reach = math.min(math.max(w.shard.size.X, w.shard.size.Y, w.shard.size.Z) / 2, 11)
				table.insert(moving, {
					part = part,
					from = from,
					name = w.shard.name,
					reach = reach,
					pieces = pieces,
					wide = reach,
					start = w.start,
					samples = {},
					still = 0,
				})
			end
		end
		time += RunService.Heartbeat:Wait()
		for _, m in moving do
			if not m.done then
				-- how far the shard as it now lies reaches to either side, in the building's frame
				local wide = 0
				local x = own:PointToObjectSpace((m.part.CFrame * m.from).Position).X
				for _, piece in m.pieces do
					local box = own:ToObjectSpace(piece.CFrame)
					local size = piece.Size
					local half = (
						math.abs(box.RightVector.X) * size.X
						+ math.abs(box.UpVector.X) * size.Y
						+ math.abs(box.LookVector.X) * size.Z
					) / 2
					wide = math.max(wide, math.abs(box.Position.X - x) + half)
				end
				m.wide = wide
			end
			local part = m.part
			local due = m.start + #m.samples * Config.recordStep
			local kept = false
			if not m.done then
				-- big pieces settle flat instead of tumbling on an edge
				if time > m.start + 0.8 then
					part.AssemblyAngularVelocity *= 0.975
				end
				-- nothing may come to rest in the way through or on the way over
				local at = own:PointToObjectSpace((part.CFrame * m.from).Position)
				for _, way in
					{
						{ x = Config.lane.x, half = Config.lane.half, high = Config.lane.high },
						{ x = Config.ramp.x, half = Config.ramp.half, high = Config.ramp.height + 10 },
					}
				do
					local off = at.X - way.x
					if
						math.abs(off) < way.half + m.wide
						and at.Y - m.reach * 0.5 < Config.ground + way.high
					then
						kept = true
						local v = own:VectorToObjectSpace(part.AssemblyLinearVelocity)
						local side = if off < 0 then -1 else 1
						part.AssemblyLinearVelocity = own:VectorToWorldSpace(
							Vector3.new(side * math.max(side * v.X, 18), math.max(v.Y, 3), v.Z)
						)
					end
				end
			end
			if not m.done and time + DT / 2 >= due then
				table.insert(m.samples, part.CFrame * m.from)
				local slow = part.AssemblyLinearVelocity.Magnitude < 1.2
					and part.AssemblyAngularVelocity.Magnitude < 0.5
				m.still = if slow and not kept then m.still + 1 else 0
				if m.still >= 6 or part.Position.Y < -20 or time > m.start + 9.5 then
					m.done = true
					part.Anchored = true
				end
			end
		end
	end

	-- Anything stopped with air under it (timed out, or caught on something) is let down onto what is below,
	-- lowest first, so the heap holds itself up.
	for _, m in moving do
		for _, piece in m.pieces do
			piece.Anchored = true
			piece.CanCollide = true
		end
	end
	table.sort(moving, function(a, b)
		return (a.part.CFrame * a.from).Position.Y < (b.part.CFrame * b.from).Position.Y
	end)
	local dropped = 0
	for _, m in moving do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = m.pieces
		params.RespectCanCollide = true
		local fall = 400
		for _, piece in m.pieces do
			local hit = workspace:Blockcast(piece.CFrame, piece.Size, Vector3.new(0, -400, 0), params)
			if hit then
				fall = math.min(fall, hit.Distance)
			end
			local over = OverlapParams.new()
			over.FilterType = Enum.RaycastFilterType.Exclude
			over.FilterDescendantsInstances = m.pieces
			over.RespectCanCollide = true
			if #workspace:GetPartBoundsInBox(piece.CFrame, piece.Size + Vector3.one * 0.8, over) > 0 then
				fall = 0
			end
		end
		if fall > 0.5 and fall < 400 then
			dropped += 1
			local down = Vector3.new(0, -fall, 0)
			for _, piece in m.pieces do
				piece.CFrame += down
			end
			-- the last samples ease down to where it now lies
			local count = #m.samples
			local over = math.min(count, 4)
			for i = 1, over do
				m.samples[count - over + i] += down * (i / over) ^ 2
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
		-- samples at rest say nothing
		while #numbers > 6 do
			local moved = false
			for k = #numbers - 5, #numbers do
				moved = moved or numbers[k] ~= 0
			end
			if moved then
				break
			end
			for _ = 1, 6 do
				table.remove(numbers)
			end
		end
		table.insert(lines, string.format('\t\t["%s"] = "%s",', m.name, table.concat(numbers, ",")))
		local at = (m.part.CFrame * m.from).Position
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
	heap.dropped = dropped
	return text, heap
end
