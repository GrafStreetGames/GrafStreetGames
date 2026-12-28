--!strict
-- Keeps the wall's trim out of the lens and out of the gun. A run steps round relief, but some of it
-- is deeper than a run steps (beams, awnings, banners), and lag or a close start can leave the camera
-- in the rest. Such a piece is hidden, on this client only, while the camera or the gun would be in it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TAGS = { "WallRelief", "WallDeep" }
local CELL = 16
-- Where the camera and the gun are, in the camera's space, and the room each point needs.
local POINTS = {
	Vector3.new(0, 0, 0),
	Vector3.new(0, 0, -1),
	Vector3.new(0.7, -0.7, -1.6),
	Vector3.new(-0.6, -0.8, -1.4),
	Vector3.new(0.5, -0.5, -2.8),
}
local ROOM = 0.6
-- Still looked after for this long once the run is over.
local TAIL = 0.35

local player = Players.LocalPlayer
local cells: { [Vector3]: { [BasePart]: true } } = {}
local moving: { [BasePart]: true } = {}
local filed: { [BasePart]: { Vector3 } } = {}
local hidden: { [BasePart]: true } = {}
local until_ = 0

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
	if not item:IsA("BasePart") or filed[item] or moving[item] or item.Transparency >= 0.99 then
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

local function inside(part: BasePart, at: Vector3): boolean
	local p, half = part.CFrame:PointToObjectSpace(at), part.Size / 2
	return (p - p:Max(-half):Min(half)).Magnitude < ROOM
end

local function update()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character.PrimaryPart
	if root and root:GetAttribute("MoveState") == "WallRun" then
		until_ = os.clock() + TAIL
	end
	local near: { [BasePart]: true } = {}
	if camera and os.clock() < until_ then
		local view = camera:GetRenderCFrame()
		for _, offset in POINTS do
			local at = view:PointToWorldSpace(offset)
			local low, high = cellOf(at - Vector3.one * ROOM), cellOf(at + Vector3.one * ROOM)
			for i = low.X, high.X do
				for j = low.Y, high.Y do
					for k = low.Z, high.Z do
						for part in cells[Vector3.new(i, j, k)] or {} do
							if not near[part] and inside(part, at) then
								near[part] = true
							end
						end
					end
				end
			end
			for part in moving do
				if not near[part] and inside(part, at) then
					near[part] = true
				end
			end
		end
	end
	for part in hidden do
		if not near[part] then
			part.LocalTransparencyModifier = 0
			hidden[part] = nil
		end
	end
	for part in near do
		part.LocalTransparencyModifier = 1
		hidden[part] = true
	end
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
