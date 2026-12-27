-- Numbers copied from Config/Weapons, so this pins the maths rather than the tuning.
local function gun(changes: { [string]: number })
	local weapon = {
		damage = 15,
		headMultiplier = 1.5,
		range = 550,
		falloffStart = 125,
		minFactor = 0.72,
		rpm = 600,
		magazine = 30,
		pellets = 1,
		burst = 1,
		burstDelay = 0,
		equipTime = 0.22,
	}
	for key, value in changes do
		(weapon :: any)[key] = value
	end
	return weapon
end

return function(Info)
	local relay = gun({})
	local breaker =
		gun({ damage = 12, range = 110, falloffStart = 16, minFactor = 0.15, rpm = 75, pellets = 10 })
	local cadence = gun({
		damage = 18,
		range = 720,
		falloffStart = 190,
		minFactor = 0.78,
		rpm = 125,
		burst = 3,
		burstDelay = 1 / 15,
	})
	return {
		["damage falls off between the start and the range"] = function()
			assert(Info.damageAt(relay, 100, false) == 15)
			assert(math.abs(Info.damageAt(relay, 550, false) - 15 * 0.72) < 1e-9)
			assert(Info.damageAt(relay, 100, true) == 22.5)
		end,
		["sentences follow the numbers"] = function()
			assert(Info.sentence(relay, 100) == "7 body hits up to 197 studs, more beyond")
			assert(Info.sentence(breaker, 100) == "9 of 10 pellets up close")
			assert(Info.sentence(cadence, 100):match("^6 body hits %(2 bursts%)"))
		end,
		["a gun past its range has no kill time"] = function()
			assert(Info.killTime(breaker, 100, 160) == nil)
			assert(Info.killTime(breaker, 100, 0) == 0)
			assert(math.abs(Info.killTime(cadence, 100, 0) - (60 / 125 + 2 / 15)) < 1e-9)
		end,
		["bars stay between 0 and 1"] = function()
			for _, weapon in { relay, breaker, cadence } do
				for _, value in Info.bars(weapon, { relay, breaker, cadence }, 100) do
					assert(value >= 0 and value <= 1)
				end
			end
			assert(Info.bars(breaker, { relay, breaker }, 100).range < 0.5)
		end,
		["only listed names are accepted"] = function()
			local list = { "Relay", "Zip" }
			assert(Info.isChoice(list, "Zip"))
			for _, bad in { "Beacon", "relay", "", string.rep("a", 30), 1, true, {} } :: { any } do
				assert(not Info.isChoice(list, bad))
			end
			assert(not Info.isChoice(list, nil))
			assert(Info.isChoice({}, "") and not Info.isChoice({}, "Burst"))
		end,
		["the free swap closes on time, distance, a shot or damage"] = function()
			assert(not Info.swapClosed(5, 15, 10, 40, 0, 0))
			assert(Info.swapClosed(16, 15, 10, 40, 0, 0))
			assert(Info.swapClosed(5, 15, 41, 40, 0, 0))
			assert(Info.swapClosed(5, 15, 10, 40, 1, 0))
			assert(Info.swapClosed(5, 15, 10, 40, 0, 1))
			-- Not started: a late starter is still open, but the locks hold.
			assert(not Info.swapClosed(500, 0, 3, 40, 0, 0))
			assert(Info.swapClosed(500, 0, 3, 40, 1, 0))
		end,
	}
end
