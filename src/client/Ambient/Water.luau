--!strict
-- Rain water standing on the plaza. Terrain water is the one surface on which the engine mirrors the real scene
-- (graphics level 8 and up; below that it mirrors the sky). Client only and a hand deep: nobody swims in it.
-- Its look (colour, waves, mirror strength) is set on Workspace.Terrain in default.project.json.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Ambient"))

local CELL = 4 -- the terrain grid
local rule = Config.puddles

local Water = {}

-- Height of the water at (x, z), or nil on dry ground. Shallow and wavy towards the rim.
local function level(x: number, z: number): number?
	local best: number? = nil
	for index, spot in rule.spots do
		local u, v = (x - spot[1]) / spot[3], (z - spot[2]) / spot[4]
		local turn = math.atan2(v, u)
		local rim = 1 + 0.16 * math.sin(turn * 3 + index * 2) + 0.1 * math.sin(turn * 5 + index)
		local out = math.sqrt(u * u + v * v) / rim
		if out < 1 then
			local height = rule.top - rule.fall * math.max(0, out - rule.flat) / (1 - rule.flat)
			best = math.max(best or -math.huge, height)
		end
	end
	return best
end

function Water.fill()
	local terrain = Workspace.Terrain
	for _, spot in rule.spots do
		local west, north = (spot[1] - spot[3] * 1.3) // CELL, (spot[2] - spot[4] * 1.3) // CELL
		local east, south = (spot[1] + spot[3] * 1.3) // CELL, (spot[2] + spot[4] * 1.3) // CELL
		for column = west, east do
			for row = north, south do
				local x, z = (column + 0.5) * CELL, (row + 0.5) * CELL
				local top = level(x, z)
				if top then
					local high = top + rule.depth
					local middle = CFrame.new(x, top - high / 2, z)
					terrain:FillBlock(middle, Vector3.new(CELL, high, CELL), Enum.Material.Water)
				end
			end
		end
	end
end

return Water
