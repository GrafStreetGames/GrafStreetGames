--!strict
-- The part that holds a character's portal attributes: the head. It is predicted and rolled back with the rest of the
-- body. Movement fills most of the root's 1,024 bytes of attributes, and going over makes the simulation step fail.
return function(root: BasePart): BasePart
	local character = root.Parent
	return (character and character:FindFirstChild("Head") or root) :: BasePart
end
