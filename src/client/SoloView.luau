--!strict
-- Studio only. The camera is moved after input and restored before the next
-- camera update, so running sideways on screen never changes the wish vector.
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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
	RunService:BindToRenderStep("SoloView", Enum.RenderPriority.Character.Value + 2, function()
		if not enabled then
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
		local focus = root.Position
			- Vector3.yAxis * (if root:GetAttribute("MoveState") == "Slide" then 0.95 else 0.18)
		local offset = offsets[angle]
		local wall = root:GetAttribute("MoveRunNormal")
		if angle == 1 and root:GetAttribute("MoveState") == "WallRun" and typeof(wall) == "Vector3" then
			offset = Vector3.new(if wall:Dot(eye.RightVector) < 0 then -4 else 4, 1, 7)
		end
		local flat = Vector3.new(eye.LookVector.X, 0, eye.LookVector.Z)
		local orientation = if angle == 1 or flat.Magnitude < 0.001
			then eye
			else CFrame.lookAlong(Vector3.zero, flat)
		local delta = orientation:VectorToWorldSpace(offset)
		params.ExcludeInstances = { character, camera }
		local hit = workspace:Spherecast(focus, 0.28, delta, params)
		if hit then
			delta = delta.Unit * math.max(0.15, hit.Distance - 0.08)
		end
		previous = eye
		camera.CFrame = CFrame.lookAt(focus + delta, focus, Vector3.yAxis)
		applied = camera.CFrame
	end)
end
return SoloView
