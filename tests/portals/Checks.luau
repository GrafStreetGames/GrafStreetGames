--!strict
-- Automated checks for placing and travelling, on the greybox map. In a playtest, from the server's command bar:
--   print(require(game.ServerScriptService.PortalTests.Checks)())
-- Takes about a minute and moves the first player around. Don't touch the keys meanwhile.
-- Keys, the camera and lag are covered by KeyChecks, other players by TwoPlayers, and the view by ViewChecks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Portals)
local Drive = require(script.Parent.Drive)
local Opening = require(ReplicatedStorage.Simulation.Portals.Opening)
local Placement = require(ReplicatedStorage.Simulation.Portals.Placement)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local portalState = require(game:GetService("ReplicatedStorage").Shared.PortalState)

local HALF = Config.Size / 2
local SPEEDS = { 16, 50, 100, 300 }

type Sample = { position: Vector3, velocity: Vector3, trips: number, up: number, yaw: number }

return function(): string
	local lines: { string } = {}
	local failed = 0
	local function check(name: string, ok: boolean, detail: string)
		if not ok then
			failed += 1
		end
		local line = `{if ok then "pass" else "FAIL"}  {name}: {detail}`
		print(line) -- so a run that hangs shows where
		table.insert(lines, line)
	end

	local player = Players:GetPlayers()[1]
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local map = workspace:FindFirstChild("PortalTestMap_greybox") :: Model
	local footDepth = humanoid.HipHeight + root.Size.Y / 2

	---------------------------------------------------------------- placing

	-- Aims from `from` at `at`.
	local function find(from: Vector3, at: Vector3, others: { any }?, requireMarked: boolean?): CFrame?
		return Placement.find(from, (at - from).Unit, others or {}, { character }, requireMarked == true)
	end
	local function places(
		name: string,
		from: Vector3,
		at: Vector3,
		expected: Vector3?,
		others: { any }?,
		marked: boolean?
	)
		local cframe = find(from, at, others, marked)
		local ok = if expected
			then cframe ~= nil and (cframe.Position - expected).Magnitude < 0.05
			else cframe == nil
		local got = if cframe then tostring(cframe.Position) else "refused"
		check(name, ok, `{got}, wanted {expected or "refused"}`)
	end

	local eye = Vector3.new(0, 20, 0)
	places("north wall", eye, Vector3.new(20, 20, -100), Vector3.new(20, 20, -100))
	places("south wall", eye, Vector3.new(20, 20, 100), Vector3.new(20, 20, 100))
	places("east wall", eye, Vector3.new(100, 20, 20), Vector3.new(100, 20, 20))
	places("west wall", eye, Vector3.new(-100, 20, 20), Vector3.new(-100, 20, 20))
	local leaning = map:FindFirstChild("Leaning") :: BasePart
	for _, side in { -1, 1 } do
		local face = leaning.CFrame * CFrame.new(0, 3, side)
		local from = face.Position + leaning.CFrame.LookVector * -side * 15
		local cframe = find(from, face.Position)
		local upright = cframe ~= nil and cframe.UpVector.Y > 0.98 and math.abs(cframe.RightVector.Y) < 1e-3
		check(`leaning wall, side {side}`, upright, `{cframe or "refused"}`)
	end
	places("floor is refused", eye, Vector3.new(20, 0, 20))
	places("45 degree slope is refused", Vector3.new(-40, 30, 70), Vector3.new(-40, 6, 40))
	places("too narrow is refused", Vector3.new(-40, 10, -20), Vector3.new(-40, 10, -40))
	local loose = Instance.new("Part")
	loose.Size = Vector3.new(20, 20, 2)
	loose.CFrame = CFrame.new(0, 30, 50)
	loose.Parent = workspace
	places("unanchored part is refused", Vector3.new(0, 30, 30), Vector3.new(0, 30, 49))
	loose:Destroy()

	places("slides up off the floor", eye, Vector3.new(20, 1, -100), Vector3.new(20, HALF.Y, -100))
	places(
		"slides out of a corner",
		Vector3.new(80, 20, 0),
		Vector3.new(99, 1, -100),
		Vector3.new(100 - HALF.X, HALF.Y, -100)
	)
	places(
		"slides down from the top edge",
		eye,
		Vector3.new(20, 59, -100),
		Vector3.new(20, 60 - HALF.Y, -100)
	)
	places("slides under the ledge", eye, Vector3.new(5, 36, -100), Vector3.new(5, 38 - HALF.Y, -100))
	places(
		"slides onto the ledge",
		Vector3.new(0, 45, -50),
		Vector3.new(5, 41, -100),
		Vector3.new(5, 40 + HALF.Y, -100)
	)
	local unmarked = Vector3.new(40, 10, -39)
	places(
		"slides in from the edge of a free wall",
		unmarked + Vector3.zAxis * 20,
		unmarked + Vector3.new(9, 0, 0),
		unmarked + Vector3.new(10 - HALF.X, 0, 0)
	)

	local taken = { cframe = CFrame.lookAlong(Vector3.new(20, 20, -100), Vector3.zAxis), size = Config.Size }
	places(
		"slides off another portal",
		eye,
		Vector3.new(24, 20, -100),
		Vector3.new(20 + Config.Size.X, 20, -100),
		{ taken }
	)
	places(
		"on top of another portal and too far to slide is refused",
		eye,
		Vector3.new(20, 20, -100),
		nil,
		{ taken }
	)
	local between = {
		{ cframe = CFrame.lookAlong(Vector3.new(16, 20, -100), Vector3.zAxis), size = Config.Size },
		{ cframe = CFrame.lookAlong(Vector3.new(26, 20, -100), Vector3.zAxis), size = Config.Size },
	}
	places("no gap between two portals is refused", eye, Vector3.new(21, 20, -100), nil, between)

	local crate = Instance.new("Part")
	crate.Anchored = true
	crate.Size = Vector3.new(3, 3, 3)
	crate.CFrame = CFrame.new(20, 1.5, -97.5) -- a stud off the wall, so only the clearance finds it
	crate.Parent = workspace
	local cframe = find(eye, Vector3.new(20, 6, -100))
	check(
		"keeps clear of a crate in front",
		cframe ~= nil and cframe.Position.Y >= 3 + HALF.Y - 0.01,
		`{cframe or "refused"}`
	)
	crate:Destroy()

	places(
		"marked mode takes marked walls",
		eye,
		Vector3.new(20, 20, -100),
		Vector3.new(20, 20, -100),
		nil,
		true
	)
	places("marked mode refuses unmarked walls", unmarked + Vector3.zAxis * 20, unmarked, nil, nil, true)
	places("free mode takes unmarked walls", unmarked + Vector3.zAxis * 20, unmarked, unmarked)

	local started = os.clock()
	for _ = 1, 200 do
		find(Vector3.new(80, 20, 0), Vector3.new(99, 1, -100))
	end
	local milliseconds = (os.clock() - started) / 200 * 1000
	check(
		"cost of one placement with a corner slide",
		milliseconds < 1,
		`{string.format("%.3f", milliseconds)} ms`
	)

	-- The camera comes from the client.
	local nan = 0 / 0
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local origin = Placement.aim(CFrame.new(1e5, 0, 0), root, { character })
	check("a camera far from the head is ignored", (origin - head).Magnitude < 1, `{origin}`)
	local badOrigin = Placement.aim(CFrame.new(nan, 0, 0), root, { character })
	check("a NaN camera position is ignored", (badOrigin - head).Magnitude < 1, `{badOrigin}`)
	local _, badDirection =
		Placement.aim(CFrame.new(0, 0, 0, nan, 0, 0, 0, 1, 0, 0, 0, nan), root, { character })
	check("a NaN camera direction is refused", badDirection == nil, `{badDirection or "refused"}`)

	---------------------------------------------------------------- travelling

	local container = workspace:FindFirstChild("Portals") :: Model
	local function setPortal(slot: string, at: CFrame?, owner: number?)
		local part = container:FindFirstChild(`{owner or player.UserId}{slot}`) :: BasePart
		if at then
			part.CFrame = at
			Drive.hold(at)
		end
		part:SetAttribute("Placed", at ~= nil)
	end

	-- Samples right before and right after the simulation, so the Humanoid's own damping isn't mixed in.
	local before: Sample, after: Sample = nil :: any, nil :: any
	local launch: (() -> ())? = nil
	local drive: Vector3? = nil -- holds a speed up to the portal, as a movement kit would. Humanoids brake hard.
	local entered: { before: Sample, after: Sample }? = nil
	local function sample(): Sample
		return {
			position = root.Position,
			velocity = root.AssemblyLinearVelocity,
			trips = portalState(root):GetAttribute("PortalTrips") :: number,
			up = root.CFrame.UpVector.Y,
			yaw = portalState(root):GetAttribute("PortalYaw") :: number,
		}
	end
	local first = RunService:BindToSimulation(function()
		if launch then
			launch()
			launch = nil
		end
		if drive and not entered then
			root.AssemblyLinearVelocity = drive
		end
		before = sample()
	end, Enum.StepFrequency.Hz60, 1999)
	local last = RunService:BindToSimulation(function()
		after = sample()
		if after.trips > before.trips and not entered then
			entered = { before = before, after = after }
		end
	end, Enum.StepFrequency.Hz60, 2001)

	-- Starts `gap` studs in front of the portal, `height` above where its floor would be, at `velocity`.
	local function travel(
		name: string,
		a: CFrame,
		b: CFrame,
		gap: number,
		height: number,
		velocity: Vector3,
		owner: number?
	)
		setPortal("A", a, owner)
		setPortal("B", b, owner)
		entered = nil
		local start = a * Vector3.new(0.5, -Config.Size.Y / 2 + footDepth + height, -gap)
		local facing = CFrame.lookAlong(start, (a.LookVector * Vector3.new(-1, 0, -1)).Unit)
		launch = function()
			root.CFrame = facing
			drive = velocity
			root.AssemblyAngularVelocity = Vector3.zero
		end
		local deadline = os.clock() + 3
		while not entered and os.clock() < deadline do
			task.wait()
		end
		local trip = entered
		drive = nil
		if not trip then
			check(name, false, `never entered, ended at {root.Position} moving {root.AssemblyLinearVelocity}`)
			return
		end
		local tripsThen, speedIn, speedOut =
			trip.after.trips, trip.before.velocity.Magnitude, trip.after.velocity.Magnitude
		task.wait(0.1)
		local speedLater = root.AssemblyLinearVelocity.Magnitude
		local again = portalState(root):GetAttribute("PortalTrips") :: number - tripsThen
		local at = b:PointToObjectSpace(trip.after.position)
		local expected = b:PointToObjectSpace(PortalMath.transform(a, b) * trip.before.position)
		-- Where it comes through the plane. It starts this step a little behind it.
		local out = b:VectorToObjectSpace(trip.after.velocity)
		local flatAt = (at - out * (at.Z / out.Z)) * Vector3.new(1, 1, 0)
		local problems = {}
		if math.abs(speedIn - speedOut) > 0.1 then
			table.insert(problems, "speed changed")
		end
		local wantedVelocity = PortalMath.transform(a, b):VectorToWorldSpace(trip.before.velocity)
		if (wantedVelocity - trip.after.velocity).Magnitude > 0.1 then
			table.insert(problems, "wrong direction")
		end
		if
			(at - expected).Magnitude > Config.EntryForgiveness + 0.01
			or (flatAt - Opening.fit(Config.Size, flatAt, footDepth)).Magnitude > 0.1
		then
			table.insert(problems, `came out at {at} in the opening`)
		end
		if trip.after.up < 0.99 then
			table.insert(problems, `not upright ({trip.after.up})`)
		end
		-- What the camera does with PortalYaw has to match the way the body went. Vertical walls only.
		local flat = Vector3.new(1, 0, 1)
		local turned = CFrame.Angles(0, trip.after.yaw - trip.before.yaw, 0) * (trip.before.velocity * flat)
		local isVertical = math.abs(a.LookVector.Y) + math.abs(b.LookVector.Y) < 1e-3
		if isVertical and (turned - trip.after.velocity * flat).Magnitude > 0.1 then
			table.insert(problems, "PortalYaw doesn't match")
		end
		if again ~= 0 then
			table.insert(problems, `{again} more trips`)
		end
		local lost = (trip.before.position - start):Dot(a.LookVector)
		check(
			name,
			#problems == 0,
			string.format(
				"in %.1f, out %.1f, 0.1 s later %.1f, entered %.1f studs in %s",
				speedIn,
				speedOut,
				speedLater,
				-lost,
				table.concat(problems, "; ")
			)
		)
	end

	local function wall(from: Vector3, at: Vector3): CFrame
		return assert(find(from, at), `no room at {at}`)
	end
	local north = wall(eye, Vector3.new(30, 2, -100))
	local south = wall(eye, Vector3.new(30, 2, 100))
	local northToo = wall(eye, Vector3.new(60, 2, -100))
	local east = wall(eye, Vector3.new(100, 2, 25))
	local ledge = wall(Vector3.new(0, 45, -50), Vector3.new(0, 42, -100))
	local high = wall(eye, Vector3.new(-30, 30, -100))
	local lean = wall(leaning.CFrame * Vector3.new(0, 2, 20), leaning.CFrame * Vector3.new(0, 2, 1))
	local overhang = wall(leaning.CFrame * Vector3.new(0, 2, -20), leaning.CFrame * Vector3.new(0, 2, -1))

	local exits = {
		{ "opposite", south },
		{ "same wall", northToo },
		{ "perpendicular", east },
		{ "high ledge", ledge },
	}
	for _, exit in exits do
		for _, speed in SPEEDS do
			local name = `running at {speed}, {exit[1]}`
			travel(name, north, exit[2] :: CFrame, math.max(6, speed / 10), 0, Vector3.new(0, 0, -speed))
		end
	end
	for _, speed in SPEEDS do
		-- Falling into the opening at a slant. Steeper ones land on the lower rim, like on a window sill.
		local drift, room = math.max(16, speed * 0.6), 1
		local time = (Config.BodyRadius + room) / drift
		travel(
			`falling at {speed}, opposite`,
			high,
			south,
			Config.BodyRadius + room,
			speed * time + 2.5,
			Vector3.new(0, -speed, -drift)
		)
	end
	travel("diagonally at 300", north, east, 12, 0, Vector3.new(50, 0, -295))
	travel("into a wall leaning back", lean, east, 10, 0.5, lean.LookVector * -50)
	travel("out of a wall leaning back", north, lean, 10, 0, Vector3.new(0, 0, -50))
	travel("into an overhang", overhang, east, 10, 0.5, overhang.LookVector * -50)
	travel("out of an overhang", north, overhang, 10, 0, Vector3.new(0, 0, -50))
	travel("very fast, 1000", north, south, 40, 0, Vector3.new(0, 0, -1000))

	-- Somebody else's pair works the same.
	setPortal("A", nil)
	setPortal("B", nil)
	for _, slot in { "A", "B" } do
		local part = (container:FindFirstChild(`{player.UserId}{slot}`) :: BasePart):Clone()
		part.Name = `1{slot}`
		part:SetAttribute("OwnerId", 1)
		part.Parent = container
	end
	travel("another player's pair", north, south, 6, 0, Vector3.new(0, 0, -50), 1)
	for _, slot in { "A", "B" } do
		(container:FindFirstChild(`1{slot}`) :: Instance):Destroy()
	end

	-- One portal alone is just wall.
	setPortal("A", north)
	entered = nil
	launch = function()
		root.CFrame = CFrame.lookAlong(north * Vector3.new(0, -HALF.Y + footDepth, -6), -north.LookVector)
		drive = Vector3.new(0, 0, -50)
	end
	task.wait(0.6)
	local fromWall = root.Position.Z + 100
	drive = nil
	check(
		"an unlinked portal is wall",
		entered == nil and fromWall > 0 and fromWall < 2,
		`stopped {fromWall} from it`
	)

	-- A thin wall in front of a portal isn't jumped over, however fast.
	setPortal("B", south)
	local pane = Instance.new("Part")
	pane.Anchored = true
	pane.Size = Vector3.new(30, 20, 1)
	pane.CFrame = CFrame.new(30, 10, -96)
	pane.Parent = workspace
	entered = nil
	launch = function()
		root.CFrame = CFrame.lookAlong(Vector3.new(30, footDepth, -93.5), -Vector3.zAxis) -- would arrive this step
		root.AssemblyLinearVelocity = Vector3.new(0, 0, -300)
	end
	task.wait(0.4)
	check("a pane in front of a portal blocks", entered == nil, `stopped at {root.Position}`)
	pane:Destroy()

	-- Standing still in front of a portal doesn't take you in.
	entered = nil
	launch = function()
		root.CFrame = CFrame.lookAlong(north * Vector3.new(0, -HALF.Y + footDepth, -1.6), -north.LookVector)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	task.wait(0.6)
	check("standing at a portal stays put", entered == nil, `at {root.Position}`)

	-- Beside the opening is wall. Just inside its edge isn't, and just outside guides you in.
	local standing = Opening.fit(Config.Size, Vector3.new(0, -HALF.Y + footDepth, 0), footDepth).Y
	local edge = Opening.fit(Config.Size, Vector3.new(HALF.X, standing, 0), footDepth).X
	for _, case in
		{
			{ name = "just inside", x = edge - 0.1, enters = true },
			{ name = "a little outside", x = edge + 0.5, enters = true },
			{ name = "well outside", x = edge + 1.1, enters = false },
		}
	do
		for _, side in { -1, 1 } do
			entered = nil
			launch = function()
				root.CFrame =
					CFrame.lookAlong(north * Vector3.new(case.x * side, standing, -6), -north.LookVector)
				drive = north.LookVector * -40
			end
			task.wait(0.5)
			drive = nil
			local wentIn = entered ~= nil
			check(`the edge, {case.name}, side {side}`, wentIn == case.enters, `at {root.Position}`)
		end
	end

	-- Standing half in the wall. `disturb` runs then, and the body must end up in the room or through the portal.
	local function halfIn(
		name: string,
		disturb: () -> (),
		expect: (Vector3) -> boolean,
		staysAtPortal: boolean?
	)
		setPortal("A", north)
		setPortal("B", south)
		launch = function()
			root.CFrame = CFrame.lookAlong(north * Vector3.new(0, standing, -0.3), -north.LookVector)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		task.wait(0.3)
		local depth = PortalMath.signedDistance({ cframe = north, size = Config.Size }, root.Position)
		entered = nil
		disturb()
		task.wait(0.6)
		local at = root.Position
		local isInRoom = math.abs(at.X) < 99.5
			and math.abs(at.Z) < 99.5
			and at.Y > footDepth - 0.2
			and (
				root.CollisionGroup == "Default"
				or (staysAtPortal == true and root.CollisionGroup == Config.BodyGroup)
			)
		check(
			name,
			depth < 1 and expect(at) and isInRoom,
			string.format("%.2f from the wall, then at %s", depth, tostring(at))
		)
	end
	local function outFront(at: Vector3): boolean
		return entered == nil and at.Z > -99 and at.Z < -90
	end
	halfIn("moving the portal while half in", function()
		setPortal("A", northToo)
	end, outFront)
	halfIn("closing the exit while half in", function()
		setPortal("B", nil)
	end, outFront)
	halfIn("closing the portal while half in", function()
		setPortal("A", nil)
	end, outFront)
	halfIn("sitting down while half in", function()
		humanoid.Sit = true
		task.wait(0.3)
		humanoid.Sit = false
		humanoid.Jump = false
	end, function(at)
		return at.Z > -99.5 and at.Z < -90
		-- The portal is still open, so once up again a body within BodyRadius of it is back in the portal group.
	end, true)
	for _, side in { -1, 1 } do
		local furthest = 0
		halfIn(`running sideways while half in, side {side}`, function()
			drive = Vector3.new(60 * side, 0, 0)
			for _ = 1, 20 do
				task.wait()
				if root.Position.Z < -99 then
					furthest = math.max(furthest, math.abs(root.Position.X - north.Position.X))
				end
			end
			drive = Vector3.new(0, 0, 30)
			task.wait(0.2)
			drive = nil
		end, function()
			return furthest > 1 and furthest < edge + 0.3
		end)
		print(string.format("  furthest sideways %.2f, the edge is at %.2f", furthest, edge))
	end

	-- Something solid right behind a thin exit wall. A fast body starts its step there.
	local solid = Instance.new("Part")
	solid.Anchored = true
	solid.Size = Vector3.new(20, 20, 8)
	solid.CFrame = CFrame.new(40, 10, -45)
	solid.Parent = workspace
	local thin = wall(Vector3.new(40, 10, -20), Vector3.new(40, 2, -39))
	for _, speed in SPEEDS do
		if speed > 16 then
			travel(
				`out of a thin wall with a solid behind, {speed}`,
				south,
				thin,
				math.max(6, speed / 10),
				0,
				Vector3.new(0, 0, speed)
			)
			check(
				"  and ends in the room",
				root.Position.Z > -39 and root.Position.Y > 3,
				`at {root.Position}`
			)
		end
	end
	solid:Destroy()

	first:Disconnect()
	last:Disconnect()

	---------------------------------------------------------------- lifetime

	setPortal("A", north)
	local old = root
	player:LoadCharacterAsync()
	task.wait(1)
	local part = container:FindFirstChild(`{player.UserId}A`) :: BasePart
	local newRoot = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	check(
		"portals survive a respawn",
		newRoot ~= old
			and part:GetAttribute("Placed") == true
			and (part.CFrame.Position - north.Position).Magnitude < 0.01,
		`placed {part:GetAttribute("Placed")}, trips now {portalState(newRoot):GetAttribute("PortalTrips")}`
	)
	setPortal("A", nil)
	setPortal("B", nil)

	table.insert(lines, `{#lines - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
