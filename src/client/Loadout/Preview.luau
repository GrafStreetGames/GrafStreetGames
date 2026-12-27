--!strict
-- A weapon model inside a ViewportFrame, built from the same asset the player holds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sculta = require(script.Parent.Parent.Combat.Sculta)

local FIELD_OF_VIEW = 20
local MARGIN = 1.15
local ELEVATION = 0.12

local Preview = {}

-- How far the preview turns either side of the side view, in radians.
Preview.SWING = math.rad(35)

export type Preview = { camera: Camera, center: Vector3, distance: number }

-- Side on at angle 0. `angle` turns the camera around the weapon, in radians.
function Preview.aim(preview: Preview, angle: number)
	local offset = Vector3.new(math.cos(angle), ELEVATION, math.sin(angle)).Unit
	preview.camera.CFrame = CFrame.lookAt(preview.center + offset * preview.distance, preview.center)
end

function Preview.mount(viewport: ViewportFrame, name: string): Preview?
	viewport:ClearAllChildren()
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	-- Attach does nothing for a template that was never prepared.
	Sculta.prepare(template)
	Sculta.attach(template, model)
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	model.Parent = viewport
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local aspect = viewport.Size.X.Offset / viewport.Size.Y.Offset
	-- The whole box has to fit at every angle of the swing.
	local sine, cosine = math.sin(Preview.SWING), math.cos(Preview.SWING)
	local width = math.max(size.Z, size.Z * cosine + size.X * sine)
	local height = size.Y + width * ELEVATION / 2
	local depth = math.max(size.X, size.X * cosine + size.Z * sine)
	local half = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local fit = math.max(height, width / aspect) * MARGIN
	local preview = { camera = camera, center = box.Position, distance = fit / 2 / half + depth / 2 }
	Preview.aim(preview, 0)
	return preview
end

return Preview
