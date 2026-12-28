--!strict
-- A client's half of the two-player shot test in ShotRig. Idle in a normal playtest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)

local BURST = 0.42 -- seconds of fire: not enough to kill

local player = Players.LocalPlayer
local report = ReplicatedStorage:WaitForChild("ShotReport", math.huge) :: RemoteEvent

report.OnClientEvent:Connect(function(shooter: Player?, victim: Player, entry: CFrame, exit: CFrame)
	local camera = workspace.CurrentCamera :: Camera
	local body = (victim.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local context = player:FindFirstChild("GameplayContext") :: InputContext
	local function set(name: string, held: boolean)
		((context:FindFirstChild(name) :: Instance):FindFirstChild("Test") :: InputBinding):Fire(held)
	end
	local isShooter = player == shooter
	-- With lag, a client can take some seconds to catch up with what the server set up.
	local asked = os.clock()
	while
		os.clock() - asked < 15
		and (#PortalRegistry.getPlaced() < 2 or (body.Position - exit.Position).Magnitude > 20)
	do
		task.wait()
	end
	local caughtUp = os.clock() - asked
	local back = PortalMath.transform(exit, entry)
	local longest, here, there, frames = 0, 0, 0, 0
	RunService:BindToRenderStep("Duel", Enum.RenderPriority.Last.Value + 1, function()
		frames += 1
		if isShooter then
			-- At the other player as this screen draws them through the opening.
			camera.CFrame = CFrame.lookAt(camera.CFrame.Position, back * body.Position)
		end
		local folder = workspace:FindFirstChild("CombatTracers")
		for _, part in if folder then folder:GetChildren() else {} do
			if part.Name == "Tracer" then
				local head = (part :: BasePart).Position
				longest = math.max(longest, (head - (part :: any).Tail.WorldPosition).Magnitude)
				here += if (head - entry.Position).Magnitude < 20 then 1 else 0
				there += if (head - exit.Position).Magnitude < 20 then 1 else 0
			end
		end
	end)
	local before = (humanoid:GetAttribute("CombatShot") :: number?) or 0
	if isShooter then
		set("CombatZoom", true)
		task.wait(0.3)
		set("CombatShoot", true)
		task.wait(BURST)
		set("CombatShoot", false)
		set("CombatZoom", false)
	else
		task.wait(0.3 + BURST)
	end
	task.wait(0.5)
	RunService:UnbindFromRenderStep("Duel")
	local fired = ((humanoid:GetAttribute("CombatShot") :: number?) or 0) - before
	-- At a low frame rate a round can cross one of the two rooms between frames.
	local ok = longest < 80 and here + there > 0
	report:FireServer(
		string.format(
			"%s: %d fired, streak frames %d and %d, longest %.0f, %d frames, %d portals, caught up after %.1f s",
			if ok then "ok" else "bad",
			fired,
			here,
			there,
			longest,
			frames,
			#PortalRegistry.getPlaced(),
			caughtUp
		)
	)
end)
