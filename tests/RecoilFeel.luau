--!strict
-- Run with lune run tests/RecoilFeel.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3
local config = require("../src/shared/Config/Recoil")
local Recoil = luau.load(fs.readFile("src/client/Combat/Recoil.luau"), {
	environment = {
		Vector3 = Vector3,
		game = {
			GetService = function()
				return { Shared = { Config = { Recoil = config } } }
			end,
		},
		require = function(module)
			return module
		end,
	},
	injectGlobals = true,
})()

for name, profile in config.profiles do
	if name == "Katana" then
		continue
	end
	local kick = require("../src/shared/Config/Weapons/" .. name).kick
	for _, hz in { 30, 60, 120, 144 } do
		local dt = 1 / hz
		local state = Recoil.new(0)
		local climb, stock, travel = Recoil.step(state, profile, 1, kick, false, 0, dt)
		assert(climb.X > 0 and climb.X < kick and stock.X > 0 and travel > 0, name .. " first shot offsets")
		assert(math.abs(climb.Y / climb.X - profile.pattern[1]) < 1e-5, name .. " first shot direction")
		local aimed, _, braced = Recoil.step(Recoil.new(0), profile, 1, kick, true, 0, dt)
		assert(math.abs(aimed.X / climb.X - profile.adsKick) < 1e-5, name .. " ADS camera strength")
		assert(braced > 0 and braced < travel, name .. " braced travel")

		-- Compare a burst at identical event times against two coarse steps.
		local coarse = Recoil.new(0)
		for shot = 1, 2 do
			for frame = if shot == 1 then 2 else 1, hz / 6 do
				local now = (shot - 1) / 6 + (frame - 1) * dt
				climb, stock, travel = Recoil.step(state, profile, shot, kick, false, now, dt)
			end
			local c, s, t = Recoil.step(coarse, profile, shot, kick, false, (shot - 1) / 6, 1 / 6)
			assert(
				(c - climb).Magnitude < 1e-5 and (s - stock).Magnitude < 1e-5 and math.abs(t - travel) < 1e-5,
				name .. " frame rate independence"
			)
			assert(travel / profile.travel > stock.X / kick, "travel should outlast muzzle lift")
		end
		assert(state.round == 2, name .. " burst progress")
		climb, stock, travel = Recoil.step(state, profile, 2, kick, false, 1 / 3, 4)
		assert(
			climb.Magnitude < 0.001 and stock.Magnitude < 0.001 and travel < 0.001,
			name .. " settle after burst"
		)
		Recoil.step(state, profile, 3, kick, false, 4.4, dt)
		assert(state.round == 1, "pause should restart pattern")
		climb, stock, travel = Recoil.step(state, profile, 2, kick, false, 4.4 + dt, dt)
		assert(climb == Vector3.zero and stock == Vector3.zero and travel == 0, "rejected prediction")
	end
end
print("Recoil passed at 30/60/120/144 Hz")
