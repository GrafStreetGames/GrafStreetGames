--!strict
-- Reads the cut-up tower (built by tools/destruction/tower) the same way on server, client and recorder.
local TowerFall = require(script.Parent.TowerFall)

export type Shard = {
	name: string,
	model: Model,
	offset: CFrame, -- the solid box's middle, from the band's middle
	size: Vector3, -- zero when nothing in the shard is solid
}
-- `frame` is the building's own: a band's `fall` and `z` are in it.
export type Band = { name: string, fall: TowerFall.Band, z: number, frame: CFrame, shards: { Shard } }

local TowerModel = {}

export type Solid = { at: CFrame, size: Vector3 } -- `at` from the shard's solid middle

-- The band's middle as built.
function TowerModel.base(band: Band): CFrame
	return band.frame * CFrame.new(band.fall.x, band.fall.y, band.z)
end

-- The parts of a shard that stop players and bullets: what the recorder drops and what lies in the heap.
function TowerModel.solids(config: any, band: Band, shard: Shard): { Solid }
	local base = TowerModel.base(band)
	local out = {}
	for _, part in shard.model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part:GetAttribute("Bit") ~= true
			and part.Transparency < 0.9
			and part.Material ~= Enum.Material.Neon
			and part.Name ~= "fin"
			and part.Size.X * part.Size.Y * part.Size.Z >= config.solidVolume
		then
			table.insert(
				out,
				{ at = shard.offset:Inverse() * base:ToObjectSpace(part.CFrame), size = part.Size }
			)
		end
	end
	return out
end

function TowerModel.read(tower: Instance): { Band }
	local bands = {}
	local own = (tower:GetAttribute("Frame") :: CFrame?) or CFrame.identity
	for _, child in tower:GetChildren() do
		local middle = child:GetAttribute("Middle") :: Vector3?
		local half = child:GetAttribute("Half") :: Vector3?
		if not middle or not half then
			continue
		end
		local band: Band = {
			name = child.Name,
			z = middle.Z,
			frame = own,
			fall = {
				side = if string.sub(child.Name, 1, 1) == "W" then "W" else "E",
				index = tonumber(string.sub(child.Name, 2)) :: number,
				x = middle.X,
				y = middle.Y,
				halfX = half.X,
				halfY = half.Y,
			},
			shards = {},
		}
		for _, shard in child:GetChildren() do
			local at = shard:GetAttribute("At") :: Vector3?
			table.insert(band.shards, {
				name = shard.Name,
				model = shard :: Model,
				offset = CFrame.new((at or middle) - middle),
				size = (shard:GetAttribute("Size") :: Vector3?) or Vector3.zero,
			})
		end
		table.sort(band.shards, function(a: Shard, b: Shard)
			return a.name < b.name
		end)
		table.insert(bands, band)
	end
	table.sort(bands, function(a: Band, b: Band)
		return a.name < b.name
	end)
	return bands
end

function TowerModel.bandCFrame(config: any, band: Band, time: number): CFrame
	local pose = TowerFall.pose(config, band.fall, time)
	return band.frame * CFrame.new(pose.x, pose.y, band.z) * CFrame.Angles(0, 0, math.rad(pose.angle))
end

return TowerModel
