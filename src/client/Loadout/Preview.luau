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

export type Preview = { camera: Camera, center: Vector3, distance: number, turn: number }

-- Side on at angle 0. `angle` turns the camera around the weapon, in radians.
function Preview.aim(preview: Preview, angle: number)
	local around = angle + preview.turn
	local offset = Vector3.new(math.cos(around), ELEVATION, math.sin(around)).Unit
	preview.camera.CFrame = CFrame.lookAt(preview.center + offset * preview.distance, preview.center)
end

function Preview.mount(viewport: ViewportFrame, name: string): Preview?
	viewport:ClearAllChildren()
	local template = ReplicatedStorage.Assets.weapons:FindFirstChild(name)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
		-- Attach does nothing for a template that was never prepared.
		Sculta.prepare(template)
		Sculta.attach(template, model)
	else
		local gadget = Gadgets.model(name)
		if not gadget then
			return nil
		end
		model = gadget
	end
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	model.Parent = viewport
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local aspect = viewport.Size.X.Offset / viewport.Size.Y.Offset
	-- The whole box has to fit at every angle of the swing.
	local sine, cosine = math.sin(Preview.SWING), math.cos(Preview.SWING)
	-- A gun lies along Z; anything wider along X is looked at from the front.
	local turn = if size.X > size.Z then math.pi / 2 else 0
	local long, deep = math.max(size.X, size.Z), math.min(size.X, size.Z)
	local width = math.max(long, long * cosine + deep * sine)
	local height = size.Y + width * ELEVATION / 2
	local depth = math.max(deep, deep * cosine + long * sine)
	local half = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local fit = math.max(height, width / aspect) * MARGIN
	local preview =
		{ camera = camera, center = box.Position, distance = fit / 2 / half + depth / 2, turn = turn }
	Preview.aim(preview, 0)
	return preview
end

return Preview
