--!strict
-- Checks with real key presses, seen from the client, with how far the server corrected the prediction.
-- In a playtest, from the client's command bar (it needs plugin rights to press keys):
--   print(require(game.ReplicatedStorage.KeyChecks)())
-- Takes about 50 seconds. Run it again with simulated lag (settings().Network) to compare the corrections.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

return function(): string
	local lines: { string } = {}
	local failed = 0

	local player = Players.LocalPlayer
	local root = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	local camera = workspace.CurrentCamera :: Camera
	local setup = ReplicatedStorage:FindFirstChild("PortalTestSetup") :: RemoteFunction
	local kick = ReplicatedStorage:FindFirstChild("PortalTestKick") :: RemoteFunction
	local container = workspace:FindFirstChild("Portals") :: Model
	local keyboard = (UserInputService :: any):CreateVirtualInput()

	-- What was predicted for each step, to compare with when the step runs again after a correction.
	type Step = { position: Vector3, trips: number, portal: Vector3 }
	local steps: { [number]: Step } = {}
	local worst, corrected, tripsUndone, portalMoved, replayed = 0, 0, 0, 0, 0
	local portalA = container:FindFirstChild(`{player.UserId}A`) :: BasePart
	local probe = RunService:BindToSimulation(function()
		local step = math.round(time() * 60)
		local now = {
			position = root.Position,
			trips = portalState(root):GetAttribute("PortalTrips") :: number,
			portal = portalA.Position,
		}
		local predicted = steps[step]
		if RunService:IsResimulating() and predicted then
			local distance = (predicted.position - now.position).Magnitude
			worst = math.max(worst, distance)
			corrected += if distance > 0.1 then 1 else 0
			tripsUndone += if predicted.trips ~= now.trips then 1 else 0
		end
		-- Any mismatch at all makes steps run again, in the portal parts or the attributes too.
		replayed += if RunService:IsResimulating() then 1 else 0
		if RunService:IsResimulating() and predicted then
			portalMoved = math.max(portalMoved, (predicted.portal - now.portal).Magnitude)
		end
		steps[step] = now
	end, Enum.StepFrequency.Hz60, 2001)

	local function check(name: string, ok: boolean, detail: string)
		failed += if ok then 0 else 1
		local line = string.format(
			"%s  %s: %s | worst correction %.2f studs, %d steps over 0.1, %d steps with a trip changed, portal A off by %.2f, %d steps replayed",
			if ok then "pass" else "FAIL",
			name,
			detail,
			worst,
			corrected,
			tripsUndone,
			portalMoved,
			replayed
		)
		print(line)
		table.insert(lines, line)
	end
	local function arrange(at: CFrame, a: CFrame?, b: CFrame?)
		setup:InvokeServer(at, a, b)
		camera.CFrame = at
		task.wait(1) -- the correction that this causes isn't what is being measured
		worst, corrected, tripsUndone, portalMoved, replayed = 0, 0, 0, 0, 0
	end
	local function trips(): number
		return portalState(root):GetAttribute("PortalTrips") :: number
	end
	local function press(key: Enum.KeyCode, seconds: number)
		keyboard:SendKey(true, key)
		task.wait(seconds)
		keyboard:SendKey(false, key)
	end
	local function facing(x: number, y: number, z: number, look: Vector3): CFrame
		return CFrame.lookAlong(Vector3.new(x, y, z), look)
	end

	local NORTH, SOUTH, EAST = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0)
	local CENTRE = Config.Size.Y / 2 + 0.02 -- of a portal on the floor
	local FLOOR = 3.43 -- the root's height when standing
	local start = facing(30, FLOOR, -85, NORTH)
	local north = facing(30, CENTRE, -100, SOUTH)

	-- Baseline: the same walk with no portals.
	arrange(facing(30, FLOOR, -50, NORTH))
	press(Enum.KeyCode.W, 1.5)
	task.wait(0.5)
	check("walking, no portal", true, `at {root.Position}`)

	-- Placing with F and G.
	local function place(name: string, key: Enum.KeyCode, slot: string, aim: Vector3, expected: Vector3)
		local part = container:FindFirstChild(`{player.UserId}{slot}`) :: BasePart
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, aim)
		task.wait(0.3)
		worst, corrected, tripsUndone, portalMoved, replayed = 0, 0, 0, 0, 0
		local pressed = os.clock()
		keyboard:SendKey(true, key)
		while part:GetAttribute("Placed") ~= true and os.clock() - pressed < 1 do
			RunService.PreRender:Wait()
		end
		local delay = (os.clock() - pressed) * 1000
		keyboard:SendKey(false, key)
		task.wait(0.6)
		local ok = part:GetAttribute("Placed") == true and (part.Position - expected).Magnitude < 1
		check(name, ok, string.format("at %s, %.0f ms after the key", tostring(part.Position), delay))
	end
	arrange(facing(30, FLOOR, -70, NORTH))
	place("F places A", Enum.KeyCode.F, "A", Vector3.new(30, 3, -100), north.Position)
	place("G places B", Enum.KeyCode.G, "B", Vector3.new(60, 3, -100), Vector3.new(60, CENTRE, -100))
	local wall = workspace:FindFirstChild("North_red", true) :: BasePart
	check("the wall can let bodies in", wall.CollisionGroup == Config.WallGroup, wall.CollisionGroup)
	camera.CFrame = CFrame.lookAt(camera.CFrame.Position, Vector3.new(30, 0, -90))
	task.wait(0.3)
	local refusedBefore = portalState(root):GetAttribute("PortalRefusedAt") :: number
	press(Enum.KeyCode.F, 0.1)
	task.wait(0.5)
	local refusedAt = portalState(root):GetAttribute("PortalRefusedAt") :: number
	check("Q at the floor is refused", refusedAt > refusedBefore, `PortalRefusedAt {refusedAt}`)

	-- A plain wall, one that is not a designed spot.
	arrange(facing(40, FLOOR, -25, NORTH))
	camera.CFrame = CFrame.lookAt(camera.CFrame.Position, Vector3.new(40, 6, -39))
	task.wait(0.3)
	refusedBefore = portalState(root):GetAttribute("PortalRefusedAt") :: number
	press(Enum.KeyCode.F, 0.1)
	task.wait(0.5)
	local why = portalState(root):GetAttribute("PortalRefusedWhy")
	check(
		"F on a plain wall is refused as not a gate",
		(portalState(root):GetAttribute("PortalRefusedAt") :: number) > refusedBefore and why == 2,
		`reason {why}`
	)

	-- Placing on the move: strafing and turning, a new spot each time.
	for round = 1, 3 do
		arrange(facing(5 + 5 * round, FLOOR, -50, NORTH))
		local refused = portalState(root):GetAttribute("PortalRefusedAt")
		-- A set angle per frame. By the clock, one long frame could swing the aim onto a pillar.
		RunService:BindToRenderStep("KeyChecksTurn", Enum.RenderPriority.Camera.Value - 1, function()
			camera.CFrame *= CFrame.Angles(0, -math.rad(2), 0)
		end)
		keyboard:SendKey(true, Enum.KeyCode.D)
		task.wait(0.3)
		press(Enum.KeyCode.F, 0.1)
		task.wait(0.4)
		keyboard:SendKey(false, Enum.KeyCode.D)
		RunService:UnbindFromRenderStep("KeyChecksTurn")
		task.wait(0.6)
		local placed = portalA:GetAttribute("Placed") == true
		check(
			`placing while strafing and turning, {round}`,
			placed and portalMoved < 0.01,
			`at {portalA.Position}, refused {portalState(root):GetAttribute("PortalRefusedAt") ~= refused}`
		)
	end

	-- Walking through while W stays down, so a character sent straight back would show.
	local exits = {
		{ name = "opposite", cframe = facing(-60, CENTRE, 100, NORTH) },
		{ name = "same wall", cframe = facing(60, CENTRE, -100, SOUTH) },
		{ name = "perpendicular", cframe = facing(100, CENTRE, 30, -EAST) },
		{ name = "high ledge", cframe = facing(0, 40 + CENTRE, -100, SOUTH) },
	}
	for _, exit in exits do
		arrange(start, north, exit.cframe)
		local before = trips()
		press(Enum.KeyCode.W, 1.5)
		task.wait(0.5)
		local distance = (root.Position - exit.cframe.Position):Dot(exit.cframe.LookVector)
		local look = camera.CFrame.LookVector:Dot(exit.cframe.LookVector)
		local ok = trips() - before == 1 and distance > 5 and look > 0.95
		check(
			`walking through, {exit.name}`,
			ok,
			string.format(
				"%d trip, %.1f studs out, camera %.2f along the exit, now at %s",
				trips() - before,
				distance,
				look,
				tostring(root.Position)
			)
		)
	end

	-- At speeds a movement kit may reach.
	for _, speed in { 100, 300 } do
		arrange(facing(30, FLOOR, if speed == 300 then -80 else -96, NORTH), north, exits[3].cframe)
		local before = trips()
		local step = kick:InvokeServer(Vector3.new(0, 0, -speed))
		local push = RunService:BindToSimulation(function()
			if math.round(time() * 60) == step then
				root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
			end
		end, Enum.StepFrequency.Hz60, 1999)
		task.wait(2)
		push:Disconnect()
		check(`thrown in at {speed}, perpendicular`, trips() - before == 1, `{trips() - before} trip`)
	end

	-- Already pressed against the wall when the other end opens.
	arrange(facing(30, FLOOR, -95, NORTH), north)
	local before = trips()
	keyboard:SendKey(true, Enum.KeyCode.W)
	task.wait(1)
	local pressedAt = root.Position.Z + 100
	setup:InvokeServer(nil, north, exits[1].cframe)
	task.wait(0.8)
	keyboard:SendKey(false, Enum.KeyCode.W)
	task.wait(0.3)
	check(
		"pressed when the server opens the exit",
		trips() - before == 1,
		string.format("stood %.2f from the wall", pressedAt)
	)

	-- Sideways, where the shoulders are what meets the wall.
	arrange(facing(30, FLOOR, -95, EAST), north)
	before = trips()
	keyboard:SendKey(true, Enum.KeyCode.A)
	task.wait(1)
	pressedAt = root.Position.Z + 100
	setup:InvokeServer(nil, north, exits[1].cframe)
	task.wait(0.5)
	keyboard:SendKey(false, Enum.KeyCode.A)
	task.wait(0.3)
	check(
		"the same, sideways",
		trips() - before == 1,
		string.format(
			"stood %.2f from the wall, %d trips, now at %s",
			pressedAt,
			trips() - before,
			tostring(root.Position)
		)
	)

	-- Backing straight into the portal just left.
	arrange(start, north, exits[1].cframe)
	before = trips()
	keyboard:SendKey(true, Enum.KeyCode.W)
	local deadline = os.clock() + 2
	while trips() == before and os.clock() < deadline do
		RunService.PreRender:Wait()
	end
	keyboard:SendKey(false, Enum.KeyCode.W)
	press(Enum.KeyCode.S, 0.8)
	task.wait(0.3)
	check("turning back at once", trips() - before == 2, `{trips() - before} trips`)

	-- Holding back just before the crossing: carried through, then back again rather than stuck at the exit wall.
	-- Braking takes about a step, so some tries stop short of the portal.
	local carried, returned = 0, 0
	for _ = 1, 6 do
		arrange(facing(30, FLOOR, -90, NORTH), north, exits[1].cframe)
		before = trips()
		keyboard:SendKey(true, Enum.KeyCode.W)
		deadline = os.clock() + 2
		while trips() == before and root.Position.Z + 100 > 0.3 and os.clock() < deadline do
			RunService.PreRender:Wait()
		end
		keyboard:SendKey(false, Enum.KeyCode.W)
		press(Enum.KeyCode.S, 0.7)
		task.wait(0.15)
		carried += if trips() > before then 1 else 0
		returned += if trips() - before == 2 then 1 else 0
	end
	check(
		"holding back while crossing",
		carried > 0 and returned == carried,
		`{returned} of {carried} returned`
	)

	-- Falling past the opening while pushing into the wall.
	local high = facing(-30, 20, -100, SOUTH)
	arrange(facing(-30, 55, -98.5, NORTH), high, exits[2].cframe)
	before = trips()
	setup:InvokeServer(facing(-30, 55, -98.5, NORTH), high, exits[2].cframe)
	keyboard:SendKey(true, Enum.KeyCode.W)
	task.wait(0.2)
	worst, corrected, tripsUndone, portalMoved, replayed = 0, 0, 0, 0, 0
	task.wait(0.8)
	keyboard:SendKey(false, Enum.KeyCode.W)
	task.wait(0.5)
	check("falling past while pushing in", trips() - before == 1, `ended at {root.Position}`)

	probe:Disconnect()
	setup:InvokeServer(CFrame.new(0, 5, 0))
	table.insert(lines, `{#lines - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
