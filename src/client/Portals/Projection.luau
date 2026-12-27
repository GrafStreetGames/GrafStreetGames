--!strict
-- Works out which part of an opening the player can see, and the camera that shows what lies behind it.
-- Pure maths. Entry space is the entry portal's object space: the room is at -Z, the wall at +Z.

-- What the player can see of an opening, in entry space.
export type Sight = {
	eye: Vector3,
	-- From the eye to the window's plane, never quite 0: see `sight`.
	distance: number,
	-- A square on the window's plane that holds everything visible of the opening. It is the whole opening while any of
	-- its round edge is in sight, because only a whole ViewportFrame can be cut round.
	center: Vector2,
	half: number,
	isWhole: boolean,
}

local PortalMath = require(game:GetService("ReplicatedStorage").Shared.PortalMath)

local Projection = {}

local MARGIN = 1.05 -- looks slightly past the screen's edges
local FIELD_OF_VIEW = 20 -- any value works, because the matrix below does the real projection

-- The eye reaches the opening a frame or so before the player travels. Up to this far past it still counts as seeing in.
local OVERSHOOT = 1
local MINIMUM_DISTANCE = 0.02

Projection.FieldOfView = FIELD_OF_VIEW
-- The window hangs this far in front of the wall: before the opaque surface, behind the face of the frame.
Projection.WindowOffset = 0.08

-- Cuts a convex polygon by the plane through the origin with this inward normal.
local function clip(polygon: { Vector3 }, normal: Vector3): { Vector3 }
	local kept: { Vector3 } = {}
	local previous = polygon[#polygon]
	for _, point in polygon do
		local before = previous:Dot(normal)
		local after = point:Dot(normal)
		if (before < 0) ~= (after < 0) then
			table.insert(kept, previous:Lerp(point, before / (before - after)))
		end
		if after >= 0 then
			table.insert(kept, point)
		end
		previous = point
	end
	return kept
end

-- What `camera` sees of the front of an opening at `entry`, or nil if that is nothing.
-- `tangent` is half the camera's view width and height at one stud.
function Projection.sight(entry: CFrame, width: number, camera: CFrame, tangent: Vector2): Sight?
	local view = entry:ToObjectSpace(camera)
	local eye = view.Position
	local radius = width / 2
	if eye.Z > 0 and (eye.Z > OVERSHOOT or math.abs(eye.X) > radius or math.abs(eye.Y) > radius) then
		return nil -- behind the portal
	end
	local distance = math.max(-eye.Z - Projection.WindowOffset, MINIMUM_DISTANCE)
	-- From here on, the eye is at the origin and the window's plane `distance` studs along +Z.
	local low, high =
		Vector2.new(-radius - eye.X, -radius - eye.Y), Vector2.new(radius - eye.X, radius - eye.Y)
	local polygon = {
		Vector3.new(low.X, low.Y, distance),
		Vector3.new(high.X, low.Y, distance),
		Vector3.new(high.X, high.Y, distance),
		Vector3.new(low.X, high.Y, distance),
	}
	local wide = tangent * MARGIN
	for _, normal in
		{
			Vector3.new(1, 0, -wide.X),
			Vector3.new(-1, 0, -wide.X),
			Vector3.new(0, 1, -wide.Y),
			Vector3.new(0, -1, -wide.Y),
		}
	do
		polygon = clip(polygon, view:VectorToWorldSpace(normal))
		if #polygon == 0 then
			return nil
		end
	end
	local left, right, bottom, top = high.X, low.X, high.Y, low.Y
	for _, point in polygon do
		left = math.min(left, point.X)
		right = math.max(right, point.X)
		bottom = math.min(bottom, point.Y)
		top = math.max(top, point.Y)
	end
	if right - left < 1e-3 or top - bottom < 1e-3 then
		return nil
	end
	local half = math.max(right - left, top - bottom) / 2
	local center = Vector2.new(eye.X + (left + right) / 2, eye.Y + (bottom + top) / 2)
	local corner = Vector2.new(math.abs(center.X) + half, math.abs(center.Y) + half)
	local isWhole = corner.Magnitude > radius
	return {
		eye = eye,
		distance = distance,
		center = if isWhole then Vector2.zero else center,
		half = if isWhole then radius else half,
		isWhole = isWhole,
	}
end

-- The CFrame for a square ViewportFrame camera with Projection.FieldOfView, so that its picture fills the window exactly.
--
-- The frustum from the eye through the window is off-centre, which a camera can't normally do. But ViewportFrames
-- accept a CFrame that isn't a pure rotation and invert it by transposing it (checked in Studio 0.751), so its
-- columns are used directly as the view's axes. Shrinking all of them leaves the picture unchanged and pushes the
-- near plane out. We push it to the exit, which cuts away everything behind the exit wall, including the wall.
--
-- `nearPlane` is the camera's own near plane distance. The picture starts `margin` studs in front of the exit.
function Projection.camera(
	sight: Sight,
	entry: CFrame,
	exit: CFrame,
	margin: number,
	nearPlane: number
): CFrame
	local eye, distance = sight.eye, sight.distance
	local scale = math.min(1, nearPlane / (math.max(-eye.Z, 0) + margin))
	local reach = scale * math.tan(math.rad(FIELD_OF_VIEW / 2)) * distance
	local zoom = reach / sight.half
	-- Going through the portal turns entry space half way round, so right in the picture is -X here.
	local right = Vector3.new(zoom, 0, zoom * (eye.X - sight.center.X) / distance)
	local up = Vector3.new(0, zoom, zoom * (sight.center.Y - eye.Y) / distance)
	-- Roblox silently ignores a camera CFrame with a component above 1.2, so shrink very steep ones further.
	local largest = math.max(right.X, math.abs(right.Z), up.Y, math.abs(up.Z), scale)
	local shrink = math.min(1, 1 / largest)
	local axes =
		CFrame.fromMatrix(Vector3.zero, right * shrink, up * shrink, Vector3.new(0, 0, scale * shrink))
	return CFrame.new(PortalMath.transform(entry, exit) * (entry * eye)) * exit.Rotation * axes
end

-- Whether a ball could show up in the picture taken by a camera from Projection.camera.
function Projection.canSee(camera: CFrame, center: Vector3, radius: number): boolean
	local offset = center - camera.Position
	local slope = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local right, up, back = camera.XVector, camera.YVector, camera.ZVector * slope
	for _, normal in { right - back, -right - back, up - back, -up - back } do
		if offset:Dot(normal) < -radius * normal.Magnitude then
			return false
		end
	end
	return true
end

return Projection
