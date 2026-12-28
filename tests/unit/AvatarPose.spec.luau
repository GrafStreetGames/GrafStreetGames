--!strict
return function(pose)
	local function sample(state)
		return {
			state = state,
			age = 0.25,
			root = CFrame.identity,
			velocity = Vector3.new(0, 0, -27),
			aim = Vector3.new(0, 0, -1),
			normal = Vector3.xAxis,
			lean = 0,
			drop = 0,
			cycles = 1,
			strideSpeed = 27,
			bank = math.rad(52),
		}
	end
	return {
		["reversing movement under a fixed aim keeps the torso steady"] = function()
			local s = sample("Walk")
			local first = pose.body(s)
			for _, yaw in { 90, -90, 180 } do
				s.root = CFrame.Angles(0, math.rad(yaw), 0)
				local target = pose.body(s)
				local previous = pose.rebaseRoot(first.Root, CFrame.identity, s.root)
				local blended = s.root * previous:Lerp(target.Root, 0.5) * target.Waist
				local expected = first.Root * first.Waist
				assert(blended.LookVector:Dot(expected.LookVector) > 0.9999)
				assert((blended.Position - expected.Position).Magnitude < 0.001)
			end
		end,
		["sprint drives a longer stride and more torso rotation than walking"] = function()
			local run = pose.body(sample("Sprint"))
			local walk = pose.body(sample("Walk"))
			assert(run.RightHip.LookVector.Y > walk.RightHip.LookVector.Y)
			assert(math.abs(run.Waist.LookVector.X) > math.abs(walk.Waist.LookVector.X))
		end,
		["slides extend the leading leg and fold the other knee"] = function()
			local s = sample("Slide")
			s.cycles = 0
			local slide = pose.body(s)
			assert((slide.Root * slide.RightHip).LookVector.Y > 0.95)
			assert(slide.LeftKnee.UpVector.Y < 0 and slide.RightKnee.UpVector.Y > 0.9)
		end,
		["observers at the same timestamp agree after skipping frames"] = function()
			local s = sample("Walk")
			local before = pose.body(s)
			s.age += 0.5
			local after = pose.body(s)
			assert(before.RightHip.LookVector.Y > 0 and after.RightHip.LookVector.Y < 0)
			for name, cf in before do
				assert(cf == pose.body(sample("Walk"))[name])
			end
		end,
		["strafing feet avoid crossing"] = function()
			local s = sample("Walk")
			s.velocity = Vector3.xAxis * 27
			for i = 0, 24 do
				s.age = i / 24
				local body = pose.body(s)
				assert(body.RightHip.UpVector.X < body.LeftHip.UpVector.X)
			end
		end,
		["slide sits low and keeps the gaze level"] = function()
			local s = sample("Slide")
			s.cycles = 0
			s.drop = 0.65
			local body = pose.body(s)
			assert(body.Root.Position.Y < -1.4)
			assert(math.abs((body.Root * body.Waist * body.Neck).LookVector.Y) < 0.03)
		end,
		["legs keep cycling across stale timestamps at different render rates"] = function()
			for _, hz in { 15, 30, 60, 120 } do
				local s = sample("Sprint")
				s.age = 0
				s.cycles = 2.35
				local phase = 0
				local low, high = 1, -1
				for _ = 1, hz do
					phase = pose.advance(phase, 0, s.cycles, 1 / hz)
					s.phase = phase
					local y = pose.body(s).RightHip.LookVector.Y
					low, high = math.min(low, y), math.max(high, y)
				end
				assert(high - low > 1.4 and math.abs(phase - 0.35) < 0.001)
			end
		end,
		["both walls bank away while feet point into the surface"] = function()
			for _, sign in { -1, 1 } do
				local s = sample("WallRun")
				s.age = 0 -- left foot is in its support phase
				s.normal = Vector3.xAxis * sign
				local body = pose.body(s)
				assert((body.Root * body.Waist).UpVector:Dot(s.normal) > 0.4)
				assert((body.Root * body.LeftHip).UpVector:Dot(s.normal) > 0.7)
			end
		end,
		["each foot leads a lateral step without crossing"] = function()
			for _, sign in { -1, 1 } do
				local s = sample("Walk")
				s.velocity = Vector3.xAxis * 27 * sign
				local function foot(body, name, offset)
					return (body.Root * CFrame.new(offset, 0, 0) * body[name .. "Hip"] * CFrame.new(
						0,
						-0.92,
						0
					) * body[name .. "Knee"] * CFrame.new(0, -1.01, 0)).Position
				end
				local low, high = 10, -10
				for i = 0, 60 do
					s.age = i / 60
					local body = pose.body(s)
					local l, r = foot(body, "Left", -0.5), foot(body, "Right", 0.5)
					assert(r.X - l.X > 0.85)
					low, high = math.min(low, l.Y - r.Y), math.max(high, l.Y - r.Y)
				end
				assert(low < -0.1 and high > 0.1)
			end
		end,
		["turning backward and aiming straight up stay finite"] = function()
			local s = sample("Idle")
			s.cycles = 0
			s.aim = Vector3.zAxis
			assert(pose.body(s).Root.LookVector.Z > 0.99)
			s.aim = Vector3.yAxis
			assert(pose.body(s).Neck.LookVector.Y > 0)
		end,
		["wall bank reverses with wall"] = function()
			local s = sample("WallRun")
			local a = pose.body(s).Waist.UpVector.X
			s.normal = -s.normal
			assert(a * pose.body(s).Waist.UpVector.X < 0)
		end,
		["reload returns to rest and recoil recovers"] = function()
			assert(pose.hold(0, 0, 0, false) == CFrame.identity)
			assert(pose.hold(0.5, 0, 0, false).Position.Y < 0)
			assert(pose.hold(0, 0, 1, false).Position.Z > 0)
		end,
	}
end
