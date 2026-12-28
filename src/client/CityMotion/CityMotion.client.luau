--!strict
-- Moves everything in the map that is tagged CityMotion. Cosmetic and client only: nothing here collides or decides.
-- Values are explained in Config/CityMotion.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ambience = require("./Ambience")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityMotion"))
local Drones = require("./Drones")
local Group = require("./Group")
local Shuttles = require("./Shuttles")
local Sky = require("./Sky")

local groups: { Group.Group } = {}
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}
local frame, firstMove, firstNear, firstGlow = 0, 1, 1, 1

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

Shuttles.start()
Ambience.start()
-- The drones and the sky craft fly on today's map's paths; the other map has its own switched off.
local off = require(ReplicatedStorage.Shared.Config.Maps.Current).Off
if not off.Drones then
	Drones.start()
end
if not off.Sky then
	Sky.start()
end

-- Average script time of a frame in milliseconds, written on the script once a second, to be read while testing.
local spent, frames, since = 0, 0, os.clock()

local function move()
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

	-- What is near goes first, what is far shares the room that is left. Both go round robin, within the limits.
	local function isNear(group: Group.Group): boolean
		return (group.place - eye).Magnitude <= math.min(Config.near, group.range)
	end
	local function share(first: number, near: boolean, most: number): number
		for step = 0, count - 1 do
			local index = (first + step - 1) % count + 1
			local group = groups[index]
			if
				group.partCount == 0
				or isNear(group) ~= near
				or not (near or isDue(group, index, eye, look))
			then
				continue
			end
			if #partList > 0 and #partList + group.partCount > most then
				return index
			end
			group:move(now, partList, cframeList)
		end
		return 1
	end
	firstNear = share(firstNear, true, Config.nearParts)
	firstMove = share(firstMove, false, Config.partsPerFrame)
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local start = firstGlow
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
end

RunService.PreRender:Connect(function(step: number)
	local before = os.clock()
	move()
	debug.profilebegin("CityLife")
	Shuttles.step()
	Drones.step()
	Sky.step(step)
	Ambience.step(step)
	debug.profileend()
	spent += os.clock() - before
	frames += 1
	if os.clock() - since >= 1 then
		script:SetAttribute("Milliseconds", spent / frames * 1000)
		script:SetAttribute("Frames", frames / (os.clock() - since))
		spent, frames, since = 0, 0, os.clock()
	end
end)
