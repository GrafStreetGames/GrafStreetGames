--!strict
-- Keeps the wall's trim out of the lens and out of the gun. A run steps round relief, but some of it
-- is deeper than a run steps (beams, awnings, banners), lag or a close start can leave the camera
-- in the rest, and walking, sliding or jumping walks straight into it. Such a piece is hidden, on
-- this client only, while the camera or the gun would be in it, in any movement state.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAGS = { "WallRelief", "WallDeep" }
local CELL = 16
-- Room the camera keeps, and the gun and arms keep from their own bounds.
local ROOM, GAP = 0.6, 0.1
-- Only what is this close to the eye counts as the gun or the arms. Other things are drawn under the camera too
-- (practice bots, effects), some of them hundreds of studs off: taken in, the box round all of it covered
-- thousands of parts and cost 40 ms a frame.
local ARMS = 12
type Box = { at: CFrame, half: Vector3, room: number }
-- A hidden piece stays hidden this long after it was last in the way, so that its edge never flickers.
local LINGER = 0.2
local cells: { [Vector3]: { [BasePart]: true } } = {}
local moving: { [BasePart]: true } = {}
local filed: { [BasePart]: { Vector3 } } = {}
local hidden: { [BasePart]: number } = {} -- when it may show again

local function cellOf(at: Vector3): Vector3
	return Vector3.new(at.X // CELL, at.Y // CELL, at.Z // CELL)
end

local function mover(part: BasePart): boolean
	local item: Instance? = part.Parent
	while item do
		if item:HasTag("CityMotion") then
			return true
		end
		item = item.Parent
	end
	return false
end

local function add(item: Instance)
	-- Never anything solid: cover must not vanish on one client only.
	if
		not item:IsA("BasePart")
		or filed[item]
		or moving[item]
		or item.Transparency >= 0.99
		or item.CanCollide
	then
		return
	end
	if mover(item) then
		moving[item] = true
		return
	end
	local cf, half = item.CFrame, item.Size / 2
	local reach = cf.RightVector:Abs() * half.X + cf.UpVector:Abs() * half.Y + cf.LookVector:Abs() * half.Z
	local low, high = cellOf(cf.Position - reach), cellOf(cf.Position + reach)
	local keys = {}
	for i = low.X, high.X do
		for j = low.Y, high.Y do
			for k = low.Z, high.Z do
				local key = Vector3.new(i, j, k)
				cells[key] = cells[key] or {}
				cells[key][item] = true
				table.insert(keys, key)
			end
		end
	end
	filed[item] = keys
end

local function remove(item: Instance)
	if not item:IsA("BasePart") then
		return
	end
	local part = item
	for _, key in filed[part] or {} do
		cells[key][part] = nil
	end
	filed[part], moving[part], hidden[part] = nil, nil, nil
end

-- True when the box (centre, half extents) comes within `room` of the part's box.
local function meets(part: BasePart, box: CFrame, half: Vector3, room: number): boolean
	local at = part.CFrame:ToObjectSpace(box)
	local reach = at.RightVector:Abs() * half.X + at.UpVector:Abs() * half.Y + at.LookVector:Abs() * half.Z
	local apart = at.Position:Abs() - part.Size / 2 - reach
	return apart:Max(Vector3.zero).Magnitude < room and apart.X < room and apart.Y < room and apart.Z < room
end

local function reachOf(box: CFrame, half: Vector3): Vector3
	return box.RightVector:Abs() * half.X + box.UpVector:Abs() * half.Y + box.LookVector:Abs() * half.Z
end

local function update()
	debug.profilebegin("WallRunLens")
	local camera = workspace.CurrentCamera
	local now = os.clock()
	if camera then
		-- The eye, and every drawn part of the gun and the arms where the viewmodel has just put them.
		local boxes: { Box } = { { at = camera:GetRenderCFrame(), half = Vector3.zero, room = ROOM } }
		for _, item in camera:GetDescendants() do
			if
				item:IsA("BasePart")
				and item.Transparency < 0.99
				and item.LocalTransparencyModifier < 0.99
				and (item.Position - boxes[1].at.Position).Magnitude < ARMS
			then
				table.insert(boxes, { at = item.CFrame, half = item.Size / 2, room = GAP })
			end
		end
		local low: Vector3, high: Vector3 = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, box in boxes do
			local reach = reachOf(box.at, box.half) + Vector3.one * box.room
			low = low:Min(box.at.Position - reach) :: Vector3
			high = high:Max(box.at.Position + reach) :: Vector3
		end
		local near: { [BasePart]: true } = table.clone(moving)
		local from, to = cellOf(low), cellOf(high)
		for i = from.X, to.X do
			for j = from.Y, to.Y do
				for k = from.Z, to.Z do
					for part in cells[Vector3.new(i, j, k)] or {} do
						near[part] = true
					end
				end
			end
		end
		local middle, size = (low + high) / 2, (high - low) / 2
		for part in near do
			-- First against all of it at once: nearly every part in these cells is nowhere close.
			if meets(part, CFrame.new(middle), size, ROOM) then
				for _, box in boxes do
					if meets(part, box.at, box.half, box.room) then
						hidden[part] = now + LINGER
						part.LocalTransparencyModifier = 1
						break
					end
				end
			end
		end
	end
	for part, till in hidden do
		if now >= till then
			part.LocalTransparencyModifier = 0
			hidden[part] = nil
		end
	end
	debug.profileend()
end

for _, tag in TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end
end
-- Hung signs stand off every wall, so the bake tags nothing on them: their parts are taken whole.
local function sign(circuit: Instance)
	for _, item in circuit:GetDescendants() do
		add(item)
	end
	circuit.DescendantAdded:Connect(add)
	circuit.DescendantRemoving:Connect(remove)
end
CollectionService:GetInstanceAddedSignal("SignCircuit"):Connect(sign)
for _, circuit in CollectionService:GetTagged("SignCircuit") do
	sign(circuit)
end
-- After the camera, its bank and the viewmodel.
RunService:BindToRenderStep("WallRunLens", Enum.RenderPriority.Last.Value, update)
