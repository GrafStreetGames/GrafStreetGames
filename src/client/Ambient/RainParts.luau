--!strict
-- What the rain of the example scene (Rain.luau) and of the city (CityLight/Rain.luau) share: the unseen parts that
-- carry an effect, and the rings on a wet floor.
local RING_CANVAS = 96
local RING_LIFT = 0.12

export type Ring = { part: Part, frame: Frame, stroke: UIStroke, born: number, life: number, size: number }

local RainParts = {}

function RainParts.ghost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	return part
end

-- A ring that can grow to `wide` studs.
function RainParts.ring(folder: Instance, wide: number, color: Color3): Ring
	local part = RainParts.ghost("Ripple", Vector3.new(wide, 0.05, wide))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(RING_CANVAS, RING_CANVAS)
	gui.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0, 0)
	frame.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = frame
	frame.Parent = gui
	gui.Parent = part
	part.Parent = folder
	return { part = part, frame = frame, stroke = stroke, born = 0, life = 0, size = 1 }
end

-- Starts a ring on the floor at `position`.
function RainParts.drop(ring: Ring, position: Vector3, now: number, life: number, size: number)
	ring.part.CFrame = CFrame.new(position + Vector3.new(0, RING_LIFT, 0))
	ring.born, ring.life, ring.size = now, life, size
end

-- Grows and fades a ring. False once it is over and free for the next drop.
function RainParts.spread(ring: Ring, now: number, alpha: number): boolean
	local age = (now - ring.born) / math.max(ring.life, 0.01)
	if age >= 1 then
		return false
	end
	local size = ring.size * math.sqrt(age) / ring.part.Size.X
	ring.frame.Size = UDim2.fromScale(size, size)
	ring.stroke.Transparency = alpha + (1 - alpha) * age * age
	return true
end

return RainParts
