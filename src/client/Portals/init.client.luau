--!strict
-- Everything a player sees of portals: their look, the view through them, the camera turn and the refusal cue.
-- Cosmetic only. It reads Workspace.Portals and the root part's attributes, and never changes them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraTurn = require(script.CameraTurn)
local PortalLook = require(script.PortalLook)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalView = require(ReplicatedStorage.Shared.Config.PortalView)
local PortalWindow = require(script.PortalWindow)
local Projection = require(script.Projection)
local RefusedCue = require(script.RefusedCue)
local SceneCopy = require(script.SceneCopy)
local ViewLighting = require(script.ViewLighting)

type Shown = {
	look: PortalLook.PortalLook,
	cframe: CFrame,
	size: Vector2,
	openness: number, -- 0 closed, 1 open
}
type Candidate = {
	portal: PortalRegistry.PlacedPortal,
	exit: PortalMath.Portal,
	sight: Projection.Sight,
	distance: number,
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
local closing: { Shown } = {}
local assigned: { BasePart | false } = table.create(#windows, false) -- which portal each window is showing

-- The server's answer can differ from a predicted placement by rounding. That is not a new portal.
local SAME_PLACE = 1e-3

local SIGHT_POINTS = {
	Vector2.zero,
	Vector2.new(-0.95, -0.95),
	Vector2.new(0.95, -0.95),
	Vector2.new(0.95, 0.95),
	Vector2.new(-0.95, 0.95),
}
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude

-- The opening grows sideways from its centre line.
local function resize(visual: Shown)
	visual.look.resize(visual.cframe, Vector2.new(visual.size.X * visual.openness, visual.size.Y))
end

-- Keeps one look per placed portal. A portal that moved closes where it was and opens again at the new place.
local function updateLooks(portals: { PortalRegistry.PlacedPortal }, deltaTime: number)
	local present: { [BasePart]: PortalRegistry.PlacedPortal } = {}
	for _, portal in portals do
		present[portal.part] = portal
	end
	for part, visual in shown do
		local portal = present[part]
		if not portal or not portal.cframe:FuzzyEq(visual.cframe, SAME_PLACE) then
			visual.look.setSurfaceHidden(false)
			table.insert(closing, visual)
			shown[part] = nil
		end
	end
	for part, portal in present do
		local visual = shown[part]
		if not visual then
			local slot: PortalLook.Slot = if part:GetAttribute("Slot") == "B" then "B" else "A"
			local look = PortalLook.new(slot, folder)
			visual = { look = look, cframe = portal.cframe, size = portal.size, openness = 0 }
			shown[part] = visual
		end
		visual.look.setLinked(portal.exit ~= nil)
		if visual.openness < 1 then
			visual.openness = math.min(1, visual.openness + deltaTime / PortalView.OpenTime)
			resize(visual)
		end
	end
	for index = #closing, 1, -1 do
		local visual = closing[index]
		visual.openness -= deltaTime / PortalView.CloseTime
		if visual.openness > 0 then
			resize(visual)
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
		local target = entry * Vector3.new(at.X, at.Y, -PortalView.FrameDepth)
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
		local size = Vector2.new(portal.size.X * visual.openness, portal.size.Y)
		local distance = (portal.cframe.Position - eye).Magnitude
		local sight = if distance < PortalView.MaxLiveDistance
			then Projection.sight(portal.cframe, size, camera.CFrame, tangent)
			else nil
		if sight and inSight(eye, portal.cframe, sight) then
			if table.find(assigned, portal.part) then
				distance *= PortalView.LiveBias
			end
			table.insert(candidates, { portal = portal, exit = exit, sight = sight, distance = distance })
		end
	end
	table.sort(candidates, function(a: Candidate, b: Candidate)
		return a.distance < b.distance
	end)
	return candidates
end

local function updateWindows(portals: { PortalRegistry.PlacedPortal })
	if not scene then
		return
	end
	local camera = workspace.CurrentCamera
	local chosen: { [BasePart]: Candidate } = {}
	for index, candidate in findCandidates(portals, camera) do
		if index > #windows then
			break
		end
		chosen[candidate.portal.part] = candidate
	end

	-- Portals that are already live keep their window; new ones take whatever is free.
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

	for index, window in windows do
		local part = assigned[index]
		if part then
			local candidate = chosen[part]
			ViewLighting.apply(window.viewport)
			window.show(candidate.portal.cframe, candidate.exit.cframe, candidate.sight)
			scene:follow(index)
		else
			window.hide()
		end
	end
	for part, visual in shown do
		visual.look.setSurfaceHidden(chosen[part] ~= nil)
	end
end

RunService:BindToRenderStep("PortalCameraTurn", Enum.RenderPriority.Camera.Value - 1, CameraTurn.update)
RunService:BindToRenderStep("PortalEye", Enum.RenderPriority.Camera.Value + 1, CameraTurn.carryEye)
-- Last, so the view uses the camera's final position for this frame.
RunService:BindToRenderStep("PortalView", Enum.RenderPriority.Last.Value, function(deltaTime: number)
	local portals = PortalRegistry.getPlaced()
	updateLooks(portals, deltaTime)
	updateWindows(portals)
	local outOf = CameraTurn.outOf
	if outOf and shown[outOf] then
		shown[outOf].look.setSurfaceHidden(true)
	end
	RefusedCue.update()
end)
