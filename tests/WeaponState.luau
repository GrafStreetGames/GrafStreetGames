--!strict
-- Run from the worktree with luau tests/WeaponState.luau
local WeaponState = require("../src/simulation/Combat/WeaponState")

local function weapon(automatic: boolean, burst: number)
	return {
		automatic = automatic,
		triggerBuffer = 0.05,
		burst = burst,
		burstDelay = 0.08,
		rpm = if burst == 1 then 750 else 120,
		magazine = 60,
		reserve = 10,
		reloadTime = 1,
		equipTime = 0.25,
	}
end

local weapons = { weapon(true, 1), weapon(false, 1), weapon(false, 3) }

local function fixture(loadout: { typeof(weapons[1]) }?)
	local attrs: { [string]: any } = {}
	local root = {}
	function root:GetAttribute(key: string)
		return attrs[key]
	end
	function root:SetAttribute(key: string, value: any)
		attrs[key] = value
	end
	local saved: { [string]: any } = {}
	local inventory = {}
	function inventory:GetAttribute(key: string)
		return saved[key]
	end
	function inventory:SetAttribute(key: string, value: any)
		saved[key] = value
	end
	local input = { fire = false, reload = false, ads = false, slot = 0, nextWeapon = false }
	local function step(now: number)
		return WeaponState.step(root, loadout or weapons, input, now, inventory)
	end
	return attrs, input, step, saved
end

do
	local active, input, step, saved = fixture(table.create(6, weapon(true, 1)))
	input.fire = true
	assert(step(0))
	input.fire = false
	for slot = 2, 7 do
		input.slot = if slot == 7 then 1 else slot
		step(slot)
		assert(active.CombatWeapon == input.slot)
		assert(active[`CombatAmmo{slot - 1}`] == nil, "inactive ammo must not fill the Humanoid")
		assert(saved[`CombatReserve{slot - 1}`] == 10)
	end
	assert(active.CombatAmmo == 59 and saved.CombatReady1 > 0, "preserve ammo and cooldown across six swaps")
end

do
	local a, input, step = fixture()
	input.ads = true
	assert(not step(0) and a.CombatWeapon == 1 and a.CombatADS and a.CombatShot == 0)
	input.fire = true
	for frame = 0, 239 do
		step(frame / 60)
	end
	assert(a.CombatShot == 50 and a.CombatAmmo == 10, "750 rpm at 60 Hz")
	input.fire = false
	input.reload = true
	assert(not step(4) and a.CombatReloadUntil == 5 and not a.CombatADS)
	assert(not step(4.99) and a.CombatAmmo == 10)
	assert(not step(5) and a.CombatReserve == 0 and a.CombatAmmo == 20 and a.CombatADS)
	assert(a.CombatReloadUntil == 0)
end

do
	local a, input, step = fixture()
	input.fire = true
	assert(step(0) == true)
	input.fire = false
	input.reload = true
	assert(not step(0.5))
	input.slot = 2
	assert(not step(0.6) and a.CombatReloadUntil == 0 and a.CombatAmmo == 60)
	input.fire = true
	assert(not step(0.8) and not step(0.9), "equip consumes held semi trigger")
	input.fire = false
	step(1)
	input.fire = true
	assert(step(1.1) and not step(1.5))
	input.nextWeapon = true
	assert(not step(2) and a.CombatWeapon == 3)
	assert(not step(2.5) and a.CombatWeapon == 3)
	input.nextWeapon = false
	step(3)
	input.nextWeapon = true
	assert(not step(4) and a.CombatWeapon == 1 and a.CombatAmmo == 59 and a.CombatReserve == 10)
	assert(a.CombatShot == 2)
end

do
	local a, input, step = fixture()
	input.slot = 3
	step(0)
	input.fire = true
	assert(step(0.25) == true)
	input.fire = false
	assert(not step(0.32) and step(0.34) and step(0.42))
	input.fire = true
	assert(not step(0.5) and not step(0.77))
	input.fire = false
	step(0.8)
	input.fire = true
	assert(step(0.81) == true)
	input.slot = 2
	assert(not step(0.82) and not step(1.2) and a.CombatShot == 4, "switch cancels burst")
end

do
	local a, input, step = fixture()
	input.slot = 0 / 0
	step(0)
	input.slot = 1.5
	step(0.01)
	input.slot = 999
	step(0.02)
	assert(a.CombatWeapon == 1)
	a.CombatAmmo = 1
	input.fire = true
	input.ads = true
	local fired, aimed = step(1)
	assert(fired and aimed and not a.CombatADS, "last shot uses ADS before auto-reload")
	assert(a.CombatAmmo == 0 and a.CombatReloadUntil == 2)
	assert(not step(1.99) and step(2) and a.CombatAmmo == 9 and a.CombatReserve == 0)
	assert(not step(2.01), "no accumulated fire debt after reload")
end

do
	local a, input, step = fixture()
	input.slot = 3
	step(0)
	a.CombatAmmo = 2
	a.CombatReserve = 0
	input.fire = true
	assert(step(0.25) == true)
	local checkpoint = table.clone(a)
	assert(step(0.34) and a.CombatAmmo == 0 and a.CombatReloadUntil == 0)
	assert(not step(0.5) and a.CombatShot == 2, "partial burst ends on empty")
	local expected = table.clone(a)
	table.clear(a)
	for key, value in checkpoint do
		a[key] = value
	end
	assert(step(0.34) and not step(0.5))
	for key, value in expected do
		assert(a[key] == value, `replay diverged at {key}`)
	end
end

do
	local a, input, step = fixture()
	input.fire = true
	assert(step(0) == true)
	input.fire = false
	input.reload = true
	step(0.1)
	assert(not step(1.11) and a.CombatAmmo == 60 and a.CombatReserve == 9)
	input.fire = true
	assert(step(1.2) and step(1.29) and a.CombatReloadUntil == 0, "held reload is one request")
end

do
	local a, input, step = fixture()
	input.slot = 3
	step(0)
	input.fire = true
	assert(step(0.25) == true)
	input.fire = false
	input.slot = 1
	step(0.27)
	input.slot = 3
	step(0.29)
	input.fire = true
	assert(not step(0.55) and a.CombatAmmo == 59, "swap must preserve trigger cooldown")
	input.fire = false
	step(0.74)
	input.fire = true
	assert(step(0.75) and a.CombatAmmo == 58, "cooldown continues while holstered")
end

do
	local _, input, step = fixture()
	input.slot = 3
	step(0)
	input.fire = true
	assert(step(0.25))
	assert(step(0.48), "overdue second burst round")
	assert(not step(0.50), "do not bank the third round through a hitch")
	assert(step(0.57), "next round respects burst interval")
end

do
	local a, input, step = fixture()
	input.slotMask = 1
	step(0)
	input.slotMask = 3
	step(0.01)
	assert(a.CombatWeapon == 2, "new slot wins when lower slot remains held")
	input.slotMask = 1
	step(0.02)
	assert(a.CombatWeapon == 2, "release does not reselect the held slot")
	input.slotMask = 0
	step(0.03)
	input.slotMask = 1
	step(0.04)
	assert(a.CombatWeapon == 1, "pressing the slot again selects it")
end

for _, mode in { "early", "ready", "reload", "switch", "stall" } do
	local a, input, step = fixture()
	input.slot = 2
	step(0)
	input.fire = true
	assert(step(0.25))
	input.fire = false
	step(0.26)
	input.fire = true
	assert(not step(if mode == "early" then 0.27 else 0.30))
	input.fire = false
	input.reload = mode == "reload"
	if mode == "switch" then
		input.slot = 1
	end
	assert(not step(0.31))
	local fired = step(if mode == "stall" then 0.5 else 0.34)
	assert(fired == (mode == "ready"), mode)
	assert(not step(1.5) and a.CombatShot == (if fired then 2 else 1))
end

-- A loadout: keys and cycling stay inside the two carried weapons.
do
	local attrs: { [string]: any } = { CombatWeapon = 3 }
	local saved: { [string]: any } = {}
	local function store(values: { [string]: any })
		local object = {}
		function object:GetAttribute(key: string)
			return values[key]
		end
		function object:SetAttribute(key: string, value: any)
			values[key] = value
		end
		return object
	end
	local root, inventory = store(attrs), store(saved)
	local carry = { slots = { 3, 1 }, infiniteReserve = true }
	local input = { fire = false, reload = false, ads = false, slotMask = 0, nextWeapon = false }
	local now = 0
	local function step()
		now += 1
		return WeaponState.step(root, weapons, input, now, inventory, carry)
	end
	local function press(mask: number)
		input.slotMask = mask
		step()
		input.slotMask = 0
		step()
	end
	press(2)
	assert(attrs.CombatWeapon == 1, "key 2 takes the second carried weapon")
	press(1)
	assert(attrs.CombatWeapon == 3, "key 1 takes the first")
	for key = 3, 6 do
		press(bit32.lshift(1, key - 1))
		assert(attrs.CombatWeapon == 3, "other keys do nothing")
	end
	for _, expected in { 1, 3, 1 } do
		input.nextWeapon = true
		step()
		input.nextWeapon = false
		step()
		assert(attrs.CombatWeapon == expected, "cycling walks the carried weapons")
	end
	attrs.CombatWeapon = 2
	step()
	assert(attrs.CombatWeapon == 3, "a weapon that is not carried gives way to the first")

	attrs.CombatAmmo, attrs.CombatReserve, attrs.CombatEquipUntil = 0, 0, 0
	step()
	assert(attrs.CombatReloadUntil > now, "infinite reserve reloads from nothing")
	now += 2
	step()
	assert(attrs.CombatAmmo == 60 and attrs.CombatReserve == 0, "and costs no reserve")

	-- Replaying a tick from the same state gives the same result.
	input.nextWeapon = true
	local before, beforeSaved = table.clone(attrs), table.clone(saved)
	step()
	local after = table.clone(attrs)
	table.clear(attrs)
	table.clear(saved)
	for key, value in before do
		attrs[key] = value
	end
	for key, value in beforeSaved do
		saved[key] = value
	end
	now -= 1
	step()
	for key, value in after do
		assert(attrs[key] == value, `replay changed {key}`)
	end
end

print("WeaponState regression tests passed")
