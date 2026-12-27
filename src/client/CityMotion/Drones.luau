--!strict
-- Delivery drones with a parcel, flying the loops of City/Motion/Drones above the streets. Built and flown on the
-- client, only near the camera. Cosmetic: nothing here can be touched or hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityMotion"))
local Path = require("../Ambient/Path")
local set = Config.drones

type Drone = {
	path: Path.Path,
	y: number,
	at: number,
	speed: number,
	parts: { BasePart },
	offsets: { CFrame },
	rotors: { [number]: number }, -- which of the parts turn, and which way
}

local drones: { Drone } = {}
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local frame = 0

local SHELL = { Color3.fromRGB(232, 232, 236), Color3.fromRGB(236, 186, 84), Color3.fromRGB(86, 176, 172) }
local DARK = Color3.fromRGB(44, 50, 64)
local PARCEL = Color3.fromRGB(176, 130, 84)
local LAMP = Color3.fromRGB(255, 222, 150)

local Drones = {}

local function build(folder: Instance, drone: Drone, number: number)
	local function part(
		size: Vector3,
		offset: CFrame,
		colour: Color3,
		material: Enum.Material?,
		turn: number?
	)
		local p = Instance.new("Part")
		p.Name = "drone"
		p.Anchored, p.Locked = true, true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		p.Material = material or Enum.Material.SmoothPlastic
		p.Color = colour
		p.Size = size
		p.CFrame = offset
		p.Parent = folder
		table.insert(drone.parts, p)
		table.insert(drone.offsets, offset)
		if turn then
			drone.rotors[#drone.parts] = turn
		end
	end
	local shell = SHELL[number % #SHELL + 1]
	part(Vector3.new(2, 0.9, 3), CFrame.new(), shell)
	part(Vector3.new(1.3, 0.4, 1.7), CFrame.new(0, 0.62, 0.2), DARK)
	part(Vector3.new(1.5, 1.2, 1.5), CFrame.new(0, -1.35, 0), PARCEL, Enum.Material.WoodPlanks)
	part(Vector3.new(1.56, 0.24, 1.56), CFrame.new(0, -1.2, 0), shell)
	part(Vector3.new(0.9, 0.24, 0.14), CFrame.new(0, 0, -1.56), LAMP, Enum.Material.Neon)
	part(
		Vector3.new(0.9, 0.18, 0.14),
		CFrame.new(0, 0, 1.56),
		Color3.fromRGB(255, 104, 84),
		Enum.Material.Neon
	)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(Vector3.new(1.1, 0.2, 0.3), CFrame.new(x * 1.45, 0.2, z * 1.1), DARK)
			local hub = CFrame.new(x * 2.1, 0.5, z * 1.1)
			part(Vector3.new(1.9, 0.1, 0.24), hub, DARK, nil, x * z)
		end
	end
end

local function add(record: Instance, folder: Instance)
	local points: { { number } } = {}
	local y = 0
	while true do
		local p = record:GetAttribute("P" .. (#points + 1))
		if typeof(p) ~= "Vector3" then
			break
		end
		table.insert(points, { p.X, p.Z })
		y = p.Y
	end
	if #points < 3 then
		return
	end
	table.insert(points, points[1])
	local path = Path.new(points, 4)
	local many = (record:GetAttribute("Drones") or 3) :: number
	for i = 1, many do
		local number = #drones + 1
		local drone: Drone = {
			path = path,
			y = y,
			at = path.length * (i - 1) / many,
			speed = 15 + number % 4 * 2.5,
			parts = {},
			offsets = {},
			rotors = {},
		}
		build(folder, drone, number)
		table.insert(drones, drone)
	end
end

function Drones.start()
	task.spawn(function()
		local motion = Workspace:WaitForChild("City"):WaitForChild("Motion")
		local records = motion:WaitForChild("Drones")
		local folder = Instance.new("Folder")
		folder.Name = "CityDrones"
		folder.Parent = Workspace
		records.ChildAdded:Connect(function(record)
			add(record, folder)
		end)
		for _, record in records:GetChildren() do
			add(record, folder)
		end
	end)
end

function Drones.step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	frame += 1
	table.clear(partList)
	table.clear(cframeList)
	local eye = camera.CFrame.Position
	-- One clock for everyone.
	local now = Workspace:GetServerTimeNow() % 86400
	local turn = now / set.rotorSeconds * 2 * math.pi
	for number, drone in drones do
		local x, z, dx, dz = Path.at(drone.path, drone.at + drone.speed * now)
		local far = (Vector3.new(x, drone.y, z) - eye).Magnitude
		if far > set.range or (far > set.near and (frame + number) % Config.farStep ~= 0) then
			continue
		end
		local bob = math.sin(now * 2.3 + number * 1.9) * set.bob
		local whole = CFrame.lookAlong(Vector3.new(x, drone.y + bob, z), Vector3.new(dx, 0, dz))
			* CFrame.Angles(math.rad(-7), 0, 0)
		for i, part in drone.parts do
			local offset = drone.offsets[i]
			local spin = drone.rotors[i]
			if spin then
				offset *= CFrame.Angles(0, turn * spin + i, 0)
			end
			table.insert(partList, part)
			table.insert(cframeList, whole * offset)
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Drones
