--!strict
-- The small rubble a band breaks into where it strikes. Client only and not solid; it flies, lands and stays.
-- Seeded, so every client throws the same pieces.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)

type Bit =
	{ part: Part, at: number, from: Vector3, speed: Vector3, spin: Vector3, lands: number, rest: CFrame }

local Rubble = {}

-- `heap` holds the boxes of the shards' pieces as they will lie, so lumps come to rest on top of them.
function Rubble.new(
	bands: { TowerModel.Band },
	strikes: { [string]: number },
	ignore: { Instance },
	heap: { { cframe: CFrame, size: Vector3 } }
)
	local folder = Instance.new("Folder")
	folder.Name = "TowerRubble"
	local random = Random.new(Config.seed)

	local standIns = Instance.new("Folder")
	standIns.Name = "TowerRubble_standins"
	for _, box in heap do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanTouch = false
		part.Transparency = 1
		part.Size = box.size
		part.CFrame = box.cframe
		part.Parent = standIns
	end
	standIns.Parent = workspace

	-- The ground under a point: fixed city or heap, never a rail, a cable or a vehicle.
	local function floorUnder(x: number, fromY: number, z: number): number
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		params.RespectCanCollide = true
		local city = workspace:FindFirstChild("City")
		for _ = 1, 12 do
			local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -600, 0), params)
			if not hit then
				break
			end
			local part = hit.Instance
			local size = part.Size
			local fixed = part.Parent == standIns
				or (
					city ~= nil
					and part:IsDescendantOf(city)
					and part.Transparency < 0.9
					and math.min(math.max(size.X, size.Y), math.max(size.Z, size.Y)) >= 3
				)
			if fixed then
				return hit.Position.Y
			end
			params:AddToFilter(part)
		end
		return 0
	end

	local gravity = Config.rubbleGravity
	local bits: { Bit } = {}
	local tones = {
		Color3.fromRGB(128, 122, 114), -- broken slab
		Color3.fromRGB(96, 92, 90),
		Color3.fromRGB(56, 58, 68), -- facade
		Color3.fromRGB(42, 44, 52),
		Color3.fromRGB(140, 86, 66), -- a room
	}
	local function throw(from: Vector3, speed: Vector3, at: number, i: number)
		-- chunky lumps, and every seventh a slab
		local slab = i % 7 == 0
		local size = if slab
			then Vector3.new(random:NextNumber(4, 6), random:NextNumber(1.2, 1.8), random:NextNumber(3, 5))
			else Vector3.new(random:NextNumber(2, 4), random:NextNumber(1.6, 3), random:NextNumber(2, 4))
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Size = size
		part.Material = Enum.Material.Concrete
		part.Color = tones[random:NextInteger(1, #tones)]
		local function place(t: number): Vector3
			return from + speed * t - Vector3.new(0, gravity * t * t / 2, 0)
		end
		-- the floor where it comes down, not where it is after some fixed time
		local floor, lands = 28, 0
		for _ = 1, 3 do
			local rise = math.max(from.Y - floor, 0)
			lands = (speed.Y + math.sqrt(speed.Y * speed.Y + 2 * gravity * rise)) / gravity
			local land = place(lands)
			floor = floorUnder(land.X, math.max(from.Y, floor + 40), land.Z)
		end
		local rise = math.max(from.Y - floor, 0)
		lands = (speed.Y + math.sqrt(speed.Y * speed.Y + 2 * gravity * rise)) / gravity
		local land = place(lands)
		local rest = CFrame.new(land.X, floor + size.Y * 0.42, land.Z)
			* CFrame.Angles(
				random:NextNumber(-0.15, 0.15),
				random:NextNumber(0, math.pi * 2),
				random:NextNumber(-0.15, 0.15)
			)
		part.Parent = folder
		table.insert(bits, {
			part = part,
			at = at,
			from = from,
			speed = speed,
			spin = Vector3.new(random:NextNumber(-5, 5), random:NextNumber(-5, 5), random:NextNumber(-5, 5)),
			lands = lands,
			rest = rest,
		})
	end

	for _, band in bands do
		local at = strikes[band.name]
		local struck = TowerModel.bandCFrame(Config, band, at)
		for i = 1, Config.rubblePerBand do
			local from = struck:PointToWorldSpace(
				Vector3.new(
					random:NextNumber(-1, 1) * band.fall.halfX,
					random:NextNumber(-1, 1) * band.fall.halfY,
					random:NextNumber(-42, 42)
				)
			)
			local speed =
				Vector3.new(random:NextNumber(-26, 16), random:NextNumber(4, 30), random:NextNumber(-22, 22))
			throw(from, speed, at, i)
		end
	end
	-- the storeys crushed under the blades
	for i = 1, Config.rubbleAtCrush do
		local from = Vector3.new(
			random:NextNumber(130, 206),
			random:NextNumber(Config.stumpTop, Config.bandFoot),
			Config.middleZ + random:NextNumber(-42, 42)
		)
		local side = if from.X < 168 then -1 else 1
		local speed =
			Vector3.new(side * random:NextNumber(6, 30), random:NextNumber(0, 14), random:NextNumber(-28, 28))
		throw(from, speed, Config.crushAt + random:NextNumber(0, 1.6), i)
	end
	standIns:Destroy()

	local shown, landed: { [Bit]: boolean } = {}, {}
	local parts: { BasePart } = {}
	local poses: { CFrame } = {}
	return {
		step = function(clock: number)
			table.clear(parts)
			table.clear(poses)
			for _, bit in bits do
				local s = clock - bit.at
				if s < 0 or landed[bit] then
					continue
				end
				if not shown[bit] then
					shown[bit] = true
					bit.part.Transparency = 0
				end
				table.insert(parts, bit.part)
				if s >= bit.lands then
					landed[bit] = true
					table.insert(poses, bit.rest)
				else
					local at = bit.from + bit.speed * s - Vector3.new(0, Config.rubbleGravity * s * s / 2, 0)
					local turn = bit.spin * s
					table.insert(poses, CFrame.new(at) * CFrame.Angles(turn.X, turn.Y, turn.Z))
				end
			end
			if #parts > 0 then
				folder.Parent = workspace
				workspace:BulkMoveTo(parts, poses, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end,
		clear = function()
			folder.Parent = nil
			table.clear(shown)
			table.clear(landed)
			for _, bit in bits do
				bit.part.Transparency = 1
			end
		end,
		start = function()
			for _, bit in bits do
				bit.part.Transparency = 1
			end
		end,
	}
end

return Rubble
