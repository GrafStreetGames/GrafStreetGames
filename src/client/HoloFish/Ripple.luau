--!strict
--!native
--!optimize 2
-- A bullet through the fish makes its voxels spread for a moment. Reads the shot attributes the simulation already
-- publishes, as CityMotion/Gunfire does; client only, it decides nothing.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Body = require("./Body")

local Ripple = {}

local hits: { { at: Vector3, born: number } } = {}
local seen: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- Where a shot passed through the fish, or nil: the ray against the spine, then one raycast to see that it got there.
local function through(
	config: any,
	frames: { Body.Frame },
	origin: Vector3,
	way: Vector3,
	own: Instance
): Vector3?
	local ripple = config.ripple
	local best: number?
	for _, frame in frames do
		local p = frame.cf.Position
		local along = (p - origin):Dot(way)
		if along > 0 and along < ripple.range and (origin + way * along - p).Magnitude < ripple.near then
			best = math.min(best or math.huge, along)
		end
	end
	if not best then
		return nil
	end
	params.FilterDescendantsInstances = { own }
	local blocked = Workspace:Raycast(origin, way * math.max(0, best - 2), params)
	return if blocked then nil else origin + way * best
end

function Ripple.step(config: any, frames: { Body.Frame }, clock: number)
	local ripple = config.ripple
	for index = #hits, 1, -1 do
		if clock - hits[index].born > ripple.long then
			table.remove(hits, index)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid then
			continue
		end
		local shot = humanoid:GetAttribute("CombatShot")
		if typeof(shot) ~= "number" then
			continue
		end
		local before = seen[player]
		seen[player] = shot
		if before == nil or shot <= before or #hits >= ripple.most then
			continue
		end
		local origin = humanoid:GetAttribute("CombatShotOrigin")
		local way = humanoid:GetAttribute("CombatShotDirection")
		if typeof(origin) ~= "Vector3" or typeof(way) ~= "Vector3" or way.Magnitude < 0.1 then
			continue
		end
		local at = through(config, frames, origin, way.Unit, character)
		if at then
			table.insert(hits, { at = at, born = clock })
		end
	end
end

function Ripple.busy(): boolean
	return #hits > 0
end

function Ripple.offset(config: any, p: Vector3, clock: number): Vector3
	local ripple = config.ripple
	local sum = Vector3.zero
	for _, hit in hits do
		local away = p - hit.at
		local far = away.Magnitude
		if far < ripple.reach and far > 0.01 then
			local left = math.max(0, 1 - (clock - hit.born) / ripple.long)
			sum += away / far * (ripple.push * left * (1 - far / ripple.reach))
		end
	end
	return sum
end

return Ripple
