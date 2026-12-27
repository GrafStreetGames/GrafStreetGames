--!strict
-- Cosmetic hands share the weapon's animated coordinate frames. The sleeves
-- bridge the moving wrists to off-screen elbows without stretching the gloves.
-- Every piece is one chamfered block, to match the edges of the guns.
local AssetService = game:GetService("AssetService")

local ArmPose = require(script.Parent.ArmPose)
local Arms = {}
local V = Vector3.new
local C = CFrame.new
-- Brown leather and a green sleeve: warm against the blue-grey guns, so the
-- hands stay apart from them under bright and dim light.
local glove = Color3.fromRGB(128, 94, 78)
local cloth = Color3.fromRGB(66, 80, 68)
local trim = Color3.fromRGB(36, 42, 40)
local chamfer = 0.05

type Limb = { hand: Model, sleeve: BasePart, cuff: BasePart, fingers: { BasePart } }
export type Pair = {
	left: Limb,
	right: Limb,
	rest: CFrame,
	mag: CFrame,
	model: Model,
	meshed: boolean,
	arm: ArmPose.Arm,
}
export type PoseMotion = {
	swing: number,
	stride: number,
	sprint: number,
	slide: number,
	air: number,
	brace: number,
	wall: number,
	mantle: number,
}

local sizes: { [string]: Vector3 } = {
	Fist = V(0.36, 0.4, 0.4),
	Index = V(0.12, 0.11, 0.22),
	Thumb = V(0.11, 0.14, 0.3),
	Palm = V(0.3, 0.32, 0.42),
	Finger = V(0.26, 0.24, 0.36),
	Sleeve = V(0.36, 0.34, 1),
	Cuff = V(0.39, 0.37, 0.14),
}
local templates: { [string]: MeshPart } = {}
local meshed = false

-- A box with its twelve edges cut: each corner becomes three points, one on each
-- face. The shape is convex, so every triangle can be wound away from the centre.
local function chamfered(size: Vector3): MeshPart
	local mesh = assert(AssetService:CreateEditableMesh(), "Mesh memory budget exhausted")
	local half = size / 2
	local cut = math.min(chamfer, 0.3 * math.min(size.X, size.Y, size.Z))
	type Point = { at: Vector3, id: number }
	local points: { [string]: Point } = {}
	local function corner(sx: number, sy: number, sz: number, face: number): Point
		local key = `{sx},{sy},{sz},{face}`
		local found = points[key]
		if not found then
			local at = V(
				sx * (half.X - (if face == 1 then 0 else cut)),
				sy * (half.Y - (if face == 2 then 0 else cut)),
				sz * (half.Z - (if face == 3 then 0 else cut))
			)
			found = { at = at, id = mesh:AddVertex(at) }
			points[key] = found
		end
		return found
	end
	local function triangle(a: Point, b: Point, c: Point, shade: number)
		local normal = (b.at - a.at):Cross(c.at - a.at).Unit
		if normal:Dot(a.at + b.at + c.at) < 0 then
			b, c, normal = c, b, -normal
		end
		local face = mesh:AddTriangle(a.id, b.id, c.id)
		local n = mesh:AddNormal(normal)
		mesh:SetFaceNormals(face, { n, n, n })
		local color = mesh:AddColor(Color3.new(shade, shade, shade), 1)
		mesh:SetFaceColors(face, { color, color, color })
	end
	local function quad(a: Point, b: Point, c: Point, d: Point, shade: number)
		triangle(a, b, c, shade)
		triangle(a, c, d, shade)
	end
	for _, s in { -1, 1 } do
		quad(corner(s, -1, -1, 1), corner(s, 1, -1, 1), corner(s, 1, 1, 1), corner(s, -1, 1, 1), 0.88)
		quad(corner(-1, s, -1, 2), corner(1, s, -1, 2), corner(1, s, 1, 2), corner(-1, s, 1, 2), 0.88)
		quad(corner(-1, -1, s, 3), corner(1, -1, s, 3), corner(1, 1, s, 3), corner(-1, 1, s, 3), 0.88)
		for _, t in { -1, 1 } do
			quad(corner(s, t, -1, 1), corner(s, t, 1, 1), corner(s, t, 1, 2), corner(s, t, -1, 2), 1)
			quad(corner(s, -1, t, 1), corner(s, 1, t, 1), corner(s, 1, t, 3), corner(s, -1, t, 3), 1)
			quad(corner(-1, s, t, 2), corner(1, s, t, 2), corner(1, s, t, 3), corner(-1, s, t, 3), 1)
			for _, u in { -1, 1 } do
				triangle(corner(s, t, u, 1), corner(s, t, u, 2), corner(s, t, u, 3), 1)
			end
		end
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	assert(result == Enum.CreateContentResult.Success, tostring(result))
	return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
end

task.spawn(function()
	local ok, reason = pcall(function()
		for name, size in sizes do
			templates[name] = chamfered(size)
		end
	end)
	meshed = ok
	if not ok then
		warn("Keeping plain hand blocks", reason)
	end
end)

local function block(parent: Instance, name: string, shape: string, color: Color3): BasePart
	local part: BasePart
	local template = templates[shape]
	if meshed and template then
		part = template:Clone()
	else
		part = Instance.new("Part")
	end
	part.Name = name
	part.Size = sizes[shape]
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- Offsets are from the palm. The trigger hand is one fist round the grip with a
-- short index to the trigger. The support hand cups the fore-end from below and
-- its finger block opens to take the magazine.
type Finger = { shape: string, size: Vector3, at: Vector3 }
local triggerFingers: { Finger } = {
	{ shape = "Index", size = sizes.Index, at = V(0.09, 0.14, -0.22) },
	{ shape = "Thumb", size = sizes.Thumb, at = V(-0.2, 0.11, -0.04) },
}
local supportFingers: { Finger } = {
	{ shape = "Finger", size = sizes.Finger, at = V(0.16, 0.02, 0) },
}

local function fingerPose(sign: number, finger: Finger, open: number): CFrame
	-- Uncurl around the base joint, the edge nearest the palm.
	local half = finger.size.X / 2
	return C(finger.at.X + sign * half, finger.at.Y, finger.at.Z)
		* CFrame.Angles(0, 0, sign * open * 0.85)
		* C(-sign * half, 0, 0)
end

local function limb(model: Model, sign: number): Limb
	local hand = Instance.new("Model")
	hand.Name = if sign < 0 then "SupportHand" else "TriggerHand"
	hand.Parent = model
	hand.PrimaryPart = block(hand, "Palm", if sign < 0 then "Palm" else "Fist", glove)
	local fingers: { BasePart } = {}
	for i, finger in if sign < 0 then supportFingers else triggerFingers do
		fingers[i] = block(hand, "Finger", finger.shape, glove)
		fingers[i].CFrame = fingerPose(sign, finger, 0)
	end
	return {
		hand = hand,
		fingers = fingers,
		sleeve = block(model, "Sleeve", "Sleeve", cloth),
		cuff = block(model, "Cuff", "Cuff", trim),
	}
end

function Arms.new(model: Model, weapon: string): Pair
	local grip = model.PrimaryPart :: BasePart
	local support = grip:FindFirstChild("Support") :: Attachment
	local magazine = grip:FindFirstChild("MagGrip") :: Attachment
	return {
		left = limb(model, -1),
		right = limb(model, 1),
		rest = support.CFrame,
		mag = magazine.CFrame,
		model = model,
		meshed = meshed,
		arm = ArmPose[weapon] or ArmPose.default,
	}
end

-- What the hands and the gun keep off: everything with position:Dot(normal) under `plane`.
export type Wall = { normal: Vector3, plane: number }
-- Half the thickness of a sleeve and its cuff, corner to middle.
local ARM_THICK = 0.28

-- The lowest corner of a box, measured along the wall's normal.
function Arms.lowest(cf: CFrame, size: Vector3, normal: Vector3): number
	return cf.Position:Dot(normal)
		- (
				math.abs(cf.RightVector:Dot(normal)) * size.X
				+ math.abs(cf.UpVector:Dot(normal)) * size.Y
				+ math.abs(cf.LookVector:Dot(normal)) * size.Z
			)
			/ 2
end

local function outOf(point: Vector3, wall: Wall): Vector3
	return point + wall.normal * math.max(0, wall.plane + ARM_THICK - point:Dot(wall.normal))
end

-- The hand, moved out until neither palm nor finger (at `fingers`, in the palm's space) is in the wall.
local function unstick(l: Limb, hand: CFrame, fingers: { CFrame }, wall: Wall?): CFrame
	if not wall then
		return hand
	end
	local palm = l.hand.PrimaryPart :: BasePart
	local low = Arms.lowest(hand, palm.Size, wall.normal)
	for i, finger in l.fingers do
		low = math.min(low, Arms.lowest(hand * fingers[i], finger.Size, wall.normal))
	end
	return hand + wall.normal * math.max(0, wall.plane - low)
end

-- Where the free hand's palm centre belongs for it to rest on the wall, turned as `turn`.
function Arms.rest(pair: Pair, turn: CFrame, at: Vector3, normal: Vector3): CFrame
	local fingers: { CFrame } = {}
	for i in pair.left.fingers do
		fingers[i] = fingerPose(-1, supportFingers[i], 0)
	end
	local flat = turn.Rotation + at
	return unstick(pair.left, flat - normal * 2, fingers, { normal = normal, plane = at:Dot(normal) })
end

local function pose(
	l: Limb,
	hand: CFrame,
	view: CFrame,
	elbow: Vector3,
	shift: number,
	behind: number,
	wall: Wall?
)
	l.hand:PivotTo(hand)
	local wrist = hand:PointToWorldSpace(V(shift, -0.05, 0.18))
	-- Follow a low draw below frame. Keep the elbow behind the wrist so
	-- even a fully lowered magazine cannot collapse or invert the sleeve.
	local localWrist = view:PointToObjectSpace(wrist)
	local anchor = view:PointToWorldSpace(
		V(elbow.X, math.min(elbow.Y, localWrist.Y - 0.32), math.max(elbow.Z, localWrist.Z + behind))
	)
	-- Both ends off the wall keeps the whole straight sleeve off it.
	if wall then
		wrist = outOf(wrist, wall)
		anchor = outOf(anchor, wall)
	end
	local span = (anchor - wrist).Magnitude
	-- Carry part of the palm's roll into the fabric. Both pieces share
	-- one axis and the cuff overlaps the back of the palm.
	local twist = hand.RightVector:Dot(view.UpVector)
	local frame = CFrame.lookAt(wrist, anchor, view.UpVector) * CFrame.Angles(0, 0, -0.42 * twist)
	l.sleeve.Size = V(sizes.Sleeve.X, sizes.Sleeve.Y, span)
	l.sleeve.CFrame = frame * C(0, 0, -span / 2)
	l.cuff.CFrame = frame * C(0, 0, -0.085)
end

-- Takes the support hand off the gun, for a throw or a placement. Call after update.
function Arms.reach(pair: Pair, view: CFrame, goal: CFrame, weight: number, open: number): CFrame
	local left = pair.left
	local hand = left.hand:GetPivot():Lerp(goal, weight)
	pose(left, hand, view, V(-0.95, -1.5, -0.2), 0, 0.4)
	for index, finger in left.fingers do
		finger.CFrame = hand * fingerPose(-1, supportFingers[index], open)
	end
	return hand
end

function Arms.update(
	pair: Pair,
	view: CFrame,
	pivot: CFrame,
	fore: CFrame,
	mag: CFrame,
	reach: number,
	poseMotion: PoseMotion,
	inspection: number,
	touch: CFrame?,
	touching: number,
	-- Studs the right elbow comes in, away from a wall on that side.
	inward: number?,
	-- A wall beside the runner that hands and sleeves stay out of.
	wall: Wall?
)
	local m = poseMotion
	-- A rig equipped before the meshes were ready takes them now.
	if meshed and not pair.meshed then
		for _, old in { pair.left, pair.right } do
			old.hand:Destroy()
			old.sleeve:Destroy()
			old.cuff:Destroy()
		end
		pair.left, pair.right, pair.meshed = limb(pair.model, -1), limb(pair.model, 1), true
	end
	-- Drive both arms from the weapon stride. The elbows travel in opposing arcs
	-- while each palm rotates in place around its contact with the weapon.
	local swing = m.swing * (0.075 + 0.065 * m.sprint)
	local lift = 0.045 * m.stride + 0.055 * m.swing * m.swing
	local tuck = 0.09 * m.sprint + 0.14 * m.slide + 0.08 * m.brace
	local lean = 0.1 * m.wall
	local leftElbow = V(
		-0.53 + tuck + lean - 0.09 * m.mantle,
		-1.65 + lift + 0.55 * swing + 0.16 * m.slide - 0.1 * m.air,
		-0.18 - swing - 0.13 * m.mantle - 0.07 * m.brace
	)
	local arm = pair.arm
	local rightElbow = arm.elbow:Lerp(arm.inspectElbow, inspection)
		+ V(
			-tuck + lean + 0.05 * m.air,
			lift - 0.45 * swing - 0.12 * m.slide + 0.08 * m.brace,
			0.8 * swing - 0.1 * m.sprint - 0.06 * m.mantle
		)

	local t = math.clamp(reach, 0, 1)
	-- A bell curve with exact zeroes at both grips. During extraction and
	-- seating, the closed glove inherits every movement of the magazine.
	local arc = 4 * t * (1 - t)
	local turn = arc * (1 - 2 * t)
	local palm = mag * pair.mag * CFrame.Angles(-0.26, 0.12, 0.23)
	local support = (fore * pair.rest):Lerp(palm, t)
		* CFrame.Angles(-0.32 * arc, 0.18 * arc + 0.2 * turn, -0.43 * arc)
	support += pivot:VectorToWorldSpace(V(-0.32 * arc, -0.31 * arc, 0.11 * arc + 0.15 * turn))
	support *= CFrame.Angles(
		(0.34 * swing - 0.08 * m.slide + 0.07 * m.mantle) * (1 - t),
		0,
		(0.06 * m.sprint + 0.45 * lean - 0.05 * m.brace) * (1 - t)
	)
	local left = pair.left
	local elbow = leftElbow + V(-0.24 * arc - 0.16 * t, -0.12 * arc, 0)
	if touch and touching > 0 then
		support = support:Lerp(touch, touching)
		elbow += V(-0.7, 0.45, 0) * touching
	end
	local fingers: { CFrame } = {}
	for index in left.fingers do
		fingers[index] = fingerPose(-1, supportFingers[index], arc)
	end
	support = unstick(left, support, fingers, wall)
	pose(left, support, view, elbow, 0, 0.4, wall)
	for index, finger in left.fingers do
		finger.CFrame = support * fingers[index]
	end
	-- The fist sits on the grip and leans with it (the handles rake about 13 degrees).
	local trigger = pivot
		* C(0.01, -0.035, 0.045)
		* CFrame.Angles(-0.23 - 0.22 * swing + 0.04 * m.air, 0, 0.04 * m.slide - 0.3 * lean)
	local wrist = arm.wrist + (arm.inspectWrist - arm.wrist) * inspection
	local held: { CFrame } = {}
	for index in pair.right.fingers do
		held[index] = fingerPose(1, triggerFingers[index], 0)
	end
	trigger = unstick(pair.right, trigger, held, wall)
	pose(pair.right, trigger, view, rightElbow - V(inward or 0, 0, 0), wrist, arm.behind, wall)
end

return Arms
