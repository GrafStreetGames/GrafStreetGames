return function(PaneBox)
	local size = Vector3.new(14, 10, 0.4)
	local function near(x, y, z)
		return Vector3.new(x - 1, y - 1, z - 1), Vector3.new(x + 1, y + 1, z + 1)
	end
	return {
		["a box through a straight pane touches it"] = function()
			assert(PaneBox.touches(CFrame.new(0, 0, 0), size, near(0, 0, 0)))
		end,
		["a box beside a straight pane does not"] = function()
			assert(not PaneBox.touches(CFrame.new(0, 0, 0), size, near(0, 0, 3)))
		end,
		["a box in the corner of a turned pane's world box does not touch it"] = function()
			local turned = CFrame.Angles(0, math.rad(45), 0)
			assert(not PaneBox.touches(turned, size, near(4, 0, 4)))
		end,
		["a box on a turned pane touches it"] = function()
			local turned = CFrame.Angles(0, math.rad(45), 0)
			assert(PaneBox.touches(turned, size, near(3, 0, -3)))
		end,
	}
end
