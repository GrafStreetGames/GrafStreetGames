--!strict
-- Real shots through portals, from the trigger to the damage, the tracers, the sparks and the hit marker.
-- In a playtest, from the client's command bar:
--   print(require(game.ReplicatedStorage.ShotChecks)())
-- Takes about 40 seconds. Pass true to fire with a real mouse button, which needs plugin rights.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Drive = require(ReplicatedStorage:WaitForChild("Drive"))
local LoadoutInfo = require(ReplicatedStorage.Shared.LoadoutInfo)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local ShotLog = require(script.ShotLog)

local SIZE = Vector2.new(6.5, 9)
local NORTH, SOUTH, WEST = -Vector3.zAxis, Vector3.zAxis, -Vector3.xAxis

return function(mouse: boolean?): string
	local lines: { string } = {}
	local failed = 0
	local began = os.clock()
	local function check(name: string, problems: { string }, detail: string)
		failed += if #problems == 0 then 0 else 1
		local verdict = if #problems == 0 then "pass" else `FAIL ({table.concat(problems, "; ")})`
		print(`{math.round(os.clock() - began)} s  {verdict}  {name}: {detail}`)
		table.insert(lines, `{verdict}  {name}: {detail}`)
	end

	local player = Players.LocalPlayer
	local character = player.Character :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = character:FindFirstChild("Head") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local camera = workspace.CurrentCamera :: Camera
	local setup = ReplicatedStorage:FindFirstChild("PortalTestSetup") :: RemoteFunction
	local drive = ReplicatedStorage:FindFirstChild("PortalTestDrive") :: RemoteFunction
	local rig = ReplicatedStorage:FindFirstChild("ShotRig") :: RemoteFunction
	local context = player:FindFirstChild("GameplayContext") :: InputContext
	-- Key tests in another Studio window reach this one too, and would walk the player away.
	local walking = player:FindFirstChild("MovementInput") :: InputContext
	walking.Enabled = false
	local pointer = if mouse then (UserInputService :: any):CreateVirtualInput() else nil

	local function set(name: string, held: boolean)
		local action = context:FindFirstChild(name) :: Instance
		(action:FindFirstChild("Test") :: InputBinding):Fire(held)
	end
	local function trigger(held: boolean)
		if pointer then
			pointer:SendMouseButton(camera.ViewportSize / 2, Enum.UserInputType.MouseButton1, held, 0)
		else
			set("CombatShoot", held)
		end
	end
	local function number(name: string): number
		return (humanoid:GetAttribute(name) :: number?) or 0
	end
	local function waitUntil(done: () -> boolean, seconds: number)
		local deadline = os.clock() + seconds
		while not done() and os.clock() < deadline do
			RunService.PreRender:Wait()
		end
	end
	local function take(slot: number)
		while number("CombatWeapon") ~= slot do
			local before = number("CombatWeapon")
			local source = context:FindFirstChild("CombatNext") :: InputAction
			local binding = source:FindFirstChild("Test") :: InputBinding
			binding:Fire(true)
			waitUntil(function()
				return number("CombatWeapon") ~= before
			end, 1)
			binding:Fire(false)
			task.wait(0.1)
		end
	end

	-- What was drawn: streaks by frame, and where each spark or chip first showed.
	type Streak = { head: Vector3, tail: Vector3 }
	local streaks: { Streak } = {}
	local sparks: { Vector3 } = {}
	local marker = ""
	local known: { [Instance]: boolean } = {}
	RunService:BindToRenderStep("ShotChecks", Enum.RenderPriority.Last.Value + 1, function()
		local folder = workspace:FindFirstChild("CombatTracers")
		for _, part in if folder then folder:GetChildren() else {} do
			if part.Name == "Tracer" then
				local tail = part:FindFirstChild("Tail") :: Attachment
				table.insert(streaks, { head = (part :: BasePart).Position, tail = tail.WorldPosition })
			elseif not known[part] then
				known[part] = true
				table.insert(sparks, (part :: BasePart).Position)
			end
		end
		for _, gui in player.PlayerGui:GetDescendants() do
			if gui.Name == "Result" and gui:IsA("TextLabel") and gui.Visible then
				marker = gui.Text
			end
		end
	end)

	local function portal(cframe: CFrame): PortalMath.Portal
		return { cframe = cframe, size = SIZE }
	end
	local function near(points: { Vector3 }, at: Vector3, radius: number): number
		local count = 0
		for _, point in points do
			count += if (point - at).Magnitude < radius then 1 else 0
		end
		return count
	end

	type Case = {
		name: string,
		weapon: number?,
		from: Vector3, -- where the root stands
		entry: CFrame,
		exit: CFrame?,
		out: number?, -- how far past the exit the target is, 20 unless said. 0 stands across the plane.
		aside: number?, -- how far off the opening's centre to aim
		misses: boolean?, -- no target may be hit
	}
	local north = CFrame.lookAlong(Vector3.new(30, 4.52, -100), SOUTH)
	local opposite = CFrame.lookAlong(Vector3.new(-25, 4.52, 100), NORTH)
	local east = CFrame.lookAlong(Vector3.new(100, 4.52, 30), WEST)
	local sameWall = CFrame.lookAlong(Vector3.new(60, 4.52, -100), SOUTH)
	local high = CFrame.lookAlong(Vector3.new(100, 25, 30), WEST)
	local stand = Vector3.new(30, 3.43, -80)
	local cases: { Case } = {
		{ name = "to the opposite wall", from = stand, entry = north, exit = opposite },
		{
			name = "and back the other way",
			from = Vector3.new(-25, 3.43, 80),
			entry = opposite,
			exit = north,
		},
		{ name = "to a perpendicular wall", from = stand, entry = north, exit = east },
		{ name = "and back the other way", from = Vector3.new(80, 3.43, 30), entry = east, exit = north },
		{ name = "to the same wall", from = stand, entry = north, exit = sameWall },
		{ name = "to a high exit", from = stand, entry = north, exit = high },
		{ name = "at 50 degrees", from = Vector3.new(6, 3.43, -80), entry = north, exit = east, out = 12 },
		{ name = "beside the middle", from = stand, entry = north, exit = east, aside = 2.4 },
		{ name = "from 1.5 studs", from = Vector3.new(30, 3.43, -98.5), entry = north, exit = east },
		{ name = "from 150 studs", from = Vector3.new(20, 3.43, 50), entry = north, exit = east },
		{ name = "at a body across the exit's plane", from = stand, entry = north, exit = east, out = 0 },
		{ name = "just in front of the exit", from = stand, entry = north, exit = east, out = 1.5 },
		{ name = "an unlinked portal is wall", from = stand, entry = north, misses = true },
	}
	for index = 1, #Combat.Weapons do
		table.insert(cases, {
			name = Combat.Weapons[index].name,
			weapon = index,
			from = stand,
			entry = north,
			exit = east,
		})
	end

	for _, case in cases do
		local exit = case.exit
		local aimAt = case.entry * Vector3.new(case.aside or 0, 0, 0)
		local out = case.out or 20
		setup:InvokeServer(CFrame.lookAlong(case.from, -case.entry.LookVector), case.entry, exit)
		take(case.weapon or 1)
		if number("CombatAmmo") < 4 then
			set("CombatReload", true)
		end
		set("CombatZoom", true)
		task.wait(0.15)
		set("CombatReload", false)

		-- Straight on from the eye through the opening, to where the target belongs.
		local eye = head.Position
		local ray = (aimAt - eye).Unit
		local spot: Vector3
		if exit then
			local through = PortalMath.transform(case.entry, exit)
			local leave = through:VectorToWorldSpace(ray)
			spot = through * aimAt + leave * (out / leave:Dot(exit.LookVector))
		else
			spot = aimAt - case.entry.LookVector * 6 -- behind the wall
		end
		local face = if exit then exit.LookVector else SOUTH
		rig:InvokeServer("stage", { targets = { Target = CFrame.lookAlong(spot, face) } })
		waitUntil(function()
			return number("CombatReloadUntil") <= time() and number("CombatEquipUntil") <= time()
		end, 3.5)
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, ray)
		task.wait(0.25)
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, ray)
		RunService.PreRender:Wait()

		table.clear(streaks)
		table.clear(sparks)
		table.clear(known)
		marker = ""
		local hitsBefore, shotsBefore = number("CombatHitCount"), number("CombatShot")
		trigger(true)
		waitUntil(function()
			return number("CombatShot") > shotsBefore
		end, 1)
		trigger(false)
		task.wait(0.6)

		local result = rig:InvokeServer("read")
		local weapon = Combat.Weapons[number("CombatWeapon")]
		local fired = number("CombatShot") - shotsBefore
		local hits = number("CombatHitCount") - hitsBefore
		local dealt = 100 - result.health.Target
		local problems: { string } = {}
		local function need(ok: boolean, problem: string)
			if not ok then
				table.insert(problems, problem)
			end
		end
		need(fired > 0, "no shot")
		local flown = (aimAt - eye).Magnitude + (if exit then (spot - exit.Position).Magnitude else 0)
		if case.misses then
			need(dealt == 0 and hits == 0, "hit")
			need(near(sparks, aimAt, 3) > 0, "no sparks on the wall")
		else
			-- Pellets spread, so only some of them have to land. A burst counts each of its rounds.
			local each = LoadoutInfo.damageAt(weapon, flown - 0.5, false)
			local least = if weapon.pellets > 1 then each * 3 else each * fired - 0.5
			local most = each * weapon.pellets * fired + 0.5
			need(dealt >= math.min(100, least) and dealt <= most, `wanted {math.round(each)} a round`)
			need(hits > 0, "no confirmation")
			need(marker ~= "", "no hit marker")
			need(near(sparks, spot, 4) > 0, "no sparks on the target")
			-- With the target in the exit's opening its sparks belong there, and the exit isn't the entry.
			need(near(sparks, case.entry.Position, 6) == 0, "sparks on the entry's wall")
			local longest, before, after = 0, 0, 0
			for _, streak in streaks do
				longest = math.max(longest, (streak.head - streak.tail).Magnitude)
				local isHere = (streak.head - eye).Magnitude < (aimAt - eye).Magnitude + 1
				before += if isHere and (streak.head - streak.tail).Magnitude > 0.05 then 1 else 0
				after += if (streak.head - spot).Magnitude < out + 3 then 1 else 0
			end
			need(longest < 80, string.format("a streak %.0f long", longest))
			need(before > 0 or (aimAt - eye).Magnitude < 5, "no streak before")
			need(after > 0 or out == 0, "no streak after")
		end
		check(
			case.name,
			problems,
			`{fired} fired, {hits} hits, {math.round(dealt)} damage, marker "{marker}", {near(sparks, spot, 4)} sparks on target, {near(
				sparks,
				case.entry.Position,
				6
			)} at the entry, {#streaks} streak frames`
		)
		set("CombatZoom", false)
	end

	-- Two walls that face each other: the round goes round and round, and the fifth portal is wall.
	local a = CFrame.lookAlong(Vector3.new(75, 4.52, -90), SOUTH)
	local b = CFrame.lookAlong(Vector3.new(75, 4.52, -70), NORTH)
	take(1)
	setup:InvokeServer(CFrame.lookAlong(Vector3.new(75, 3.43, -80), NORTH), nil, nil)
	rig:InvokeServer("stage", {
		walls = { ShotWallA = CFrame.new(75, 10, -91), ShotWallB = CFrame.new(75, 10, -69) },
	})
	setup:InvokeServer(CFrame.lookAlong(Vector3.new(75, 3.43, -80), NORTH), a, b)
	task.wait(0.4)
	camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, NORTH)
	task.wait(0.2)
	table.clear(streaks)
	table.clear(sparks)
	table.clear(known)
	set("CombatZoom", true)
	task.wait(0.2)
	local before = number("CombatShot")
	trigger(true)
	waitUntil(function()
		return number("CombatShot") > before
	end, 1)
	trigger(false)
	task.wait(0.4)
	set("CombatZoom", false)
	check(
		"facing portals",
		if near(sparks, a.Position, 5) > 0 and near(sparks, b.Position, 5) == 0
			then {}
			else { "wanted the round to end on the first wall" },
		`{near(sparks, a.Position, 5)} sparks on the first wall, {near(sparks, b.Position, 5)} on the second, {#streaks} streak frames`
	)

	-- Holding the trigger while going through: every round leaves from the eye, the way the player looks.
	for _, trip in
		{
			{ name = "opposite", exit = opposite },
			{ name = "perpendicular", exit = east },
			{ name = "same wall", exit = sameWall },
		}
	do
		setup:InvokeServer(nil, north, trip.exit)
		set("CombatReload", true)
		task.wait(0.1)
		set("CombatReload", false)
		waitUntil(function()
			return number("CombatReloadUntil") <= time()
		end, 3)
		rig:InvokeServer("stage", {})
		local mine = ShotLog.start(character)
		local plan = {
			step = 0,
			length = 90,
			start = CFrame.lookAlong(Vector3.new(30, 3.43, -80), NORTH),
			velocity = NORTH * 40,
			entry = north,
			exit = trip.exit,
		}
		plan.step = drive:InvokeServer(plan)
		local bound = Drive.bind(root, plan)
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, NORTH)
		waitUntil(function()
			return Drive.now() >= plan.step + 5
		end, 2)
		trigger(true)
		task.wait(1)
		trigger(false)
		task.wait(0.4)
		bound:Disconnect()
		mine.stop()
		local server: { ShotLog.Shot } = rig:InvokeServer("read").shots
		local first = if server[1] then server[1].trips else 0
		local count, turned, off, apart, inWall = { 0, 0 }, 0, 0, 0, 0
		for _, shot in server do
			local isOut = shot.trips > first
			count[if isOut then 2 else 1] += 1
			-- The eye reaches the plane before or after the body, so near it either side is right.
			local wanted = if isOut then trip.exit.LookVector else NORTH
			local at = PortalMath.signedDistance(portal(if isOut then trip.exit else north), shot.root)
			local dot = shot.direction:Dot(wanted)
			if at < 1.5 then
				dot = math.max(dot, shot.direction:Dot(if isOut then NORTH else trip.exit.LookVector))
			end
			turned = math.max(turned, math.deg(math.acos(math.clamp(dot, -1, 1))))
			if at >= 1.5 then
				off = math.max(off, (shot.origin - shot.root).Magnitude)
			end
			local isOutside = math.abs(shot.origin.X) > 100.05 or math.abs(shot.origin.Z) > 100.05
			inWall += if isOutside then 1 else 0
			for _, own in mine.shots do
				if own.id == shot.id then
					apart = math.max(apart, (own.origin - shot.origin).Magnitude)
				end
			end
		end
		local problems: { string } = {}
		if count[1] < 2 or count[2] < 2 then
			table.insert(problems, "too few rounds")
		end
		if turned > 12 then
			table.insert(problems, "a round went the wrong way")
		end
		if off > 3 then
			table.insert(problems, "a round left far from the body")
		end
		if inWall > 0 then
			table.insert(problems, `{inWall} started behind a wall`)
		end
		if apart > 0.5 then
			table.insert(problems, "the server's rounds differ")
		end
		check(
			`firing while going through, {trip.name}`,
			problems,
			string.format(
				"%d rounds before and %d after, worst %.1f degrees off, %.1f studs from the body, client and server %.2f apart",
				count[1],
				count[2],
				turned,
				off,
				apart
			)
		)
	end

	RunService:UnbindFromRenderStep("ShotChecks")
	walking.Enabled = true
	setup:InvokeServer(CFrame.new(0, 5, 0))
	table.insert(lines, `{#lines - failed} passed, {failed} failed`)
	return table.concat(lines, "\n")
end
