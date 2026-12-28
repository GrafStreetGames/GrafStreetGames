--!strict
-- A weapon model inside a ViewportFrame, built from the same asset the player holds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gadgets = require(ReplicatedStorage.Simulation.Combat.Gadgets)
local Sculta = require(script.Parent.Parent.Combat.Sculta)

local FIELD_OF_VIEW = 20
local MARGIN = 1.05
local ELEVATION = 0.12

local Preview = {}

-- How far the preview turns either side of the side view, in radians.
Preview.SWING = math.rad(35)

export type Preview = { camera: Camera, center: Vector3, distance: number, turn: number, angle: number }

-- Side on at angle 0. `angle` turns the camera around the weapon, in radians.
function Preview.aim(preview: Preview, angle: number)
	preview.angle = angle
	local around = angle + preview.turn
	local offset = Vector3.new(math.cos(around), ELEVATION, math.sin(around)).Unit
	preview.camera.CFrame = CFrame.lookAt(preview.center + offset * preview.distance, preview.center)
end

function Preview.mount(viewport: ViewportFrame, name: string, still: boolean?): Preview?
	viewport:ClearAllChildren()
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(name)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		local gadget = Gadgets.model(name)
		if not gadget then
			return nil
		end
		model = gadget
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	model.Parent = viewport
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local preview: Preview = { camera = camera, center = Vector3.zero, distance = 1, turn = 0, angle = 0 }
	local function frame()
		local box, size = model:GetBoundingBox()
		local aspect = math.max(1, viewport.Size.X.Offset) / math.max(1, viewport.Size.Y.Offset)
		-- Fit the swept box, including the vertical travel of a long blade's tip.
		local long, deep = math.max(size.X, size.Z), math.min(size.X, size.Z)
		-- Static cards can fill the frame without reserving space for the orbit.
		local width = if still then long else math.sqrt(long * long + deep * deep)
		local depth = if still then deep else deep * math.cos(Preview.SWING) + long * math.sin(Preview.SWING)
		local height = size.Y + depth * ELEVATION
		local half = math.tan(math.rad(FIELD_OF_VIEW / 2))
		local fit = math.max(height, width / aspect) * MARGIN
		preview.turn = if size.X > size.Z then math.pi / 2 else 0
		preview.center = box.Position
		preview.distance = fit / (2 * half) + (depth + size.Y * ELEVATION) / 2
		Preview.aim(preview, preview.angle)
	end
	if template and template:IsA("Model") then
		-- The first visit may start on the proxy. Refit when the mesh takes its place.
		Sculta.prepare(template)
		Sculta.attach(template, model, frame)
	end
	frame()
	return preview
end

return Preview
