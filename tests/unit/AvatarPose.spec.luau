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
			bank = 0.42,
		}
	end
	return {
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
			assert(slide.RightHip.LookVector.Y > 0.95)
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
		["slide follows camera drop"] = function()
			local s = sample("Slide")
			s.cycles = 0
			s.drop = 0.65
			assert(math.abs(pose.body(s).Root.Position.Y + 0.65) < 0.001)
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
