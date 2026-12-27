--!strict
-- Viewmodel only. Never feed the gait or hand pose into the simulated aim ray.
local Motion = {}
type Config = {
	read Blend: number,
	read StepDistance: number,
	read MaxCadence: number,
	read BreathRate: number,
	read StrideX: number,
	read StrideY: number,
	read StrideRoll: number,
	read SprintYaw: number,
	read SprintRoll: number,
	read SlideRoll: number,
	read ImpactDecay: number,
	read LandingSpeed: number,
	read WallRoll: number,
	read WallShift: number,
}

function Motion.new()
	return {
		phase = 0,
		breath = 0,
		stride = 0,
		sprint = 0,
		slide = 0,
		wall = 0,
		air = 0,
		mantle = 0,
		jet = 0,
		impact = 0,
		compression = 0,
		falling = 0,
		supported = false,
		initialized = false,
	}
end
type State = typeof(Motion.new())

function Motion.step(
	s: State,
	c: Config,
	dt: number,
	mode: string,
	speed: number,
	vy: number,
	side: number,
	aim: number,
	busy: number,
	weight: number
)
	dt = math.clamp(dt, 0, 0.1)
	local blend = 1 - math.exp(-c.Blend * dt / math.sqrt(weight))
	local grounded = mode == "Idle" or mode == "Walk" or mode == "Sprint" or mode == "Slide"
	local running = mode == "Sprint" or mode == "WallRun"
	local travel = if running or mode == "Walk" then math.clamp(speed / 22, 0, 1) else 0
	local stride = travel * (if running then 1 else 0.62)
	-- Phase follows distance. Retain it through a jump, so feet don't restart on the same side.
	s.phase = (s.phase + math.min(speed / c.StepDistance, c.MaxCadence) * dt * math.pi * 2 * travel)
		% (2 * math.pi)
	s.breath = (s.breath + dt * c.BreathRate * math.pi * 2) % (2 * math.pi)
	s.stride += (stride - s.stride) * blend
	s.sprint += ((if mode == "Sprint" then travel else 0) - s.sprint) * blend
	s.slide += ((if mode == "Slide" then 1 else 0) - s.slide) * blend
	s.air += ((if not grounded and mode ~= "WallRun" then 1 else 0) - s.air) * blend
	s.wall += ((if mode == "WallRun" then side else 0) - s.wall) * blend
	s.mantle += ((if mode == "Mantle" then 1 else 0) - s.mantle) * blend
	s.jet += ((if mode == "Jetpack" then 1 else 0) - s.jet) * blend

	-- Two decays produce a brief compression followed by a soft return on landing.
	if s.initialized and grounded and not s.supported then
		local strength = math.clamp(s.falling / c.LandingSpeed, 0, 1)
		s.impact, s.compression = strength, strength
	end
	s.initialized, s.supported = true, grounded
	s.falling = if grounded then 0 else math.max(-vy, 0, s.falling * math.exp(-12 * dt))
	s.impact *= math.exp(-c.ImpactDecay * dt)
	s.compression *= math.exp(-4 * c.ImpactDecay * dt)
	local scale = (1 - aim) ^ 2 * (1 - busy)
	local brace = math.clamp(2 * (s.impact - s.compression), 0, 1)
	local swing = math.sin(s.phase) * s.stride
	local step = math.cos(2 * s.phase) * s.stride
	local breath = math.sin(s.breath) * (1 - s.stride)
	local tuck = s.sprint
	local slide = s.slide
	local mass = 1 / math.sqrt(weight)
	return {
		swing = swing * scale,
		stride = s.stride * scale,
		sprint = tuck * scale,
		slide = slide * scale,
		air = s.air * scale,
		brace = brace * scale,
		wall = s.wall * scale,
		mantle = s.mantle * scale,
		x = scale
			* (
				swing * c.StrideX * mass
				- 0.145 * tuck
				- 0.10 * slide
				- 0.08 * s.wall
				+ c.WallShift * math.min(0, s.wall)
				+ 0.009 * breath
			),
		y = scale
			* (
				step * c.StrideY * mass
				+ 0.016 * breath
				- 0.075 * tuck
				- 0.065 * slide
				- 0.14 * brace
				- 0.17 * s.mantle
				- 0.035 * s.jet
			),
		z = scale
			* (
				0.036 * math.sin(2 * s.phase) * s.stride
				+ 0.10 * tuck
				+ 0.085 * slide
				+ 0.07 * brace
				+ 0.09 * s.mantle
			),
		pitch = scale
			* (
				1.6 * step
				- 3.5 * tuck
				+ 1.8 * slide
				- 4.5 * brace
				- 9 * s.mantle
				+ 1.7 * s.jet
				+ 0.55 * breath
			),
		yaw = scale * (c.SprintYaw * tuck + 5 * slide + 2.1 * swing + 7 * s.mantle),
		roll = scale
			* (
				c.StrideRoll * swing
				- c.SprintRoll * tuck
				+ c.SlideRoll * slide
				+ c.WallRoll * s.wall
				- 14 * s.mantle
			),
	}
end
return Motion
