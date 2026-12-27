--!strict
-- The values of the upper city, set in one place after everything is built: walls, bands, cornices and fascias about
-- half as bright as they were drawn, the raised paving a shade lighter than them. Rims, copings and route edges stay
-- pale, and so do signs, windows and the insides of shops. Colours only: nothing moves.
local Kit = require("../../kit")

local WALL, PAVING, GLAZED = 100, 157, 84 -- brightness (0 to 255) below which a part is left as drawn

local function set(names: { string }): { [string]: boolean }
	local t = {}
	for _, n in names do
		t[n] = true
	end
	return t
end

-- By group, the parts that are wall; `true` means every part of the group.
local WALLS: { [string]: any } = {
	UpperBlocks = true,
	Courts = set({
		"balcony",
		"bay",
		"bay cap",
		"bay post",
		"bay sill",
		"board rim",
		"cooling unit",
		"court column",
		"court planter",
		"gallery",
		"gallery column",
		"roof deck",
	}),
	Loggia = set({ "bed", "bed coping", "coping", "garden wall" }),
	Terraces = set({ "ledge", "pilaster", "terrace end", "terrace wall" }),
	UpperShops = set({ "end wall", "shop base", "shop pier" }),
	UpperRoofs = set({ "penthouse roof", "roof deck", "step", "step cap" }),
	UpperGreen = set({ "front bed" }),
	Walkway = set({ "deck", "pier" }),
}
local PAVED: { [string]: { [string]: boolean } } = { Terraces = set({ "high walk", "terrace" }) }

return function(k: Kit.Kit)
	for _, p in k.unit:GetDescendants() do
		if not p:IsA("BasePart") or p.Material == k.r.Enum.Material.Neon then
			continue
		end
		local group = if p.Parent then p.Parent.Name else ""
		local c = p.Color
		local light = (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) * 255
		local want: number? = nil
		local walls = WALLS[group]
		if walls == true or (walls and walls[p.Name]) then
			if p.Material == k.r.Enum.Material.Glass then
				-- The glass cores behind the storeys darken with their walls; panes and balustrades stay.
				if p.Name:sub(-5) == " core" then
					want = math.max(light * 0.65, GLAZED)
				end
			else
				want = math.max(light * 0.5, WALL)
			end
		elseif PAVED[group] and PAVED[group][p.Name] then
			want = math.max(light * 0.75, PAVING)
		end
		if want and light > want then
			local f = want / light
			p.Color = k.C.new(c.R * f, c.G * f, c.B * f)
		end
	end
end
