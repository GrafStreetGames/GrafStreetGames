--!strict
-- The small rubble a band breaks into where it strikes. Client only and not solid; it flies, lands and stays.
-- Seeded, so every client throws the same pieces.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.TowerCollapse)
local TowerModel = require(ReplicatedStorage.Shared.Destruction.TowerModel)

type Bit =
	{ part: Part, at: number, from: Vector3, speed: Vector3, spin: Vector3, lands: number, rest: CFrame }

local Rubble = {}

function Rubble.new(bands: { TowerModel.Band }, strikes: { [string]: number }, ignore: { Instance })
	local folder = Instance.new("Folder")
	folder.Name = "TowerRubble"
	local random = Random.new(Config.seed)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local bits: { Bit } = {}
	for _, band in bands do
		local at = strikes[band.name]
		local struck = TowerModel.bandCFrame(Config, band, at)
		for i = 1, Config.rubblePerBand do
			local out = Vector3.new(
				random:NextNumber(-1, 1) * band.fall.halfX,
				random:NextNumber(-1, 1) * band.fall.halfY,
				random:NextNumber(-42, 42)
			)
			local from = struck:PointToWorldSpace(out)
			-- mostly small lumps, a few slabs
			local big = i % 9 == 0
			local size = Vector3.new(
				random:NextNumber(1, 3) * (if big then 2 else 1),
				random:NextNumber(0.8, 2),
				random:NextNumber(1, 3.5) * (if big then 1.6 else 1)
			)
			local part = Instance.new("Part")
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Size = size
			part.Material = if i % 4 == 0 then Enum.Material.Slate else Enum.Material.Concrete
			local tone = random:NextInteger(1, 3)
			part.Color = if tone == 1
				then Color3.fromRGB(122, 116, 112)
				elseif tone == 2 then Color3.fromRGB(78, 80, 90)
				else Color3.fromRGB(48, 50, 60)
			local speed =
				Vector3.new(random:NextNumber(-34, 14), random:NextNumber(4, 38), random:NextNumber(-22, 22))
			local gravity = Config.rubbleGravity
			local function place(s: number): Vector3
				return from + speed * s - Vector3.new(0, gravity * s * s / 2, 0)
			end
			local down = workspace:Raycast(
				Vector3.new(place(2).X, from.Y + 30, place(2).Z),
				Vector3.new(0, -300, 0),
				params
			)
			local floor = if down then down.Position.Y else 28
			local rise = math.max(from.Y - floor, 0)
			local lands = (speed.Y + math.sqrt(speed.Y * speed.Y + 2 * gravity * rise)) / gravity
			local land = place(lands)
			local rest = CFrame.new(land.X, floor + size.Y * 0.4, land.Z)
				* CFrame.Angles(
					random:NextNumber(-0.3, 0.3),
					random:NextNumber(0, math.pi * 2),
					random:NextNumber(-0.3, 0.3)
				)
			part.Parent = folder
			table.insert(bits, {
				part = part,
				at = at,
				from = from,
				speed = speed,
				spin = Vector3.new(
					random:NextNumber(-6, 6),
					random:NextNumber(-6, 6),
					random:NextNumber(-6, 6)
				),
				lands = lands,
				rest = rest,
			})
		end
	end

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
