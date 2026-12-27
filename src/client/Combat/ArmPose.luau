--!strict
-- Where the trigger arm comes from. Data only, so tests/WeaponArt.luau can check
-- the sleeve against each magazine. Elbows are in view space, studs.
export type Arm = {
	elbow: Vector3,
	inspectElbow: Vector3,
	-- Sideways shift of the wrist in the hand's space.
	wrist: number,
	-- The least the elbow stays behind the wrist.
	behind: number,
}

local poses: { [string]: Arm } = {
	default = {
		elbow = Vector3.new(1.19, -1.35, -0.16),
		inspectElbow = Vector3.new(1.19, -1.35, -0.16),
		wrist = 0,
		behind = 0.4,
	},
	-- Its magazine stands behind the hand, so the sleeve leaves sideways.
	Cadence = {
		elbow = Vector3.new(4.5, -2.1, -0.16),
		inspectElbow = Vector3.new(-0.5, -1.35, -1.2),
		wrist = 0.09,
		behind = 0.1,
	},
}

return poses
