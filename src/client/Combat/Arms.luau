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

type Limb = { hand: Model, sleeve: Part, cuff: Part, band: Part }
export type Pair = { left: Limb, right: Limb, rest: CFrame, mag: CFrame }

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

local function limb(model: Model, sign: number): Limb
	local hand = Instance.new("Model")
	hand.Name = if sign < 0 then "SupportHand" else "TriggerHand"
	hand.Parent = model
	hand.PrimaryPart = block(hand, "Palm", V(0.29, 0.32, 0.42), C(), glove)
	block(hand, "KnucklePlate", V(0.05, 0.21, 0.31), C(sign * 0.15, 0.025, -0.015), leather)
	block(hand, "Guard", V(0.035, 0.155, 0.24), C(sign * 0.18, 0.035, -0.025), pad)
	block(hand, "Wrist", V(0.31, 0.3, 0.12), C(0, -0.06, 0.19), leather)
	block(hand, "Thumb", V(0.15, 0.13, 0.27), C(-sign * 0.063, 0.16, 0.008) * CFrame.Angles(0.2, 0, 0), glove)
	block(hand, "PalmGuard", V(0.24, 0.055, 0.28), C(0, 0.157, -0.018), pad)
	block(hand, "Seam", V(0.25, 0.03, 0.035), C(0, 0.192, 0.06), leather)
	for i = 0, 2 do
		block(
			hand,
			"Finger",
			V(0.26, 0.107, 0.11),
			C(-sign * 0.18, -0.105, 0.088 - i * 0.121),
			if i == 2 then glove else leather
		)
	end
	return {
		hand = hand,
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

local function pose(l: Limb, hand: CFrame, elbow: Vector3, up: Vector3)
	l.hand:PivotTo(hand)
	local wrist = hand:PointToWorldSpace(V(0, -0.06, 0.22))
	local span = (elbow - wrist).Magnitude
	local frame = CFrame.lookAt(wrist, elbow, up)
	l.sleeve.Size = V(0.42, 0.40, span)
	l.sleeve.CFrame = frame * C(0, 0, -span / 2)
	l.cuff.CFrame = frame * C(0, 0, -0.11)
	l.band.CFrame = frame * C(0, 0, -0.19)
end

function Arms.update(pair: Pair, view: CFrame, pivot: CFrame, fore: CFrame, mag: CFrame, reach: number)
	local palm = mag * pair.mag * CFrame.Angles(-0.26, 0.12, 0.23)
	local arc = math.sin(reach * math.pi)
	local support = (fore * pair.rest):Lerp(palm, reach) * CFrame.Angles(-0.16 * arc, 0.12 * arc, 0)
	-- Route the glove around the outside of the magazine well.
	support += pivot:VectorToWorldSpace(V(-0.21, -0.24, 0.07)) * arc
	pose(pair.left, support, view:PointToWorldSpace(V(-0.53, -1.65, -0.18)), view.UpVector)
	pose(
		pair.right,
		pivot * C(0.195, -0.02, 0.025) * CFrame.Angles(-0.16, 0, 0),
		view:PointToWorldSpace(V(1.19, -1.35, -0.16)),
		view.UpVector
	)
end

return Arms
