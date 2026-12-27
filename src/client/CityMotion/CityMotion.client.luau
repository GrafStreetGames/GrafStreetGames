--!strict
-- Moves everything in the map that is tagged CityMotion. Cosmetic and client only: nothing here collides or decides.
-- Values are explained in Config/CityMotion.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityMotion"))
local Group = require("./Group")

local groups: { Group.Group } = {}
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local frame, firstMove, firstGlow = 0, 1, 1

local function add(root: Instance)
	local group = Group.new(root)
	group:start()
	table.insert(groups, group)
end

local function remove(root: Instance)
	for index, group in groups do
		if group.root == root then
			group:stop()
			table.remove(groups, index)
			return
		end
	end
end

CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(remove)
for _, root in CollectionService:GetTagged(Config.tag) do
	add(root)
end

local function isDue(group: Group.Group, index: number, eye: Vector3, look: Vector3): boolean
	local to = group.place - eye
	local far = to.Magnitude
	if far > group.range then
		return false
	end
	local slow = far > Config.near or (far > Config.behind and to:Dot(look) < 0)
	return not slow or (frame + index) % Config.farStep == 0
end

RunService.PreRender:Connect(function()
	local camera = Workspace.CurrentCamera
	local count = #groups
	if not camera or count == 0 then
		return
	end
	debug.profilebegin("CityMotion")
	frame += 1
	table.clear(partList)
	table.clear(cframeList)
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	-- The same clock for everyone, so that all players see the same city.
	local now = Workspace:GetServerTimeNow() % 86400
	local calm = GuiService.ReducedMotionEnabled

	local start = firstMove
	firstMove = 1
	for step = 0, count - 1 do
		local index = (start + step - 1) % count + 1
		local group = groups[index]
		if group.partCount == 0 or not isDue(group, index, eye, look) then
			continue
		end
		if #partList > 0 and #partList + group.partCount > Config.partsPerFrame then
			firstMove = index
			break
		end
		group:move(now, partList, cframeList)
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end

	start = firstGlow
	firstGlow = 1
	local written = 0
	for step = 0, count - 1 do
		local index = (start + step - 1) % count + 1
		local group = groups[index]
		if written > Config.lightsPerFrame then
			firstGlow = index
			break
		end
		if isDue(group, index, eye, look) then
			written += group:glow(now, calm)
		end
	end
	debug.profileend()
end)
