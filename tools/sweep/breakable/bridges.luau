--!strict
-- The foot bridges' railings break; the decks and girders never do. Each railing that tools/sweep/avenue/streets.luau
-- built is taken out and stands again as short lengths, on a footing inside the deck.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Pen = require("./pen")

local CF = r.CFrame

local Bridges = {}

local LONGEST = 12
local HIGH = 3.5
local half = Pen.half

function Bridges.join(k: any, model: any)
	local rails = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "parapet" and part.Parent.Name == "bridges" then
			table.insert(rails, part)
		end
	end
	for n, rail in rails do
		local at, size = rail.CFrame, rail.Size
		local foot = at.Position.Y - size.Y / 2
		-- The railing's own frame, at height 0.
		local frame = at - at.Position + r.Vector3.new(at.Position.X, 0, at.Position.Z)
		local rgb =
			{ math.round(rail.Color.R * 255), math.round(rail.Color.G * 255), math.round(rail.Color.B * 255) }
		local look = Pen.tone(rgb, rail.Material.Name)
		local long = math.floor(size.Z)
		local new = Pen.structure(k, `bridge/{n}`, frame)
		local f = new("f", "foundation", 0)
		f(
			"strip",
			-0.5,
			foot - 1,
			-long / 2,
			0.5,
			foot,
			long / 2,
			Pen.tone(rgb, "SmoothPlastic", 1),
			"concrete"
		)
		local count = math.ceil(long / LONGEST)
		for i = 1, count do
			local z0 = half(-long / 2 + long * (i - 1) / count)
			local z1 = half(-long / 2 + long * i / count)
			-- The high bridge's last length runs into V2's canopy: it stays.
			if foot > 50 and i == count then
				Frame.put(k, frame, "breakable static")(
					"parapet",
					-0.5,
					foot,
					z0,
					1,
					foot + HIGH,
					z1,
					rgb,
					{ material = look.material }
				)
				continue
			end
			local piece = new(`r{i}`, "prop", 1, "f")
			piece("parapet", -0.5, foot, z0, 1, foot + HIGH, z1, look, "concrete")
		end
		rail:Destroy()
	end
end

return Bridges
