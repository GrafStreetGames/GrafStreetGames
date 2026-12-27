--!strict
-- Weapon attributes live on the predicted Humanoid. Health stays on the root.
return function(root: BasePart, attribute: string): any
	local character = root.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid then humanoid:GetAttribute(attribute) else nil
end
