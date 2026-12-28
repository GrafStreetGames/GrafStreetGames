--!strict
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local tuning = require(ReplicatedStorage.Shared.Config.WeaponFocus)

local WeaponFocus = {}
local effect: DepthOfFieldEffect? = nil
local nextCheck = 0
local blocked = false

local function hasOtherFocus(parent: Instance): boolean
	for _, child in parent:GetChildren() do
		if child ~= effect and child:IsA("DepthOfFieldEffect") and child.Enabled then
			return true
		end
	end
	return false
end

function WeaponFocus.clear()
	if effect then
		effect:Destroy()
		effect = nil
	end
	nextCheck = 0
end

function WeaponFocus.update(
	camera: Camera,
	name: string,
	aim: number,
	inspection: number,
	reach: number,
	dt: number
)
	local focus = effect
	if not focus or focus.Parent ~= camera then
		WeaponFocus.clear()
		focus = Instance.new("DepthOfFieldEffect")
		focus.Name = "WeaponFocus"
		focus.Enabled = false
		focus.Parent = camera
		effect = focus
	end

	-- Let another camera mode take over without changing its settings.
	assert(focus, "Weapon focus effect was not initialized")
	nextCheck -= dt
	if nextCheck <= 0 then
		blocked = hasOtherFocus(Lighting) or hasOtherFocus(camera)
		nextCheck = tuning.CheckInterval
	end

	-- Use the already smoothed pose. Returning to aim immediately releases the background.
	local ads = math.clamp(aim, 0, 1)
	local inspect = math.clamp(inspection - ads, 0, 1)
	-- Follow the support hand down to the magazine without defocusing the target.
	local edge = tuning.HipEdge + (tuning.AimEdge - tuning.HipEdge) * ads
	edge += (tuning.ReloadEdge - edge) * math.clamp(reach, 0, 1)
	focus.FocusDistance = (edge + tuning.InspectionRange) / 2
	focus.InFocusRadius = (tuning.InspectionRange - edge) / 2
	local near = tuning.AimNearByWeapon[name] or tuning.AimNear
	focus.NearIntensity = (tuning.HipNear + (near - tuning.HipNear) * ads) * (1 - inspect)
	focus.FarIntensity = tuning.InspectFar * inspect * inspect
	focus.Enabled = not blocked
end

return WeaponFocus
