--!strict
-- All mutable state lives on the predicted root, including button edges.
local WeaponState = {}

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
}

type Input = {
	fire: boolean,
	ads: boolean,
	reload: boolean,
	slot: number,
	nextWeapon: boolean,
}

local function edge(root: Attributes, key: string, down: boolean): boolean
	local wasDown = root:GetAttribute(key) == true
	if down ~= wasDown then
		root:SetAttribute(key, down)
	end
	return down and not wasDown
end

local function switchTarget(root: Attributes, input: Input, index: number, count: number): number
	local cycle = edge(root, "CombatNextHeld", input.nextWeapon == true)
	local slot = input.slot
	if type(slot) ~= "number" or not (slot >= 1 and slot <= count and slot % 1 == 0) then
		slot = 0
	end
	if slot ~= (root:GetAttribute("CombatSlotHeld") or 0) then
		root:SetAttribute("CombatSlotHeld", slot)
		if slot ~= 0 then
			return slot
		end
	end
	return if cycle then index % count + 1 else index
end

function WeaponState.step(
	root: Attributes,
	weapons: { read [number]: Weapon },
	input: Input,
	now: number
): (boolean, boolean)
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
		local rounds = math.min(weapon.magazine - ammo, reserve)
		ammo += rounds
		reserve -= rounds
		reloadUntil = 0
	end

	-- Only inactive slots need saved copies. Switching interrupts unfinished actions.
	local target = switchTarget(root, input, index, #weapons)
	if target ~= index then
		root:SetAttribute(`CombatAmmo{index}`, ammo)
		root:SetAttribute(`CombatReserve{index}`, reserve)
		root:SetAttribute(`CombatReady{index}`, nextFire)
		index = target
		weapon = weapons[index]
		ammo = root:GetAttribute(`CombatAmmo{index}`) or weapon.magazine
		reserve = root:GetAttribute(`CombatReserve{index}`) or weapon.reserve
		equipUntil = now + weapon.equipTime
		nextFire = root:GetAttribute(`CombatReady{index}`) or 0
		reloadUntil, burstLeft, burstAt = 0, 0, 0
	end

	local fired = false
	local equipped = now >= equipUntil
	if equipped and reloadUntil == 0 then
		if reloadPressed and burstLeft == 0 and ammo < weapon.magazine and reserve > 0 then
			reloadUntil = now + weapon.reloadTime
		elseif ammo > 0 then
			if burstLeft > 0 then
				fired = now >= burstAt
			elseif now >= nextFire and (firePressed or (weapon.automatic and input.fire == true)) then
				-- Carry fractional ticks across continuous fire. Never bank a missed shot.
				local period = 60 / weapon.rpm
				local start = if firePressed or now - nextFire >= period then now else nextFire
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
		if ammo == 0 and reserve > 0 then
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
