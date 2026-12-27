--!strict
-- Cosmetic hands share the weapon's animated coordinate frames. The sleeves
-- bridge the moving wrists to off-screen elbows without stretching the gloves.
local Arms = {}
local V = Vector3.new
local C = CFrame.new
local cloth = Color3.fromRGB(22, 30, 45)
local seam = Color3.fromRGB(41, 55, 73)
local glove = Color3.fromRGB(84, 94, 101)
local leather = Color3.fromRGB(29, 34, 40)
local pad = Color3.fromRGB(93, 105, 108)

type Limb = { hand: Model, sleeve: Part, cuff: Part, band: Part, fingers: { Part }, thumb: Part }
export type Pair = { left: Limb, right: Limb, rest: CFrame, mag: CFrame }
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

local function block(parent: Instance, name: string, size: Vector3, pos: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = pos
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

local function fingerPose(sign: number, index: number, open: number): CFrame
	-- Uncurl around the base joint, with the index leading the grip.
	local bend = open * (0.73 + 0.12 * index)
	return C(-sign * 0.07, -0.105, 0.088 - index * 0.121)
		* CFrame.Angles(0, 0, sign * bend)
		* C(-sign * 0.11, 0, 0)
end

local function thumbPose(sign: number, open: number): CFrame
	return C(-sign * 0.063, 0.16, 0.008) * CFrame.Angles(0.2 + 0.5 * open, sign * open * 0.23, 0)
end

local function limb(model: Model, sign: number): Limb
	local hand = Instance.new("Model")
	hand.Name = if sign < 0 then "SupportHand" else "TriggerHand"
	hand.Parent = model
	hand.PrimaryPart = block(hand, "Palm", V(0.29, 0.32, 0.42), C(), glove)
	block(hand, "KnucklePlate", V(0.05, 0.21, 0.31), C(sign * 0.15, 0.025, -0.015), leather)
	block(hand, "Guard", V(0.035, 0.155, 0.24), C(sign * 0.18, 0.035, -0.025), pad)
	block(hand, "Wrist", V(0.31, 0.3, 0.12), C(0, -0.06, 0.19), leather)
	local thumb = block(hand, "Thumb", V(0.15, 0.13, 0.27), thumbPose(sign, 0), glove)
	block(hand, "PalmGuard", V(0.24, 0.055, 0.28), C(0, 0.157, -0.018), pad)
	block(hand, "Seam", V(0.25, 0.03, 0.035), C(0, 0.192, 0.06), leather)
	local fingers: { Part } = {}
	for i = 0, 2 do
		fingers[i + 1] = block(
			hand,
			"Finger",
			V(0.26, 0.107, 0.11),
			fingerPose(sign, i, 0),
			if i == 2 then glove else leather
		)
	end
	return {
		hand = hand,
		thumb = thumb,
		fingers = fingers,
		sleeve = block(model, "Sleeve", V(0.42, 0.40, 1), C(), cloth),
		cuff = block(model, "Cuff", V(0.44, 0.42, 0.16), C(), seam),
		band = block(model, "Band", V(0.445, 0.425, 0.045), C(), leather),
	}
end

function Arms.new(model: Model): Pair
	local grip = model.PrimaryPart :: BasePart
	local support = grip:FindFirstChild("Support") :: Attachment
	local magazine = grip:FindFirstChild("MagGrip") :: Attachment
	return { left = limb(model, -1), right = limb(model, 1), rest = support.CFrame, mag = magazine.CFrame }
end

local function pose(l: Limb, hand: CFrame, view: CFrame, elbow: Vector3)
	l.hand:PivotTo(hand)
	local wrist = hand:PointToWorldSpace(V(0, -0.06, 0.19))
	-- Follow a low draw below frame. Keep the elbow behind the wrist so
	-- even a fully lowered magazine cannot collapse or invert the sleeve.
	local localWrist = view:PointToObjectSpace(wrist)
	local anchor = view:PointToWorldSpace(
		V(elbow.X, math.min(elbow.Y, localWrist.Y - 0.32), math.max(elbow.Z, localWrist.Z + 0.4))
	)
	local span = (anchor - wrist).Magnitude
	-- Carry part of the palm's roll into the fabric. All three pieces share
	-- one axis and the cuff overlaps the glove's leather wrist block.
	local twist = hand.RightVector:Dot(view.UpVector)
	local frame = CFrame.lookAt(wrist, anchor, view.UpVector) * CFrame.Angles(0, 0, -0.42 * twist)
	l.sleeve.Size = V(0.42, 0.40, span)
	l.sleeve.CFrame = frame * C(0, 0, -span / 2)
	l.cuff.CFrame = frame * C(0, 0, -0.085)
	l.band.CFrame = frame * C(0, 0, -0.15)
end

-- Takes the support hand off the gun, for a throw or a placement. Call after update.
function Arms.reach(pair: Pair, view: CFrame, goal: CFrame, weight: number, open: number): CFrame
	local left = pair.left
	local hand = left.hand:GetPivot():Lerp(goal, weight)
	pose(left, hand, view, V(-0.95, -1.5, -0.2))
	left.thumb.CFrame = hand * thumbPose(-1, open)
	for index, finger in left.fingers do
		finger.CFrame = hand * fingerPose(-1, index - 1, open)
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
	poseMotion: PoseMotion
)
	local m = poseMotion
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
	local rightElbow = V(
		1.19 - tuck + lean + 0.05 * m.air,
		-1.35 + lift - 0.45 * swing - 0.12 * m.slide + 0.08 * m.brace,
		-0.16 + 0.8 * swing - 0.1 * m.sprint - 0.06 * m.mantle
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
	pose(left, support, view, leftElbow + V(-0.24 * arc - 0.16 * t, -0.12 * arc, 0))
	left.thumb.CFrame = support * thumbPose(-1, arc)
	for index, finger in left.fingers do
		finger.CFrame = support * fingerPose(-1, index - 1, arc)
	end
	local trigger = pivot
		* C(0.195, -0.02, 0.025)
		* CFrame.Angles(-0.16 - 0.22 * swing + 0.04 * m.air, 0, 0.04 * m.slide - 0.3 * lean)
	pose(pair.right, trigger, view, rightElbow)
end

return Arms
