--!strict
-- Fills the places of City/Motion/Crowd round the camera: near groups are whole people, moved and frightened by
-- ./Walkers like the baked ones; farther groups are simple standing figures, so that the terraces are peopled from
-- above too. Client cosmetics: nothing here can be touched or hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityWalkers"))
local Figure = require("./Figure")
local set = Config.crowd

type Group = {
	record: Instance,
	middle: Vector3,
	number: number, -- the first person's, for looks
	places: number,
	whole: Folder?,
	built: number, -- places filled so far
	simple: Folder?,
}

local groups: { Group } = {}
local wanted: { Group } = {}
local waited = 0
local holder: Folder

local Crowd = {}

local function part(folder: Instance, name: string, size: Vector3, cframe: CFrame, rgb: { number })
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.Locked = true, true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Parent = folder
end

local function record(group: Group, name: string): any
	return group.record:GetAttribute(name)
end

local function count(folder: Instance?): number
	return if folder then #folder:GetChildren() else 0
end

local function person(group: Group, number: number, pose: CFrame, task: string, lane: { [string]: any }?)
	local model = Instance.new("Model")
	model.Name = "walker"
	local sit = task == "sit"
	local hold = task == "drink"
	local size = Figure.build(
		CFrame,
		Config,
		number,
		{ sit = sit, hold = hold },
		function(name, w, h, d, cf, rgb)
			part(model, name, Vector3.new(w, h, d), pose * cf, rgb)
		end
	)
	model:SetAttribute("Pivot", pose)
	model:SetAttribute("Size", size)
	model:SetAttribute("Sit", sit)
	model:SetAttribute("Hold", hold or Figure.carries(number))
	model:SetAttribute("Phase", number * 1.7 % 11)
	if lane then
		for key, value in lane do
			model:SetAttribute(key, value)
		end
	else
		model:SetAttribute("Task", task)
	end
	for i = 1, 4 do
		model:SetAttribute("Door" .. i, record(group, "Door" .. i))
	end
	model:AddTag(Config.tag)
	model.Parent = group.whole
end

-- The next place of a group. False when it is full.
local function fill(group: Group): boolean
	local at = group.built + 1
	if at > group.places then
		return false
	end
	group.built = at
	local pose = record(group, "At" .. at)
	if pose then
		person(group, group.number + at, pose, record(group, "Task" .. at), nil)
		return true
	end
	local a, b = record(group, "LaneA"), record(group, "LaneB")
	local long = (b - a).Magnitude
	local speed = 2.4 + group.number % 5 * 0.3
	local share = group.number % 9 / 9
	person(group, group.number + at, CFrame.lookAlong(a:Lerp(b, share), (b - a).Unit), "walk", {
		A = a,
		B = b,
		Width = 1.4,
		At = share * long,
		Speed = speed,
	})
	return true
end

-- Legs, body and head of everyone in the group, standing still.
local function simple(group: Group)
	local folder = Instance.new("Folder")
	folder.Name = "far"
	for i = 1, group.places do
		local pose: any = record(group, "At" .. i)
		if not pose then
			continue
		end
		-- Turned and set off a little, each its own height, so that no group stands like a queue.
		local roll = math.abs(math.sin((group.number + i) * 12.9898) * 43758.5453) % 1
		pose *= CFrame.new((roll - 0.5) * 0.9, 0, (roll * 7 % 1 - 0.5) * 1.4) * CFrame.Angles(
			0,
			(roll * 3 % 1 - 0.5) * 2.4,
			0
		)
		local coats = Config.farCoats
		local coat = coats[(group.number + i * 3) % #coats + 1]
		local drop = if record(group, "Task" .. i) == "sit" then 0.3 else 0
		part(folder, "legs", Vector3.new(1, 1.9, 0.5), pose * CFrame.new(0, 0.95 - drop, 0), { 96, 100, 116 })
		part(folder, "body", Vector3.new(1.55, 1.5, 0.75), pose * CFrame.new(0, 2.65 - drop, 0), coat)
		part(
			folder,
			"head",
			Vector3.new(0.8, 0.8, 0.8),
			pose * CFrame.new(0, 3.8 - drop, 0),
			{ 214, 172, 140 }
		)
	end
	folder.Parent = holder
	group.simple = folder
end

local function empty(group: Group)
	if group.whole then
		group.whole:Destroy()
		group.whole, group.built = nil, 0
	end
end

local function think(camera: Camera)
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local order: { { group: Group, far: number, worth: number } } = {}
	for _, group in groups do
		local to = group.middle - eye
		local far = to.Magnitude
		-- What is looked at comes first; what is beside counts as farther, what is behind much farther.
		local dot = if far > 45 then to.Unit:Dot(look) else 1
		local turned = if dot > 0.5 then 1 elseif dot > 0 then set.aside else set.behind
		-- Those already there are kept a little longer, so that nobody comes and goes at the edge.
		local worth: number = far * turned * (if group.whole then 0.8 else 1)
		table.insert(order, { group = group, far = far, worth = worth })
	end
	table.sort(order, function(a, b)
		return (a.worth :: number) < b.worth
	end)
	table.clear(wanted)
	local whole, figures = 0, 0
	for _, entry in order do
		local group = entry.group
		local reach = if group.whole then set.drop else set.full
		if entry.far <= reach and whole + group.places <= set.most then
			whole += group.places
			if not group.whole then
				local folder = Instance.new("Folder")
				folder.Name = "near"
				folder.Parent = holder
				group.whole, group.built = folder, 0
			end
			table.insert(wanted, group)
		else
			empty(group)
			if entry.far <= set.far and figures + group.places <= set.mostFar then
				figures += group.places
				if not group.simple then
					table.insert(wanted, group)
				end
			elseif group.simple then
				group.simple:Destroy()
				group.simple = nil
			end
		end
	end
	holder:SetAttribute("Whole", whole)
	holder:SetAttribute("Far", figures)
end

local function add(item: Instance)
	local middle = item:GetAttribute("Middle")
	if typeof(middle) ~= "Vector3" then
		return
	end
	local places = 0
	while item:GetAttribute("At" .. (places + 1)) do
		places += 1
	end
	if item:GetAttribute("LaneA") then
		places += 1
	end
	local number = math.floor(math.abs(middle.X * 7 + middle.Z * 13)) % 977
	table.insert(groups, { record = item, middle = middle, number = number, places = places, built = 0 })
end

function Crowd.start()
	holder = Instance.new("Folder")
	holder.Name = "CityCrowd"
	holder.Parent = Workspace
	task.spawn(function()
		local motion = Workspace:WaitForChild("City"):WaitForChild("Motion")
		local records = motion:WaitForChild("Crowd")
		records.ChildAdded:Connect(add)
		for _, item in records:GetChildren() do
			add(item)
		end
	end)
end

function Crowd.step(step: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	waited += step
	if waited >= set.think then
		waited = 0
		think(camera)
	end
	local people, figures = set.buildPerFrame, set.farPerFrame
	for _, group in wanted do
		if group.whole then
			while people > 0 and count(group.whole) < group.places and fill(group) do
				people -= 1
			end
			-- The simple figures leave only when the whole group stands.
			if group.simple and group.built >= group.places then
				group.simple:Destroy()
				group.simple = nil
			end
		elseif figures > 0 and not group.simple then
			figures -= 1
			simple(group)
		end
		if people <= 0 and figures <= 0 then
			break
		end
	end
end

return Crowd
