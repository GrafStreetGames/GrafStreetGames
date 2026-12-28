--!strict
-- Server only. Glass: single parts tagged `BreakablePane`, outside any structure. A broken one is hidden and
-- stops colliding instead of being destroyed, so putting it back is trivial.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DestructionBody = require(script.Parent.DestructionBody)
local PaneBox = require(ReplicatedStorage.Shared.PaneBox)

type Saved = { transparency: number, collide: boolean, query: boolean }

local DestructionPanes = {}

local broken: { [BasePart]: Saved } = {}
local send: (string, { [string]: any }) -> () = function(_kind: string, _payload: { [string]: any }) end
local wake: (Vector3, Vector3, Player?) -> () = function(_low: Vector3, _high: Vector3, _by: Player?) end
local count = 0

local function extent(part: BasePart): Vector3
	local c, s = part.CFrame, part.Size / 2
	return Vector3.new(
		math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z,
		math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z,
		math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z
	)
end

function DestructionPanes.start(sender: typeof(send), waker: typeof(wake))
	send, wake = sender, waker
end

function DestructionPanes.shatter(pane: BasePart, player: Player?)
	if broken[pane] then
		return
	end
	broken[pane] = { transparency = pane.Transparency, collide = pane.CanCollide, query = pane.CanQuery }
	DestructionBody.tell(pane, pane.Position, player)
	pane.Transparency, pane.CanCollide, pane.CanQuery = 1, false, false
	count += 1
	send("crumbs", { position = pane.Position, size = pane.Size, mat = "glass", seed = count })
	-- Rubble that lay on it falls.
	local half = extent(pane)
	wake(pane.Position - half, pane.Position + half + Vector3.yAxis * 2, player)
end

local function each(low: Vector3, high: Vector3, fn: (BasePart) -> ())
	for _, pane in CollectionService:GetTagged("BreakablePane") do
		if pane:IsA("BasePart") and not broken[pane] and pane:IsDescendantOf(workspace) then
			-- In the pane's own space, so that the box round a turned pane does not count as the pane.
			if PaneBox.touches(pane.CFrame, pane.Size, low, high) then
				fn(pane)
			end
		end
	end
end

-- Breaks every pane that overlaps the box, and returns how many did.
function DestructionPanes.breakIn(low: Vector3, high: Vector3, player: Player?): number
	local n = 0
	each(low, high, function(pane: BasePart)
		n += 1
		DestructionPanes.shatter(pane, player)
	end)
	return n
end

function DestructionPanes.blast(position: Vector3, radius: number, player: Player?)
	local reach = Vector3.one * radius
	each(position - reach, position + reach, function(pane: BasePart)
		local at = pane.CFrame:PointToObjectSpace(position)
		local half = pane.Size / 2
		if (at - at:Max(-half):Min(half)).Magnitude <= radius then
			DestructionPanes.shatter(pane, player)
		end
	end)
end

function DestructionPanes.reset()
	for pane, saved in broken do
		pane.Transparency, pane.CanCollide, pane.CanQuery = saved.transparency, saved.collide, saved.query
	end
	table.clear(broken)
end

return DestructionPanes
