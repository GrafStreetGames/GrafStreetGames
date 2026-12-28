--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Pose = require(ReplicatedStorage.Shared.AvatarPose)
local avatar = require(ReplicatedStorage.Shared.Config.Avatar)
local weaponAttribute = require(script.Parent.WeaponAttributes)

return function(root: BasePart, weapon: Combat.Weapon)
	local shot: number = weaponAttribute(root, "CombatShot") or 0
	local clock = ReplicatedStorage:FindFirstChild("CombatClock")
	local now: number = if clock then (clock:GetAttribute("Time") :: number?) or time() else time()
	local reload = ((weaponAttribute(root, "CombatReloadUntil") or 0) - now) / weapon.reloadTime
	local drawing = ((weaponAttribute(root, "CombatEquipUntil") or 0) - now) / weapon.equipTime
	local firedAt = (weaponAttribute(root, "CombatNextFire") or 0) - 60 / weapon.rpm
	local kick = if shot > 0 then 1 - (now - firedAt) / avatar.kickDuration else 0
	local hold = Pose.hold(reload, drawing, kick, weaponAttribute(root, "CombatADS") == true)

	local free = weapon.name ~= "Katana"
		and not weaponAttribute(root, "CombatADS")
		and reload <= 0
		and drawing <= 0
		and kick <= 0
	return hold, free, math.clamp(math.max(drawing, reload, kick), 0, 1), reload, drawing
end
