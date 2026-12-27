--!strict
-- Where the trigger arm comes from. Data only, so tests/WeaponArt.luau can check
-- the sleeve against each magazine. Elbows are in view space, studs.
export type Arm = {
	elbow: Vector3,
	inspectElbow: Vector3,
	-- Sideways shift of the wrist in the hand's space.
	wrist: number,
	inspectWrist: number,
	-- The least the elbow stays behind the wrist.
	behind: number,
}

local poses: { [string]: Arm } = {
	default = {
		elbow = Vector3.new(1.19, -1.35, -0.16),
		inspectElbow = Vector3.new(1.19, -1.35, -0.16),
		wrist = 0,
		inspectWrist = 0,
		behind = 0.4,
	},
	-- Its magazine stands behind the hand. The sleeve leaves sideways in the
	-- carry and straight down in front of the magazine while inspecting.
	Cadence = {
		elbow = Vector3.new(4.5, -2.1, -0.16),
		inspectElbow = Vector3.new(1, -3.5, -1.8),
		wrist = 0.14,
		inspectWrist = 0.2,
		behind = 0.1,
	},
}

return poses
