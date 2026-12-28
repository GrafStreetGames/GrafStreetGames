--!strict
-- Does a box along the world's axes overlap a part that may be turned? Pure, so Lune tests it.
local PaneBox = {}

-- `cframe` and `size` are the part's; `low` and `high` the corners of the other box. Touching faces do not count.
function PaneBox.touches(cframe: CFrame, size: Vector3, low: Vector3, high: Vector3): boolean
	local half, other = size / 2, (high - low) / 2
	local apart = cframe.Position - (low + high) / 2
	local mine = { cframe.RightVector, cframe.UpVector, cframe.LookVector }
	local world = { Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1) }
	-- Separating axis test: the faces of both boxes and every pair of their edges.
	local function separates(axis: Vector3): boolean
		if axis.Magnitude < 1e-4 then
			return false
		end
		local n = axis.Unit
		local span = math.abs(mine[1]:Dot(n)) * half.X
			+ math.abs(mine[2]:Dot(n)) * half.Y
			+ math.abs(mine[3]:Dot(n)) * half.Z
			+ math.abs(n.X) * other.X
			+ math.abs(n.Y) * other.Y
			+ math.abs(n.Z) * other.Z
		return math.abs(apart:Dot(n)) >= span - 1e-6
	end
	for i = 1, 3 do
		if separates(mine[i]) or separates(world[i]) then
			return false
		end
		for j = 1, 3 do
			if separates(mine[i]:Cross(world[j])) then
				return false
			end
		end
	end
	return true
end

return PaneBox
