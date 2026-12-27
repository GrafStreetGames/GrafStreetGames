--!strict
-- Hangs what the other units built into the wind: vines, chains, banners and cloth flaps sway about their top, in the
-- plane of their wall. Only parts that nothing collides with and that do not move yet are taken.
local Kit = require("../../kit")

local HANGING = {
	vine = 2.2,
	chain = 1.4,
	banner = 1.6,
	["banner mark"] = 1.6,
	["banner bar"] = 1.6,
	["awning flap"] = 5,
}
local REACH = 12 -- parts this close share a group

return function(k: Kit.Kit)
	local CF, V = k.CF, k.V
	local found = {}
	for _, item in k.unit.Parent:GetDescendants() do
		if not item:IsA("BasePart") or not HANGING[item.Name] or item.CanCollide then
			continue
		end
		local above = item.Parent
		local moving = false
		while above and above ~= k.unit.Parent do
			moving = moving or above:HasTag("CityMotion")
			above = above.Parent
		end
		if not moving then
			table.insert(found, item)
		end
	end
	local clusters: { { family: string, normal: any, x: number, z: number, top: number, parts: { any } } } =
		{}
	for _, item in found do
		local family = if string.find(item.Name, "banner") then "banner" else item.Name
		local cf, size = item.CFrame, item.Size
		local normal = if size.X < size.Z then cf.RightVector else cf.LookVector
		local p = cf.Position
		local top = p.Y + size.Y / 2
		local home = nil
		for _, c in clusters do
			if
				c.family == family
				and math.abs(c.normal:Dot(normal)) > 0.98
				and math.abs(c.x - p.X) < REACH
				and math.abs(c.z - p.Z) < REACH
				and math.abs(c.top - top) < 3
			then
				home = c
				break
			end
		end
		if home then
			home.top = math.max(home.top, top)
			table.insert(home.parts, item)
		else
			table.insert(
				clusters,
				{ family = family, normal = normal, x = p.X, z = p.Z, top = top, parts = { item } }
			)
		end
	end
	for i, c in clusters do
		local group = k.mover(
			c.family,
			CF.lookAlong(V.new(c.x, c.top, c.z), c.normal),
			{ { "sway", Degrees = HANGING[c.parts[1].Name], Seconds = 3.4 + i % 5 * 0.5 } },
			{ range = 220, phase = i * 0.91 }
		)
		local all = k.unit.Moving:GetChildren()
		local model = all[#all]
		local _ = group
		for _, part in c.parts do
			part.Parent = model
			k.count.moving += 1
		end
	end
end
