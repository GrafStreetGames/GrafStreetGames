--!strict
-- Studio only. The camera is moved after input and restored before the next
-- camera update, so running sideways on screen never changes the wish vector.
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local config = require(game:GetService("ReplicatedStorage").Shared.Config.MovementConfig)
local SoloView = {}
local studio = RunService:IsStudio()
local enabled = studio and script:GetAttribute("StartInPreview") == true
local angle = 1
local offsets =
	{ Vector3.new(3, 1.8, 8), Vector3.new(8, 0.85, 0), Vector3.new(-2, 1, -8), Vector3.new(-8, 0.85, 0) }
local previous: CFrame? = nil
local applied: CFrame? = nil

function SoloView.active(): boolean
	return enabled
end

if studio then
	script:GetAttributeChangedSignal("StartInPreview"):Connect(function()
		enabled = script:GetAttribute("StartInPreview") == true
	end)
	Input.InputBegan:Connect(function(input, handled)
		if handled or Input:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.K then
			enabled = not enabled
		elseif input.KeyCode == Enum.KeyCode.J and enabled then
			angle = angle % #offsets + 1
		end
	end)
	RunService:BindToRenderStep("SoloViewRestore", Enum.RenderPriority.Camera.Value - 5, function()
		local camera = workspace.CurrentCamera
		if previous and camera and camera.CFrame == applied then
			camera.CFrame = previous
		end
		previous, applied = nil, nil
	end)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local shoulder = 1
	local chase = offsets[1]
	RunService:BindToRenderStep("SoloView", Enum.RenderPriority.Character.Value + 2, function(dt)
		if not enabled then
			chase, shoulder = offsets[1], 1
			return
		end
		local camera = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not camera
			or not character
			or not root
			or not root:IsA("BasePart")
			or not camera:FindFirstChild("VisibleAvatar")
		then
			return
		end
		local eye = camera.CFrame
		local drop = (root:GetAttribute("MoveEyeDrop") :: number?) or 0
		local focus = root.Position - Vector3.yAxis * (0.18 + 0.77 * drop / config.SlideCameraDrop)
		local offset = offsets[angle]
		local wall = root:GetAttribute("MoveRunNormal")
		if angle == 1 then
			if root:GetAttribute("MoveState") == "WallRun" and typeof(wall) == "Vector3" then
				local side = wall:Dot(eye.RightVector)
				local left = if math.abs(side) < 0.1 then chase.X < 0 else side < 0
				offset = Vector3.new(if left then -4 else 4, 1, 7)
			end
			-- Ease just the offset. The camera still follows the root without lag.
			chase = chase:Lerp(offset, 1 - math.exp(-config.WallBankEase * dt))
			offset = chase
		end
		local flat = Vector3.new(eye.LookVector.X, 0, eye.LookVector.Z)
		local orientation = if angle == 1 or flat.Magnitude < 0.001
			then eye
			else CFrame.lookAlong(Vector3.zero, flat)
		local delta = orientation:VectorToWorldSpace(offset)
		params.ExcludeInstances = { character, camera }
		local hit = workspace:Spherecast(focus, 0.28, delta, params)
		-- Beside a wall, give up the shoulder offset before zooming into the body.
		if angle == 1 then
			local available = if hit then math.clamp((hit.Distance - 0.08) / delta.Magnitude, 0, 1) else 1
			shoulder = math.min(available, shoulder + dt * 4)
			if shoulder < 1 then
				delta = orientation:VectorToWorldSpace(Vector3.new(offset.X * shoulder, offset.Y, offset.Z))
				hit = workspace:Spherecast(focus, 0.28, delta, params)
			end
		end
		if hit then
			delta = delta.Unit * math.max(0.15, hit.Distance - 0.08)
		end
		previous = eye
		camera.CFrame = CFrame.lookAt(focus + delta, focus, Vector3.yAxis)
		applied = camera.CFrame
	end)
end
return SoloView
