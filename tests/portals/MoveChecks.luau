--!strict
-- Takes every movement ability through a portal with real key presses, seen from the client. The trip has to keep the
-- ability going, keep its speed, and never be corrected by the server.
-- In a playtest, from the client's command bar (it needs plugin rights to press keys):
--   print(require(game.ReplicatedStorage.MoveChecks)())
-- Takes about a minute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local portalState = require(ReplicatedStorage.Shared.PortalState)

local AFTER = 12 -- steps after the trip that are looked at
local KEEP = 0.85 -- share of the speed that has to be left at every one of them

type Step = { state: string, velocity: Vector3, position: Vector3, fuel: number, trips: number }

return function(only: string?, frameTime: number?): string
	local lines: { string } = {}
	local failed, count = 0, 0

	local player = Players.LocalPlayer
	local root = (player.Character or player.CharacterAdded:Wait()):WaitForChild(
			"HumanoidRootPart"
		) :: BasePart
	local camera = workspace.CurrentCamera :: Camera
	local setup = ReplicatedStorage:FindFirstChild("PortalTestSetup") :: RemoteFunction
	local keyboard = (UserInputService :: any):CreateVirtualInput()

	local steps: { Step } = {}
	local byTime: { [number]: Vector3 } = {}
	local worst = 0
	local probe = RunService:BindToSimulation(function()
		local step = math.round(time() * 60)
		if RunService:IsResimulating() then
			if byTime[step] then
				worst = math.max(worst, (byTime[step] - root.Position).Magnitude)
			end
		else
			table.insert(steps, {
				state = root:GetAttribute("MoveState") :: string,
				velocity = root.AssemblyLinearVelocity,
				position = root.Position,
				fuel = root:GetAttribute("MoveFuel") :: number,
				trips = portalState(root):GetAttribute("PortalTrips") :: number,
			})
		end
		byTime[step] = root.Position
	end, Enum.StepFrequency.Hz60, 2001)

	-- Makes every frame take this long, as on a slow computer.
	local slow = RunService.PreRender:Connect(function()
		local from = os.clock()
		while os.clock() - from < (frameTime or 0) do
		end
	end)

	local held: { Enum.KeyCode } = {}
	local function down(key: Enum.KeyCode)
		keyboard:SendKey(true, key)
		table.insert(held, key)
	end
	local function up(key: Enum.KeyCode)
		keyboard:SendKey(false, key)
		local index = table.find(held, key)
		if index then
			table.remove(held, index)
		end
	end
	-- The steps around a moment, for working out what went wrong.
	local function trace(around: number, entry: CFrame): string
		local parts: { string } = {}
		for index = math.max(1, around - 24), math.min(#steps, around + 14) do
			local step = steps[index]
			local at = entry:PointToObjectSpace(step.position)
			local velocity = entry:VectorToObjectSpace(step.velocity)
			table.insert(
				parts,
				string.format(
					"      %d %s at %.1f %.1f %.1f going %.0f %.0f %.0f",
					index - around,
					step.state,
					at.X,
					at.Y,
					-at.Z,
					velocity.X,
					velocity.Y,
					-velocity.Z
				)
			)
		end
		return table.concat(parts, "\n")
	end
	local function trips(): number
		return portalState(root):GetAttribute("PortalTrips") :: number
	end
	local function waitUntil(done: () -> boolean, seconds: number)
		local deadline = os.clock() + seconds
		while not done() and os.clock() < deadline do
			RunService.PreRender:Wait()
		end
	end

	local Key = Enum.KeyCode
	local HALF = Config.Size / 2
	local NORTH, SOUTH, EAST, WEST = -Vector3.zAxis, Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis
	local FLOOR = 3.43 -- the root's height when standing
	local function wall(x: number, y: number, z: number, out: Vector3): CFrame
		return CFrame.lookAlong(Vector3.new(x, y, z), out)
	end
	local LOW, HIGH = HALF.Y + 0.02, HALF.Y + 5
	local exits = {
		{ name = "opposite", at = wall(-60, LOW, 100, NORTH), high = wall(-60, HIGH, 100, NORTH) },
		{ name = "perpendicular", at = wall(100, LOW, 30, WEST), high = wall(100, HIGH, 30, WEST) },
		{ name = "same wall", at = wall(60, LOW, -100, SOUTH), high = wall(60, HIGH, -100, SOUTH) },
	}

	type Case = {
		name: string,
		from: CFrame,
		entry: CFrame,
		high: boolean?,
		lift: number?,
		keys: () -> (),
		state: string?, -- what it has to be before the trip and right after it
		enters: boolean?,
	}
	local northLow, northHigh = wall(30, LOW, -100, SOUTH), wall(30, HIGH, -100, SOUTH)
	local cases: { Case } = {
		{
			name = "sprint",
			from = wall(30, FLOOR, -70, NORTH),
			entry = northLow,
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
			end,
		},
		{
			name = "slide",
			from = wall(30, FLOOR, -70, NORTH),
			entry = northLow,
			state = "Slide",
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.Z < -86
				end, 2)
				down(Key.LeftControl)
			end,
		},
		{
			name = "jump",
			from = wall(30, FLOOR, -70, NORTH),
			entry = northHigh,
			high = true,
			state = "Airborne",
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.Z < -86
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
			end,
		},
		{
			name = "jetpack",
			from = wall(30, FLOOR, -70, NORTH),
			entry = wall(30, HALF.Y + 9, -100, SOUTH),
			high = true,
			state = "Jetpack",
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.Z < -84
				end, 2)
				down(Key.Space)
			end,
		},
		{
			-- Along the north wall, into a portal in the east wall at its end.
			name = "wall run into a portal ahead",
			from = wall(60, FLOOR, -98, EAST),
			entry = wall(100, HALF.Y + 9, -100 + HALF.X + 0.2, WEST),
			high = true,
			state = "WallRun",
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.X > 68
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
			end,
		},
		{
			-- Kicked off the north wall into a portal in the east wall.
			name = "wall jump",
			from = wall(50, FLOOR, -98, EAST),
			entry = wall(100, HALF.Y + 9.5, -92, WEST),
			high = true,
			lift = 12, -- so it does not land, and brake, while it is looked at
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.X > 55
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
				waitUntil(function()
					return root.Position.X > 78
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
			end,
		},
		{
			name = "walk",
			from = wall(30, FLOOR, -90, NORTH),
			entry = northLow,
			keys = function()
				down(Key.W)
			end,
		},
		{
			-- In the air at 45 degrees: the wall beside the opening must not catch it as a run.
			name = "jump in at an angle",
			from = CFrame.lookAlong(Vector3.new(6, FLOOR, -76), (NORTH + EAST).Unit),
			entry = northHigh,
			high = true,
			state = "Airborne",
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.Z < -91
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
			end,
		},
		{
			name = "wall run past a portal",
			from = wall(-10, FLOOR, -98, EAST),
			entry = northHigh,
			high = true,
			enters = false,
			keys = function()
				down(Key.LeftShift)
				down(Key.W)
				waitUntil(function()
					return root.Position.X > 2
				end, 2)
				down(Key.Space)
				task.wait(0.1)
				up(Key.Space)
			end,
		},
	}

	for _, case in cases do
		if only and case.name ~= only then
			continue
		end
		for _, exit in exits do
			if case.enters == false and exit.name ~= "opposite" then
				continue
			end
			setup:InvokeServer(
				case.from,
				case.entry,
				(if case.high then exit.high else exit.at) + Vector3.yAxis * (case.lift or 0)
			)
			camera.CFrame = case.from
			task.wait(0.8)
			table.clear(steps)
			table.clear(byTime)
			worst = 0
			local before = trips()
			case.keys()
			if case.enters == false then
				waitUntil(function()
					return root.Position.X > 45
				end, 2.5)
			else
				waitUntil(function()
					return trips() ~= before
				end, 2.5)
				task.wait(0.35)
			end
			for index = #held, 1, -1 do
				up(held[index])
			end

			local at: number? = nil
			for index, step in steps do
				if step.trips ~= before then
					at = index
					break
				end
			end
			count += 1
			local name = `{case.name}, {exit.name}`
			if case.enters == false then
				local slowest = math.huge
				local ran = true
				for _, step in steps do
					if step.position.X > 25 and step.position.X < 40 then
						slowest = math.min(slowest, step.velocity.X)
						ran = ran and step.state == "WallRun"
					end
				end
				local ok = not at and slowest > 30 and slowest < 1000 and ran
				failed += if ok then 0 else 1
				table.insert(
					lines,
					string.format(
						"%s  %s: %s, %s, slowest beside it %.1f, now at %s, worst correction %.2f",
						if ok then "pass" else "FAIL",
						name,
						if at then "went in" else "stayed out",
						if ran then "ran all along" else "the run was broken",
						slowest,
						tostring(root.Position),
						worst
					)
				)
			elseif not at or at < 3 then
				failed += 1
				table.insert(
					lines,
					`FAIL  {name}: never went in, {root:GetAttribute("MoveState")} at {root.Position}`
				)
				local closest = 1
				for index, step in steps do
					local far = (step.position - case.entry.Position).Magnitude
					if far < (steps[closest].position - case.entry.Position).Magnitude then
						closest = index
					end
				end
				table.insert(lines, trace(closest, case.entry))
			else
				local out = exit.at.LookVector
				local entered = steps[at - 1]
				local into = -case.entry.LookVector
				local speed = entered.velocity:Dot(into)
				local slowest, turned = math.huge, 0
				local states: { string } = {}
				for index = at, math.min(at + AFTER, #steps) do
					local flat = steps[index].velocity * Vector3.new(1, 0, 1)
					slowest = math.min(slowest, steps[index].velocity:Dot(out))
					if flat.Magnitude > 1 then
						local wanted = math.abs((entered.velocity * Vector3.new(1, 0, 1)).Unit:Dot(into))
						turned = math.max(turned, wanted - flat.Unit:Dot(out))
					end
					if states[#states] ~= steps[index].state then
						table.insert(states, steps[index].state)
					end
				end
				local kept = slowest / speed
				local ok = kept > KEEP
					and worst < 0.1
					and trips() - before == 1
					and (
						not case.state
						or (
							entered.state == case.state
							and (case.state == "WallRun" or states[1] == case.state)
						)
					)
				failed += if ok then 0 else 1
				table.insert(
					lines,
					string.format(
						"%s  %s: in %.1f as %s, kept %.0f%%, turned %.2f, then %s, fuel %.0f to %.0f, %d trips, worst correction %.2f",
						if ok then "pass" else "FAIL",
						name,
						speed,
						entered.state,
						kept * 100,
						turned,
						table.concat(states, " > "),
						entered.fuel,
						steps[math.min(at + AFTER, #steps)].fuel,
						trips() - before,
						worst
					)
				)
				if not ok then
					table.insert(lines, trace(at, exit.at))
				end
			end
			task.wait(0.2)
		end
	end
	probe:Disconnect()
	slow:Disconnect()
	setup:InvokeServer(CFrame.new(0, 5, 0))
	table.insert(lines, `{count - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
