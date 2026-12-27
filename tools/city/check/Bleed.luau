--!strict
-- A light without shadows shines through the upper city's floor. One that hangs under the slab must not reach far
-- enough to stain it: a PointLight's height plus range stays low, and a cone must not point up. The open round in the
-- middle is left out, there is no floor to stain.
local Layout = require("../layout")

export type Result = { name: string, ok: boolean, detail: string }

local TOP = Layout.UNDER + 2 -- how high such a light may reach
local OPEN = Layout.R_RIM

return function(model: any): { Result }
	local bad, worst, under = {}, 0, 0
	local units: { [string]: number } = {}
	for _, light in model:GetDescendants() do
		if not light:IsA("Light") or light.Shadows then
			continue
		end
		local part = light.Parent
		local at = part.CFrame.Position
		if at.Y >= Layout.UNDER or Layout.radius(at.X, at.Z) < OPEN then
			continue
		end
		under += 1
		local rise = light.Range
		if light:IsA("SpotLight") or light:IsA("SurfaceLight") then
			local face = light.Face.Name
			local cf = part.CFrame
			local way = if face == "Top"
				then cf.UpVector
				elseif face == "Bottom" then -cf.UpVector
				elseif face == "Right" then cf.RightVector
				elseif face == "Left" then -cf.RightVector
				elseif face == "Front" then cf.LookVector
				else -cf.LookVector
			-- The highest direction inside the cone.
			local tilt = math.asin(math.clamp(way.Y, -1, 1)) + math.rad(light.Angle / 2)
			rise = light.Range * math.max(0, math.sin(math.min(tilt, math.pi / 2)))
		end
		if at.Y + rise > TOP + 0.01 then
			worst = math.max(worst, at.Y + rise)
			local unit = part
			while unit.Parent ~= model do
				unit = unit.Parent
			end
			units[unit.Name] = (units[unit.Name] or 0) + 1
			table.insert(bad, string.format("%s %s at %d %d %d", unit.Name, part.Name, at.X, at.Y, at.Z))
		end
	end
	local by = {}
	for name, count in units do
		table.insert(by, `{name} {count}`)
	end
	table.sort(by)
	return {
		{
			name = "no light through the floor",
			ok = #bad == 0,
			detail = if #bad == 0
				then `{under} shadowless lights under the slab, all stay below y {TOP}`
				else string.format(
					"%d of %d reach above y %d, the worst to y %d (%s): %s",
					#bad,
					under,
					TOP,
					worst,
					table.concat(by, ", "),
					table.concat(bad, "; ", 1, math.min(#bad, 6))
				),
		},
	}
end
