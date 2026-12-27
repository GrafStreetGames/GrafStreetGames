--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local tuning = require(ReplicatedStorage.Shared.Config.Recoil)

local Recoil = {}
export type State = {
	shot: number,
	firedAt: number,
	round: number,
	climb: Vector3,
	rise: Vector3,
	stock: Vector3,
	snap: Vector3,
}

function Recoil.new(shot: number): State
	return {
		shot = shot,
		firedAt = -math.huge,
		round = 0,
		climb = Vector3.zero,
		rise = Vector3.zero,
		stock = Vector3.zero,
		snap = Vector3.zero,
	}
end

-- Two decays per impulse give a short rise and a long return. Their difference
-- starts at zero, sums across shots and is independent of render frequency.
function Recoil.step(
	state: State,
	profile: tuning.Profile,
	shot: number,
	kick: number,
	ads: boolean,
	now: number,
	dt: number
): (Vector3, Vector3)
	if shot < state.shot then
		-- Prediction rejected a shot. Discard the pending offsets.
		state.round = 0
		state.firedAt = -math.huge
		state.climb, state.rise = Vector3.zero, Vector3.zero
		state.stock, state.snap = Vector3.zero, Vector3.zero
	elseif shot > state.shot then
		if now - state.firedAt > tuning.resetDelay then
			state.round = 0
		end
		-- Cap catch-up after large corrections and long render stalls.
		for _ = 1, math.min(shot - state.shot, 3) do
			state.round = state.round % #profile.pattern + 1
			local lateral = profile.pattern[state.round]
			local impulse = Vector3.new(kick, lateral * kick, 0)
			local cameraImpulse = impulse * (if ads then profile.adsKick else 1)
			state.climb += cameraImpulse
			state.rise += cameraImpulse
			state.stock += impulse
			state.snap += impulse
		end
		state.firedAt = now
	end
	state.shot = shot
	state.climb *= math.exp(-profile.recovery * dt)
	state.rise *= math.exp(-tuning.cameraAttack * dt)
	state.stock *= math.exp(-tuning.modelRecovery / profile.weight * dt)
	state.snap *= math.exp(-tuning.modelAttack * dt)
	return state.climb - state.rise, state.stock - state.snap
end

return Recoil
