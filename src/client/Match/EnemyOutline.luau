--!strict
-- A thin outline on enemies you can see, and no other enemy: not through walls or floors, and not through the dust
-- of falling rubble. Roblox hides the covered parts of a Highlight (Occluded). The rays here decide who has one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared.Config.Match).Outline
local OutlineRules = require(shared.OutlineRules)

export type Target = { model: Model, color: Color3 }

type Shown = { highlight: Highlight, strength: number, unseen: number }

local EnemyOutline = {}

-- Points of a body to look at: the outline shows when any of them is in view.
local POINTS = { "Head", "UpperTorso", "LowerTorso", "LeftHand", "RightHand", "LeftFoot", "RightFoot" }
local MAX_SEE_THROUGH = 4 -- glass panes and the like a ray passes on its way
local MAX_STEPS = 24 -- with the unseen parts it steps past, such as smooth stair slopes and invisible guards

local function isAlive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:GetAttribute("CombatHealth") ~= 0
end

-- The clouds of dust in the air right now (DestructionEffects makes one anchor part for each).
local function dustClouds(): { { center: Vector3, radius: number } }
	local clouds = {}
	local folder = Workspace:FindFirstChild("DestructionEffects")
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") and child:FindFirstChildOfClass("ParticleEmitter") then
				table.insert(
					clouds,
					{ center = child.Position, radius = child.Size.X / 2 + Config.dustSpread }
				)
			end
		end
	end
	return clouds
end

local function isClear(from: Vector3, to: Vector3, bodies: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodies
	local panes = 0
	for _ = 1, MAX_STEPS do
		local hit = Workspace:Raycast(from, to - from, params)
		if not hit then
			return true
		end
		if hit.Instance.Transparency < 0.3 or hit.Instance:IsA("Terrain") then
			return false
		end
		if hit.Instance.Transparency < 1 then
			panes += 1
			if panes > MAX_SEE_THROUGH then
				return false
			end
		end
		params:AddToFilter(hit.Instance)
	end
	return false
end

-- How near the middle of the screen the body is seen, in half screen heights, or nil when it is not seen.
local function look(
	camera: Camera,
	model: Model,
	bodies: { Instance },
	clouds: { { center: Vector3, radius: number } }
): number?
	local eye = camera.CFrame.Position
	local middle = camera.ViewportSize / 2
	for _, name in POINTS do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			continue
		end
		local at = part.Position
		local point, onScreen = camera:WorldToViewportPoint(at)
		if not onScreen or not isClear(eye, at, bodies) then
			continue
		end
		local dusty = false
		for _, cloud in clouds do
			dusty = dusty or OutlineRules.crosses(eye, at, cloud.center, cloud.radius)
		end
		if not dusty then
			return (Vector2.new(point.X, point.Y) - middle).Magnitude / middle.Y
		end
	end
	return nil
end

function EnemyOutline.new()
	local shown: { [Model]: Shown } = {}
	local last = os.clock()

	local api = {}

	-- Call every frame with every enemy there is.
	function api.update(camera: Camera, targets: { Target })
		local now = os.clock()
		local passed = math.min(now - last, 0.1)
		last = now

		local bodies: { Instance } = {}
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(bodies, player.Character)
			end
		end
		for _, target in targets do
			table.insert(bodies, target.model)
		end
		local clouds = dustClouds()

		local colors: { [Model]: Color3 } = {}
		local candidates: { OutlineRules.Candidate<Model> } = {}
		local held: { [Model]: boolean } = {}
		for model, entry in shown do
			held[model] = entry.unseen == 0
		end
		for _, target in targets do
			local model = target.model
			if not isAlive(model) then
				continue
			end
			colors[model] = target.color
			local offCentre = look(camera, model, bodies, clouds)
			if offCentre then
				local distance = (model:GetPivot().Position - camera.CFrame.Position).Magnitude
				table.insert(candidates, { key = model, distance = distance, offCentre = offCentre })
			end
		end
		local chosen = OutlineRules.pick(candidates, held, Config.max, Config.keep)

		for model in chosen do
			if not shown[model] then
				local highlight = Instance.new("Highlight")
				highlight.Name = "EnemyOutline"
				highlight.FillTransparency = 1
				highlight.OutlineTransparency = 1
				highlight.DepthMode = Enum.HighlightDepthMode.Occluded
				highlight.Adornee = model
				highlight.Parent = camera
				shown[model] = { highlight = highlight, strength = 0, unseen = 0 }
			end
		end
		for model, entry in shown do
			local color = colors[model]
			if chosen[model] then
				entry.unseen = 0
				entry.strength = math.min(1, entry.strength + passed / Config.fadeIn)
			else
				entry.unseen += passed
				if entry.unseen > Config.grace then
					entry.strength -= passed / Config.fadeOut
				end
			end
			-- Off at once on a dead or vanished body.
			if not color or entry.strength <= 0 then
				entry.highlight:Destroy()
				shown[model] = nil
				continue
			end
			entry.highlight.OutlineColor = color
			entry.highlight.OutlineTransparency = 1 - entry.strength * (1 - Config.transparency)
		end
	end

	return api
end

return EnemyOutline
