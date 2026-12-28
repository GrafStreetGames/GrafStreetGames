--!strict
-- One see-through view: a ViewportFrame on a thin part that covers the visible part of an opening.

local Players = game:GetService("Players")

local PortalMath = require(game:GetService("ReplicatedStorage").Shared.PortalMath)
local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)
local Projection = require(script.Parent.Projection)
local ViewLighting = require(script.Parent.ViewLighting)

export type PortalWindow = {
	viewport: ViewportFrame,
	show: (entry: CFrame, exit: CFrame, sight: Projection.Sight) -> (),
	hide: () -> (),
}

local PortalWindow = {}

local THICKNESS = 0.01

function PortalWindow.new(parent: Instance): PortalWindow
	local part = Instance.new("Part")
	part.Name = "PortalWindow"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Name = "PortalWindow"
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(PortalView.Resolution, PortalView.Resolution)
	gui.LightInfluence = 0
	gui.MaxDistance = 0 -- no limit
	gui.Active = false
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BorderSizePixel = 0
	viewport.BackgroundTransparency = 1
	viewport.Parent = gui
	local corner = Instance.new("UICorner")
	corner.Parent = viewport
	local sky = Instance.new("Frame") -- behind the viewport
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.ZIndex = 0
	sky.Parent = gui
	local skyColors = Instance.new("UIGradient")
	skyColors.Rotation = 90
	skyColors.Parent = sky
	local skyCorner = Instance.new("UICorner")
	skyCorner.Parent = sky
	local veil = Instance.new("Frame") -- the haze between the eye and the opening
	veil.Size = UDim2.fromScale(1, 1)
	veil.BorderSizePixel = 0
	veil.ZIndex = 2
	veil.Parent = gui
	local veilCorner = Instance.new("UICorner")
	veilCorner.Parent = veil

	local camera = Instance.new("Camera")
	camera.FieldOfView = Projection.FieldOfView
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function show(entry: CFrame, exit: CFrame, sight: Projection.Sight)
		local margin = 0.1 -- the picture starts just in front of the exit wall
		-- The world camera's near plane, because a new ViewportFrame camera reports a wrong one until it has drawn.
		local nearPlane = -workspace.CurrentCamera.NearPlaneZ
		camera.CFrame = Projection.camera(sight, entry, exit, margin, nearPlane)

		-- Growing the window away from the eye doesn't change what the player sees. Up close that keeps it out of
		-- reach of the screen's near plane, which would otherwise cut a hole in it. It is then inside the wall,
		-- so it has to be drawn on top.
		local growth = math.max(1, nearPlane * 3 / sight.distance)
		local eye = sight.eye
		local center = Vector3.new(sight.center.X, sight.center.Y, eye.Z + sight.distance)
		part.Size = Vector3.new(sight.half.X * 2 * growth, sight.half.Y * 2 * growth, THICKNESS)
		part.CFrame = entry * CFrame.new(eye + (center - eye) * growth) * CFrame.new(0, 0, THICKNESS / 2)
		-- The canvas is square whatever the shape of the window, so a circle on it becomes exactly the opening's oval.
		corner.CornerRadius = UDim.new(if sight.isWhole then 0.5 else 0, 0)
		veilCorner.CornerRadius = corner.CornerRadius
		skyCorner.CornerRadius = corner.CornerRadius
		local through = PortalMath.transform(entry, exit) * entry
		skyColors.Color = ViewLighting.sky(exit, entry.Position, function(share: number): Vector3
			local height = sight.center.Y + sight.half.Y * (1 - 2 * share) - eye.Y
			local direction = Vector3.new(sight.center.X - eye.X, height, sight.distance).Unit
			return (through:VectorToWorldSpace(direction))
		end)
		local color, haze = ViewLighting.veil(sight.distance)
		veil.BackgroundColor3 = color
		veil.BackgroundTransparency = 1 - haze
		-- Up close the whole opening is larger than the screen, and needs more pixels to stay sharp.
		local isLarge = sight.isWhole and sight.distance < sight.half.Y * 2
		local pixels = PortalView.Resolution * (if isLarge then 2 else 1)
		gui.CanvasSize = Vector2.new(pixels, pixels)
		gui.AlwaysOnTop = growth > 1
		gui.Enabled = true
	end

	return {
		viewport = viewport,
		show = show,
		hide = function()
			gui.Enabled = false
		end,
	}
end

return PortalWindow
