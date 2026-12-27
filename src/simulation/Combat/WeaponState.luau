--!strict
-- Active weapon and edges live on the Humanoid. The predicted character
-- holds inactive slot data so six weapons fit within the per-instance limit.
local WeaponState = {}

local MAX_SLOTS = 6
local ALL_SLOTS_MASK = bit32.lshift(1, MAX_SLOTS) - 1

type Attributes = {
	GetAttribute: (any, string) -> any,
	SetAttribute: (any, string, any) -> (),
}

type Weapon = {
	automatic: boolean,
	burst: number,
	burstDelay: number,
	rpm: number,
	magazine: number,
	reserve: number,
	reloadTime: number,
	equipTime: number,
	read triggerBuffer: number?,
}

-- What the player carries. Without it, every weapon is carried and reserve runs out.
export type Carry = {
	read slots: { number }?,
	read infiniteReserve: boolean?,
}

type Input = {
	fire: boolean,
	ads: boolean,
	reload: boolean,
	read slot: number?,
	read slotMask: number?,
	nextWeapon: boolean,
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
	slots: { number }?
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
		return slots[1]
	end
	return if cycle then slots[at % count + 1] else index
end

function WeaponState.step(
	root: Attributes,
	weapons: { read [number]: Weapon },
	input: Input,
	now: number,
	inventory: Attributes,
	carry: Carry?
): (boolean, boolean)
	local slots = if carry then carry.slots else nil
	local infinite = carry ~= nil and carry.infiniteReserve == true
	local index: number = root:GetAttribute("CombatWeapon") or 1
	local weapon = weapons[index]
	local ammo: number = root:GetAttribute("CombatAmmo") or weapon.magazine
	local reserve: number = root:GetAttribute("CombatReserve") or weapon.reserve
	local reloadUntil: number = root:GetAttribute("CombatReloadUntil") or 0
	local equipUntil: number = root:GetAttribute("CombatEquipUntil") or 0
	local nextFire: number = root:GetAttribute("CombatNextFire") or 0
	local burstLeft: number = root:GetAttribute("CombatBurstLeft") or 0
	local burstAt: number = root:GetAttribute("CombatBurstAt") or 0
	local firePressed = edge(root, "CombatFireHeld", input.fire == true)
	local reloadPressed = edge(root, "CombatReloadHeld", input.reload == true)

	if reloadUntil > 0 and now >= reloadUntil then
		local rounds = weapon.magazine - ammo
		if not infinite then
			rounds = math.min(rounds, reserve)
			reserve -= rounds
		end
		ammo += rounds
		reloadUntil = 0
	end

	-- Only inactive slots need saved copies. Switching interrupts unfinished actions.
	local target = switchTarget(root, input, index, #weapons, slots)
	if target ~= index then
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

	-- Between bursts, a positive burstAt can hold one early trigger tap.
	-- Switches clear it above. Do not carry taps through a reload or long stall.
	local buffer = weapon.triggerBuffer or 0
	local queued = burstLeft == 0 and burstAt > 0 and now <= burstAt + buffer
	if burstLeft == 0 and not queued then
		burstAt = 0
	end
	local fired = false
	local equipped = now >= equipUntil
	if equipped and reloadUntil == 0 then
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

	root:SetAttribute("CombatWeapon", index)
	root:SetAttribute("CombatAmmo", ammo)
	root:SetAttribute("CombatReserve", reserve)
	root:SetAttribute("CombatReloadUntil", reloadUntil)
	root:SetAttribute("CombatEquipUntil", if equipped then 0 else equipUntil)
	root:SetAttribute("CombatADS", input.ads == true and equipped and reloadUntil == 0)
	root:SetAttribute("CombatNextFire", nextFire)
	root:SetAttribute("CombatBurstLeft", burstLeft)
	root:SetAttribute("CombatBurstAt", burstAt)
	root:SetAttribute("CombatShot", (root:GetAttribute("CombatShot") or 0) + (if fired then 1 else 0))
	-- Auto-reload lowers the sights after this shot. Preserve its spread for ballistics.
	return fired, fired and input.ads == true
end

return WeaponState
