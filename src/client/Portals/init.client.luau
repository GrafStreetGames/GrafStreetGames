--!strict
-- Everything a player sees of portals: their look, the view through them, the camera turn and the refusal cue.
-- Cosmetic only. It reads Workspace.Portals and the root part's attributes, and never changes them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraTurn = require(script.CameraTurn)
local PortalEnergy = require(script.PortalEnergy)
local PortalLook = require(script.PortalLook)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalSurface = require(ReplicatedStorage.Shared.Config.PortalSurface)
local PortalView = require(ReplicatedStorage.Shared.Config.PortalView)
local PortalWindow = require(script.PortalWindow)
local Projection = require(script.Projection)
local RefusedCue = require(script.RefusedCue)
local SceneCopy = require(script.SceneCopy)
local ViewLighting = require(script.ViewLighting)

type Shown = {
	look: PortalLook.PortalLook,
	slot: PortalEnergy.Slot,
	count: any, -- PlacedCount when it appeared
	cframe: CFrame,
	size: Vector2,
	openness: number, -- 0 closed, 1 open
	scale: number, -- how wide it is now, as a part of its full width
	cover: number, -- how solid the disc is, which hides that there is no view yet
	host: BasePart?, -- the shuttle panel it rides, and where on it
	ride: CFrame,
}
type Candidate = {
	portal: PortalRegistry.PlacedPortal,
	exit: PortalRegistry.PlacedPortal,
	exitPart: BasePart,
	sight: Projection.Sight?, -- nil while out of sight
	distance: number,
	rank: number, -- the lowest get a window
}

local folder = Instance.new("Folder")
folder.Name = "PortalVisuals"
folder.Parent = workspace

local windows: { PortalWindow.PortalWindow } = {}
local viewports: { ViewportFrame } = {}
for index = 1, PortalView.MaxLiveViews do
	windows[index] = PortalWindow.new(folder)
	viewports[index] = windows[index].viewport
end
local scene = if #windows > 0 then SceneCopy.new(viewports) else nil -- none are copied when views are off

local shown: { [BasePart]: Shown } = {}
local frame = 0
local closing: { Shown } = {}
local assigned: { BasePart | false } = table.create(#windows, false) -- which portal each window is showing

-- The server's answer can differ from a predicted placement by rounding. That is not a new portal.
local SAME_PLACE = 1e-3
-- Further than the disc stands off the wall, plus what a fast player covers in a frame.
local PASSING_DEPTH = 3

local SIGHT_POINTS = {
	Vector2.zero,
	Vector2.new(-0.65, -0.65),
	Vector2.new(0.65, -0.65),
	Vector2.new(0.65, 0.65),
	Vector2.new(-0.65, 0.65),
}
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude

local function smooth(value: number): number
	return value * value * (3 - 2 * value)
end

-- Bursts out from the centre, springs a little past full size and settles, with a flash that fades behind it.
local function open(visual: Shown)
	local burst = smooth(math.clamp(visual.openness * 1.7, 0, 1))
	local spring = math.sin(math.clamp(visual.openness * 1.7 - 0.7, 0, 1) * math.pi) * PortalView.Overshoot
	visual.scale = burst + spring
	local flare = if visual.openness < 0 then 0 else 1 - visual.openness
	visual.look.place(visual.cframe, visual.size, visual.scale, flare)
end

-- Keeps one look per placed portal. A portal that moved closes where it was and opens again at the new place.
local function updateLooks(portals: { PortalRegistry.PlacedPortal }, deltaTime: number)
	local present: { [BasePart]: PortalRegistry.PlacedPortal } = {}
	for _, portal in portals do
		present[portal.part] = portal
	end
	for part, visual in shown do
		local portal = present[part]
		-- One that rides a shuttle moves all the time, so only a new placement closes it.
		local moved = portal ~= nil
			and (
				portal.part:GetAttribute("PlacedCount") ~= visual.count
				or (not portal.host and not portal.cframe:FuzzyEq(visual.cframe, SAME_PLACE))
			)
		if not portal or moved then
			visual.look.setCover(1)
			table.insert(closing, visual)
			shown[part] = nil
		end
	end
	for part, portal in present do
		local visual = shown[part]
		if not visual then
			local slot: PortalEnergy.Slot = if part:GetAttribute("Slot") == "B" then "B" else "A"
			local look = PortalLook.new(slot, folder)
			visual = {
				look = look,
				slot = slot,
				count = part:GetAttribute("PlacedCount"),
				cframe = portal.cframe,
				size = portal.size,
				-- Below 0 while the shot is still on its way.
				openness = -PortalView.ShotTime / PortalView.OpenTime,
				scale = 0,
				cover = 1,
				host = portal.host,
				ride = CFrame.identity,
			}
			shown[part] = visual
		end
		if portal.host then
			visual.cframe = portal.cframe
			visual.host, visual.ride = portal.host, portal.host.CFrame:ToObjectSpace(portal.cframe)
			visual.look.place(portal.cframe, portal.size, visual.scale, 0)
		end
		if visual.openness < 1 then
			visual.openness = math.min(1, visual.openness + deltaTime / PortalView.OpenTime)
			open(visual)
		end
	end
	for index = #closing, 1, -1 do
		local visual = closing[index]
		visual.openness -= deltaTime / PortalView.CloseTime
		-- A shuttle flies on while its old disc closes.
		if visual.host then
			visual.cframe = visual.host.CFrame * visual.ride
		end
		if visual.openness > 0 then
			visual.look.place(visual.cframe, visual.size, smooth(math.max(visual.openness, 0)), 0)
		else
			visual.look.model:Destroy()
			table.remove(closing, index)
		end
	end
end

-- Whether a corner or the centre of the visible part of the opening is in plain sight.
local function inSight(eye: Vector3, entry: CFrame, sight: Projection.Sight): boolean
	for _, corner in SIGHT_POINTS do
		local at = sight.center + sight.half * corner
		local target = entry * Vector3.new(at.X, at.Y, -0.1)
		local hit = workspace:Raycast(eye, target - eye, sightParams)
		if not hit or hit.Instance.Transparency > 0 then
			return true
		end
	end
	return false
end

local function findCandidates(portals: { PortalRegistry.PlacedPortal }, camera: Camera): { Candidate }
	local eye = camera.CFrame.Position
	local height = math.tan(math.rad(camera.FieldOfView / 2))
	local tangent = Vector2.new(height * camera.ViewportSize.X / camera.ViewportSize.Y, height)
	local ignored: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	sightParams.FilterDescendantsInstances = ignored

	local candidates: { Candidate } = {}
	for _, portal in portals do
		local exit = portal.exit
		local visual = shown[portal.part]
		if not exit or not visual then
			continue
		end
		local size = portal.size * visual.scale
		local distance = (portal.cframe.Position - eye).Magnitude
		-- A little further than needed, because the disc takes a moment to cover the view again.
		local sight = if distance < PortalView.MaxLiveDistance * 1.1
			then Projection.sight(portal.cframe, size, camera.CFrame, tangent)
			else nil
		if sight and not inSight(eye, portal.cframe, sight) then
			sight = nil
		end
		-- Portals out of sight take the windows left over, so their view is ready when the player turns round.
		local rank = if sight then distance else distance + 1e6
		if table.find(assigned, portal.part) then
			rank *= PortalView.LiveBias
		end
		table.insert(candidates, {
			portal = portal,
			exit = exit :: PortalRegistry.PlacedPortal,
			exitPart = (exit :: PortalRegistry.PlacedPortal).part,
			sight = sight,
			distance = distance,
			rank = rank,
		})
	end
	table.sort(candidates, function(a: Candidate, b: Candidate)
		return a.rank < b.rank
	end)
	return candidates
end

-- Whether the eye is coming out through an opening. On the way in the disc stays, or it would bare the wall: the frames
-- drawn from the other side take over before the eye reaches it.
local function isComingOut(portal: PortalRegistry.PlacedPortal, camera: CFrame): boolean
	local at = portal.cframe:PointToObjectSpace(camera.Position)
	return (at.Z > 0 or camera.LookVector:Dot(portal.cframe.LookVector) > 0)
		and math.abs(at.Z) < PASSING_DEPTH
		and (at.X / portal.size.X) ^ 2 + (at.Y / portal.size.Y) ^ 2 < 0.25
end

local function updateWindows(portals: { PortalRegistry.PlacedPortal }, deltaTime: number)
	if not scene then
		return
	end
	local chosen: { [BasePart]: Candidate } = {}
	local count, riding = 0, 0
	for _, candidate in findCandidates(portals, workspace.CurrentCamera) do
		if count >= #windows then
			break
		end
		-- A view from a flying exit costs more, so only so many are live.
		if candidate.exit.host then
			if riding >= PortalView.MaxRidingViews then
				continue
			end
			riding += 1
		end
		count += 1
		chosen[candidate.portal.part] = candidate
	end

	-- Portals that already have a window keep it; new ones take whatever is free.
	local free: { number } = {}
	local waiting = table.clone(chosen)
	for index = 1, #windows do
		local part = assigned[index]
		if part and chosen[part] then
			waiting[part] = nil
		else
			assigned[index] = false
			table.insert(free, index)
		end
	end
	for part in waiting do
		assigned[table.remove(free) :: number] = part
	end

	local clear: { [BasePart]: boolean } = {}
	for index, window in windows do
		local part = assigned[index]
		local candidate = if part then chosen[part] else nil
		if part and candidate then
			local exitLook = shown[candidate.exitPart]
			scene:look(
				index,
				candidate.exit.cframe,
				candidate.portal.cframe.Position,
				if exitLook then exitLook.look.model else nil,
				candidate.exit.host ~= nil,
				candidate.portal.host ~= nil
			)
			local camera = workspace.CurrentCamera
			local through = PortalMath.transform(candidate.portal.cframe, candidate.exit.cframe)
			scene:setSeen(
				index,
				candidate.sight ~= nil,
				through * camera.CFrame.Position,
				candidate.portal.size,
				camera.ViewportSize.Y / 2 / math.tan(math.rad(camera.FieldOfView / 2))
			)
			local isReady = scene:isReady(index)
			clear[part] = isReady and candidate.distance < PortalView.MaxLiveDistance
			if isReady and candidate.sight then
				ViewLighting.apply(window.viewport, candidate.exit.cframe)
				window.show(candidate.portal.cframe, candidate.exit.cframe, candidate.sight)
				scene:follow(index)
				continue
			end
		end
		window.hide()
	end
	for part, visual in shown do
		local step = deltaTime / PortalView.CoverTime
		visual.cover = math.clamp(visual.cover + (if clear[part] then -step else step), 0, 1)
		visual.look.setCover(visual.cover)
	end
	-- A player comes out through the exit's disc, which has no window when other portals took them all.
	for _, portal in portals do
		local visual = shown[portal.part]
		if portal.exit and visual and isComingOut(portal, workspace.CurrentCamera.CFrame) then
			visual.cover = 0
			visual.look.setCover(0)
		end
	end
end

-- Which ends, A or B, may be on the screen. Moving the energy of one that isn't would cost as much as of one that is.
local RING_RADIUS = 9 -- with its licks
local function endsInFront(): { [string]: boolean }
	local camera = workspace.CurrentCamera
	local up = math.tan(math.rad(camera.FieldOfView / 2))
	local corner = up * math.sqrt(1 + (camera.ViewportSize.X / camera.ViewportSize.Y) ^ 2)
	local seen: { [string]: boolean } = {}
	local function look(visual: Shown)
		local at = camera.CFrame:PointToObjectSpace(visual.cframe.Position)
		local ahead = RING_RADIUS - at.Z
		if ahead > 0 and Vector2.new(at.X, at.Y).Magnitude < ahead * corner + RING_RADIUS then
			seen[visual.slot] = true
		end
	end
	for _, visual in shown do
		look(visual)
	end
	for _, visual in closing do
		look(visual)
	end
	return seen
end

RunService:BindToRenderStep("PortalCameraTurn", Enum.RenderPriority.Camera.Value - 1, CameraTurn.update)
-- After the weapons (Camera + 2), which add recoil, sample the aim and pose the first-person model.
RunService:BindToRenderStep("PortalEye", Enum.RenderPriority.Camera.Value + 3, CameraTurn.carryEye)
-- Last, so the view uses the camera's final position for this frame.
RunService:BindToRenderStep("PortalView", Enum.RenderPriority.Last.Value, function(deltaTime: number)
	local portals = PortalRegistry.getPlaced()
	updateLooks(portals, deltaTime)
	updateWindows(portals, deltaTime)
	-- The outlines move only while a portal is on screen, and half as often when all of them are far.
	local camera = workspace.CurrentCamera
	local nearest = if #closing > 0 then 0 else math.huge
	for _, visual in shown do
		local point, onScreen = camera:WorldToViewportPoint(visual.cframe.Position)
		-- Close up, the middle can be off screen while the rim is on it.
		local away = (visual.cframe.Position - camera.CFrame.Position).Magnitude
		if away < visual.size.Y or (onScreen and point.Z > 0) then
			nearest = math.min(nearest, away)
		end
	end
	frame += 1
	if nearest < PortalSurface.FULL_RATE_DISTANCE or (nearest < math.huge and frame % 2 == 0) then
		local hasDiscs = #closing > 0
		for _, visual in shown do
			hasDiscs = hasDiscs or visual.cover > 0
		end
		PortalLook.animate(os.clock(), endsInFront(), hasDiscs)
	end
	RefusedCue.update()
end)
