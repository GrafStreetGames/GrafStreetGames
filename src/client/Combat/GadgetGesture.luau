--!strict
-- The left hand throwing a grenade or setting down a barrier. Cosmetic: it plays
-- when the predicted use count goes up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arms = require(script.Parent.Arms)
local Models = require(ReplicatedStorage.Simulation.Combat.GadgetModels_greybox)

local Gesture = {}

local TIME = 0.45
-- Fraction of the motion at which the grenade leaves the hand.
local RELEASE = 0.3

local watched: Instance? = nil
local uses = 0
local startedAt = -math.huge
local throwing = false
local canister: Model? = nil

local function drop()
	if canister then
		canister:Destroy()
		canister = nil
	end
end

function Gesture.step(root: BasePart, pair: Arms.Pair, view: CFrame, parent: Instance)
	local character = root.Parent
	if not character then
		return
	end
	local value = character:GetAttribute("GadgetUses")
	local count = if type(value) == "number" then value else 0
	if character ~= watched then
		watched, uses, startedAt = character, count, -math.huge
	elseif count > uses then
		uses, startedAt = count, os.clock()
		throwing = character:GetAttribute("LoadoutGadget") == "Burst"
	elseif count < uses then
		-- Rolled back.
		uses, startedAt = count, -math.huge
	end

	local t = (os.clock() - startedAt) / TIME
	if t >= 1 then
		drop()
		return
	end
	local weight = math.clamp(math.min(t / 0.18, (1 - t) / 0.3), 0, 1)
	local swing = math.clamp((t - 0.2) / 0.35, 0, 1)
	-- A throw comes up past the shoulder and flicks forward. A barrier is pushed
	-- down and away.
	local from = if throwing then CFrame.new(-0.75, -0.55, -1.35) else CFrame.new(-0.55, -0.45, -1.3)
	local to = if throwing then CFrame.new(-0.4, -0.4, -1.8) else CFrame.new(-0.35, -0.95, -1.8)
	local turn = if throwing
		then CFrame.Angles(0.55 - 1.1 * swing, 0, -0.3)
		else CFrame.Angles(-0.5 * swing, 0, -1.2)
	local goal = view * from:Lerp(to, swing) * turn
	local hand = Arms.reach(pair, view, goal, weight, if t > RELEASE or not throwing then 1 else 0)

	if not throwing or t >= RELEASE then
		drop()
		return
	end
	local held = canister
	if not held or held.Parent ~= parent then
		drop()
		held = Models.burst()
		canister = held
		assert(held, "made above")
		held:ScaleTo(0.35)
		for _, part in held:GetDescendants() do
			if part:IsA("BasePart") then
				part.CastShadow = false
			end
		end
		held.Parent = parent
	end
	assert(held, "made above")
	held:PivotTo(hand * CFrame.new(0.05, 0.27, -0.04))
end

return Gesture
