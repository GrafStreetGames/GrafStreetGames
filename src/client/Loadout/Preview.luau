--!strict
-- A weapon model inside a ViewportFrame, built from the same asset the player holds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sculta = require(script.Parent.Parent.Combat.Sculta)

local FIELD_OF_VIEW = 20
local MARGIN = 1.12

local Preview = {}

export type Preview = { camera: Camera, center: Vector3, distance: number }

-- Side on at angle 0. `angle` turns the camera around the weapon, in radians.
function Preview.aim(preview: Preview, angle: number)
	local offset = Vector3.new(math.cos(angle), 0.12, math.sin(angle)).Unit
	preview.camera.CFrame = CFrame.lookAt(preview.center + offset * preview.distance, preview.center)
end

function Preview.mount(viewport: ViewportFrame, name: string, width: number, height: number): Preview?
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
	local half = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local fit = math.max(size.Y, size.Z * height / width) * MARGIN
	local preview = { camera = camera, center = box.Position, distance = fit / 2 / half + size.X / 2 }
	Preview.aim(preview, 0)
	return preview
end

return Preview
