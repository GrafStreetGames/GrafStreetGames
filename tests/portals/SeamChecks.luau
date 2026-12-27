--!strict
-- Measures how smooth a crossing looks, on every drawn frame. In a playtest, from the client's command bar:
--   print(require(game.ReplicatedStorage.SeamChecks)())
-- Takes about 90 seconds. Pass a list of speeds to run fewer. Run it again with simulated lag to compare.
--
-- Both sides of the portal are unfolded into one straight space, where a perfect crossing is an ordinary piece of
-- movement. Every frame the eye should move by its speed times the simulated time that passed. What is left over is
-- the jump the player sees.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Drive = require(ReplicatedStorage:WaitForChild("Drive") :: ModuleScript) :: any
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)

local SPEEDS = { 16, 36, 64, 100, 300 }
local WINDOW = 0.35 -- seconds around the crossing that count
local MAX_JUMP = 0.25 -- studs
local MAX_TURN = 0.5 -- degrees

type Frame = { camera: CFrame, time: number, trips: number, delta: number, velocity: Vector3 }

local function median(values: { number }): number
	table.sort(values)
	return values[math.max(1, #values // 2)] or 0
end

return function(speeds: { number }?): string
	local lines: { string } = {}
	local failed = 0
	local player = Players.LocalPlayer
	local character = player.Character :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local camera = workspace.CurrentCamera :: Camera
	local setup = ReplicatedStorage:FindFirstChild("PortalTestSetup") :: RemoteFunction
	local drive = ReplicatedStorage:FindFirstChild("PortalTestDrive") :: RemoteFunction

	local half = Config.Size.Y / 2
	local feet = humanoid.HipHeight + root.Size.Y / 2
	local function wall(x: number, y: number, z: number, look: Vector3): CFrame
		return CFrame.lookAlong(Vector3.new(x, y, z), look)
	end
	local NORTH, SOUTH, WEST = -Vector3.zAxis, Vector3.zAxis, -Vector3.xAxis
	local low, high = half + 0.02, 30
	local exits = {
		{
			name = "opposite",
			at = function(y: number)
				return wall(30, y, 100, NORTH)
			end,
		},
		{
			name = "perpendicular",
			at = function(y: number)
				return wall(100, y, 30, WEST)
			end,
		},
		{
			name = "same wall",
			at = function(y: number)
				return wall(60, y, -100, SOUTH)
			end,
		},
	}
	local ways = {
		{ name = "running", height = low, direction = NORTH },
		{ name = "strafing", height = low, direction = Vector3.new(0.5, 0, -0.866) },
		{ name = "falling", height = high, direction = Vector3.new(0, -0.8, -0.6) },
	}

	for _, way in ways do
		for _, exitCase in exits do
			for _, speed in speeds or SPEEDS do
				local entry, exit = wall(30, way.height, -100, SOUTH), exitCase.at(way.height)
				local velocity = way.direction * speed
				local lead = math.min(0.5, 20 / speed)
				-- The root passes through the plane at standing height, or in the middle when falling.
				local through = entry * Vector3.new(0, if way.height == low then feet - half else 0.5, 0)
				local start = CFrame.lookAlong(through - velocity * lead, NORTH)
				setup:InvokeServer(nil, entry, exit)
				local plan = {
					step = 0,
					length = 90,
					start = start,
					velocity = velocity,
					entry = entry,
					exit = exit,
				}
				plan.step = drive:InvokeServer(plan)
				local bound = Drive.bind(root, plan)
				camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, NORTH)

				local frames: { Frame } = {}
				RunService:BindToRenderStep(
					"SeamChecks",
					Enum.RenderPriority.Last.Value + 1,
					function(delta: number)
						local elapsed = Drive.now() - plan.step
						local tripStep = root:GetAttribute("TestTripStep") :: number?
						local isOver = tripStep and tripStep > plan.step and Drive.now() - tripStep > 12
						if elapsed > 2 and elapsed < plan.length and not isOver then
							table.insert(frames, {
								camera = camera.CFrame,
								time = time(),
								trips = root:GetAttribute("PortalTrips") :: number,
								delta = delta,
								velocity = root.AssemblyLinearVelocity,
							})
						end
					end
				)
				while
					Drive.now() <= plan.step
					or root:GetAttribute("TestTripStep") == 0 and Drive.now() < plan.step + plan.length
				do
					task.wait()
				end
				task.wait(0.3)
				RunService:UnbindFromRenderStep("SeamChecks")
				bound:Disconnect()

				-- The frame that first shows the trip, and each frame's eye in the space of the entry side.
				local back = PortalMath.transform(exit, entry)
				local crossing: number? = nil
				local unfolded: { CFrame } = {}
				for index, frame in frames do
					if not crossing and frame.trips ~= frames[1].trips then
						crossing = index
					end
					local here, there = frame.camera, back * frame.camera
					local last = if index > 1 then unfolded[index - 1].Position else start.Position
					local isHere = (here.Position - last).Magnitude < (there.Position - last).Magnitude
					unfolded[index] = if isHere then here else there
				end
				local name = `{way.name} at {speed}, {exitCase.name}`
				if not crossing then
					failed += 1
					table.insert(lines, `FAIL  {name}: never crossed, at {root.Position}`)
					continue
				end

				-- What a Humanoid's braking takes off the speed is in every frame alike, so the median counts as none.
				local jump, turn, slowest = 0, 0, 0
				local jumps: { number }, deltas: { number } = {}, {}
				for index = 2, #frames do
					local frame, previous = frames[index], frames[index - 1]
					local simulated = frame.time - previous.time
					local moved = unfolded[index].Position - unfolded[index - 1].Position
					-- Along the wall and into it. The head bobs, and the floor can lift the body.
					local off = moved - velocity * simulated
					if way.height == low then
						off *= Vector3.new(1, 0, 1)
					end
					local dot = unfolded[index].LookVector:Dot(unfolded[index - 1].LookVector)
					table.insert(jumps, off.Magnitude)
					table.insert(deltas, frame.delta)
					if math.abs(frame.time - frames[crossing].time) < WINDOW then
						jump = math.max(jump, off.Magnitude)
						turn = math.max(turn, math.deg(math.acos(math.clamp(dot, -1, 1))))
						slowest = math.max(slowest, frame.delta)
					end
				end
				local usual = median(jumps)
				local ok = jump - usual < MAX_JUMP and turn < MAX_TURN
				failed += if ok then 0 else 1
				local line = string.format(
					"%s  %s: eye jump %.2f (median %.2f) studs, turn %.2f degrees, slowest frame %.1f (median %.1f) ms",
					if ok then "pass" else "FAIL",
					name,
					jump,
					usual,
					turn,
					slowest * 1000,
					median(deltas) * 1000
				)
				table.insert(lines, line)
			end
		end
	end
	setup:InvokeServer(CFrame.new(0, 5, 0))
	table.insert(lines, `{#lines - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
