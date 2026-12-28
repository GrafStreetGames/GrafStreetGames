--!strict
-- Active weapon and edges live on the Humanoid. The predicted character
-- holds inactive slot data so the loadout fits within the per-instance limit.
local WeaponState = {}

local MAX_SLOTS = 8
local ALL_SLOTS_MASK = bit32.lshift(1, MAX_SLOTS) - 1

type Attributes = {
	GetAttribute: (any, string) -> any,
	SetAttribute: (any, string, any) -> (),
}

type Weapon = {
	read name: string,
	automatic: boolean,
	burst: number,
	burstDelay: number,
	rpm: number,
	magazine: number,
	reserve: number,
	reloadTime: number,
	equipTime: number,
	read triggerBuffer: number?,
	read regen: number?,
}

-- What the player carries. Without it, every weapon is carried and reserve runs out.
export type Carry = {
	read slots: { number }?,
	read infiniteReserve: boolean?,
	read replacement: number?,
}

type Input = {
	fire: boolean,
	ads: boolean,
	read sprinting: boolean?,
	reload: boolean,
	read slot: number?,
	read slotMask: number?,
	nextWeapon: boolean,
}

type Katana = {
	read interval: number,
	read comboTimeout: number,
	read parryWindow: number,
	read parryCooldown: number,
}

local function edge(root: Attributes, key: string, down: boolean): boolean
	local wasDown = root:GetAttribute(key) == true
	if down ~= wasDown then
		root:SetAttribute(key, down)
	end
	return down and not wasDown
end

local function normalizeSlot(raw: any, count: number): number
	if type(raw) == "number" and raw >= 1 and raw <= count and raw % 1 == 0 then
		return raw
	end
	return 0
end

local function sanitizeMask(raw: any): number
	if type(raw) == "number" and raw >= 0 and raw <= 0xFFFFFFFF and raw % 1 == 0 then
		return bit32.band(raw, ALL_SLOTS_MASK)
	end
	return 0
end

local function readPrevMask(root: Attributes): number
	local rawMask = root:GetAttribute("CombatSlotMask")
	if type(rawMask) == "number" then
		return sanitizeMask(rawMask)
	end
	local legacyHeld = normalizeSlot(root:GetAttribute("CombatSlotHeld"), MAX_SLOTS)
	return if legacyHeld ~= 0 then bit32.lshift(1, legacyHeld - 1) else 0
end

local function firstSlot(mask: number, count: number): number
	local limit = math.min(count, MAX_SLOTS)
	for slot = 1, limit do
		if bit32.btest(mask, bit32.lshift(1, slot - 1)) then
			return slot
		end
	end
	return 0
end

-- With slots, keys and cycling count through the carried weapons only.
local function switchTarget(
	root: Attributes,
	input: Input,
	index: number,
	total: number,
	slots: { number }?,
	replacement: number?
): number
	local count = if slots then #slots else total
	local cycle = edge(root, "CombatNextHeld", input.nextWeapon == true)
	local prevMask = readPrevMask(root)
	local mask: number
	local overflowSlot = 0
	local rawMask = input.slotMask
	if type(rawMask) == "number" then
		mask = sanitizeMask(rawMask)
		local prevHeld = root:GetAttribute("CombatSlotHeld")
		if prevHeld ~= nil and prevHeld ~= 0 then
			root:SetAttribute("CombatSlotHeld", 0)
		end
	else
		local slot = normalizeSlot(input.slot, count)
		mask = if slot >= 1 and slot <= MAX_SLOTS then bit32.lshift(1, slot - 1) else 0
		local prevHeld = root:GetAttribute("CombatSlotHeld")
		local prevHeldSlot = if type(prevHeld) == "number" then prevHeld else 0
		if slot ~= prevHeldSlot then
			root:SetAttribute("CombatSlotHeld", slot)
			if slot > MAX_SLOTS then
				overflowSlot = slot
			end
		end
	end
	if mask ~= prevMask or (mask ~= 0 and type(root:GetAttribute("CombatSlotMask")) ~= "number") then
		root:SetAttribute("CombatSlotMask", mask)
	end
	if overflowSlot ~= 0 then
		return if slots then slots[overflowSlot] or index else overflowSlot
	end
	local rising = bit32.band(mask, bit32.bnot(prevMask))
	local slotTarget = firstSlot(rising, count)
	if slotTarget ~= 0 then
		return if slots then slots[slotTarget] else slotTarget
	end
	if not slots then
		return if cycle then index % count + 1 else index
	end
	local at = table.find(slots, index)
	if not at then
		return if replacement and table.find(slots, replacement) then replacement else slots[1]
	end
	return if cycle then slots[at % count + 1] else index
end

-- Rocket stock belongs to this life. Standard weapons can refill freely.
local function unlimited(carry: Carry?, weapon: Weapon): boolean
	return carry ~= nil and carry.infiniteReserve == true and weapon.name ~= "RPG"
end

-- The resupply clock belongs to the character, even with another special
-- selected. Read only the active or the saved stock, never both copies.
local function resupply(
	inventory: Attributes,
	weapons: { read [number]: Weapon },
	index: number,
	ammo: number,
	reserve: number,
	now: number
): number
	local due = inventory:GetAttribute("CombatRocketAt")
	if type(due) ~= "number" or now < due then
		return reserve
	end
	for slot, weapon in weapons do
		local interval = weapon.regen
		if weapon.name == "RPG" and interval and interval > 0 then
			local loaded = if slot == index
				then ammo
				else inventory:GetAttribute(`CombatAmmo{slot}`) or weapon.magazine
			local stock = if slot == index
				then reserve
				else inventory:GetAttribute(`CombatReserve{slot}`) or weapon.reserve
			local capacity = weapon.magazine + weapon.reserve - loaded
			local earned = 1 + math.floor((now - due) / interval)
			stock = math.min(capacity, stock + earned)
			inventory:SetAttribute(
				"CombatRocketAt",
				if stock == capacity then nil else due + earned * interval
			)
			if slot == index then
				return stock
			end
			inventory:SetAttribute(`CombatReserve{slot}`, stock)
			break
		end
	end
	return reserve
end

-- Windup and recovery are committed. A rising guard cannot overlap a cut,
-- refresh while held, or refund a parry cooldown by swapping weapons.
local function bladeStep(
	root: Attributes,
	tuning: Katana,
	now: number,
	equipUntil: number,
	nextFire: number,
	buffer: number,
	queuedAt: number,
	pressed: boolean,
	guarding: boolean,
	parryPressed: boolean
): (boolean, number, number)
	local ready = math.max(equipUntil, nextFire)
	local untilTime: number = root:GetAttribute("CombatParryUntil") or 0
	local cooldown: number = root:GetAttribute("CombatParryReady") or 0
	if parryPressed and now >= ready and now >= cooldown then
		untilTime = now + tuning.parryWindow
		root:SetAttribute("CombatParryUntil", untilTime)
		root:SetAttribute("CombatParryReady", now + tuning.parryCooldown)
	end
	local active = now < untilTime
	local guard = active or (guarding and now >= ready)
	if root:GetAttribute("CombatGuard") ~= guard then
		root:SetAttribute("CombatGuard", guard)
	end
	if active or guarding then
		return false, nextFire, 0
	end
	if now < ready then
		if pressed and ready - now <= buffer then
			queuedAt = ready
		end
		return false, nextFire, queuedAt
	end
	if not pressed and (queuedAt == 0 or now > queuedAt + buffer) then
		return false, nextFire, 0
	end
	local combo: number = root:GetAttribute("CombatCombo") or 0
	if now >= nextFire - tuning.interval + tuning.comboTimeout then
		combo = 0
	end
	root:SetAttribute("CombatCombo", combo % 3 + 1)
	return true, now + tuning.interval, 0
end

function WeaponState.step(
	root: Attributes,
	weapons: { read [number]: Weapon },
	input: Input,
	now: number,
	inventory: Attributes,
	carry: Carry?,
	katana: Katana
): (boolean, boolean)
	local slots = if carry then carry.slots else nil
	local index: number = root:GetAttribute("CombatWeapon") or 1
	local weapon = weapons[index]
	local ammo: number = root:GetAttribute("CombatAmmo") or weapon.magazine
	local reserve: number = root:GetAttribute("CombatReserve") or weapon.reserve
	local reloadUntil: number = root:GetAttribute("CombatReloadUntil") or 0
	local equipUntil: number = root:GetAttribute("CombatEquipUntil") or 0
	local nextFire: number = root:GetAttribute("CombatNextFire") or 0
	local burstLeft: number = root:GetAttribute("CombatBurstLeft") or 0
	local burstAt: number = root:GetAttribute("CombatBurstAt") or 0
	local parryPressed = edge(inventory, "CombatGuardHeld", input.ads == true)
	local firePressed = edge(root, "CombatFireHeld", input.fire == true)
	local reloadPressed = edge(root, "CombatReloadHeld", input.reload == true)

	reserve = resupply(inventory, weapons, index, ammo, reserve, now)
	if reloadUntil > 0 and now >= reloadUntil then
		local rounds = weapon.magazine - ammo
		if not unlimited(carry, weapon) then
			rounds = math.min(rounds, reserve)
			reserve -= rounds
		end
		ammo += rounds
		reloadUntil = 0
	end

	-- Only inactive slots need saved copies. Switching interrupts unfinished actions.
	local target = switchTarget(root, input, index, #weapons, slots, if carry then carry.replacement else nil)
	if target ~= index then
		if weapon.name == "Katana" then
			root:SetAttribute("CombatCombo", nil)
			root:SetAttribute("CombatGuard", nil)
			root:SetAttribute("CombatParryUntil", nil)
		end
		inventory:SetAttribute(`CombatAmmo{index}`, ammo)
		inventory:SetAttribute(`CombatReserve{index}`, reserve)
		inventory:SetAttribute(`CombatReady{index}`, nextFire)
		index = target
		weapon = weapons[index]
		ammo = inventory:GetAttribute(`CombatAmmo{index}`) or weapon.magazine
		reserve = inventory:GetAttribute(`CombatReserve{index}`) or weapon.reserve
		equipUntil = now + weapon.equipTime
		nextFire = inventory:GetAttribute(`CombatReady{index}`) or 0
		reloadUntil, burstLeft, burstAt = 0, 0, 0
	end

	local infinite = unlimited(carry, weapon)
	-- A blade uses the same input, cooldown and prediction as a gun. Keep a
	-- single ready charge so a swing cannot run dry or start a reload.
	local blade = weapon.name == "Katana"
	-- Keep the raw secondary input for parries, but never grant scoped spread while sprinting.
	local aims = not blade and not input.sprinting and input.ads == true

	-- Between bursts, a positive burstAt can hold one early trigger tap.
	-- Switches clear it above. Do not carry taps through a reload or long stall.
	local buffer = weapon.triggerBuffer or 0
	local queued = burstLeft == 0 and burstAt > 0 and now <= burstAt + buffer
	if burstLeft == 0 and not queued then
		burstAt = 0
	end
	local fired = false
	local equipped = now >= equipUntil
	if blade then
		ammo, reloadUntil, burstLeft = 1, 0, 0
		fired, nextFire, burstAt = bladeStep(
			root,
			katana,
			now,
			equipUntil,
			nextFire,
			buffer,
			burstAt,
			firePressed,
			input.ads == true,
			parryPressed
		)
	elseif equipped and reloadUntil == 0 then
		if reloadPressed and burstLeft == 0 and ammo < weapon.magazine and (infinite or reserve > 0) then
			burstAt = 0
			reloadUntil = now + weapon.reloadTime
		elseif ammo > 0 then
			if burstLeft > 0 then
				fired = now >= burstAt
			elseif firePressed and not weapon.automatic and now < nextFire and nextFire - now <= buffer then
				burstAt = nextFire
			elseif
				now >= nextFire and (queued or firePressed or (weapon.automatic and input.fire == true))
			then
				-- Carry fractional ticks across continuous fire. Never bank a missed shot.
				local period = 60 / weapon.rpm
				local start = if queued or firePressed or now - nextFire >= period then now else nextFire
				nextFire = start + period
				burstLeft = math.min(weapon.burst, ammo)
				burstAt = start
				fired = true
			end
			if fired then
				ammo -= 1
				burstLeft -= 1
				local burstStart = if now - burstAt >= weapon.burstDelay then now else burstAt
				burstAt = if burstLeft > 0 then burstStart + weapon.burstDelay else 0
			end
		end
		if ammo == 0 and (infinite or reserve > 0) then
			burstAt = 0
			reloadUntil = now + weapon.reloadTime
		end
	end

	local interval = weapon.regen
	if
		fired
		and weapon.name == "RPG"
		and interval
		and interval > 0
		and inventory:GetAttribute("CombatRocketAt") == nil
	then
		inventory:SetAttribute("CombatRocketAt", now + interval)
	end
	root:SetAttribute("CombatWeapon", index)
	root:SetAttribute("CombatAmmo", ammo)
	root:SetAttribute("CombatReserve", reserve)
	root:SetAttribute("CombatReloadUntil", reloadUntil)
	root:SetAttribute("CombatEquipUntil", if equipped then 0 else equipUntil)
	root:SetAttribute("CombatADS", aims and equipped and reloadUntil == 0)
	root:SetAttribute("CombatNextFire", nextFire)
	root:SetAttribute("CombatBurstLeft", burstLeft)
	root:SetAttribute("CombatBurstAt", burstAt)
	root:SetAttribute("CombatShot", (root:GetAttribute("CombatShot") or 0) + (if fired then 1 else 0))
	-- Auto-reload lowers the sights after this shot. Preserve its spread for ballistics.
	return fired, fired and aims
end

return WeaponState
