--!strict
-- The test place of the headquarters kit: two companies side by side, the second turned and bowed, and the inside
-- of a present tower to compare with. Built by `lune run hq-test`.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Headquarters = require("../../tools/city/parts/Headquarters")
local Kit = require("../../tools/city/kit")
local Marks = require("../../tools/city/units/Towers/marks")

local CF = roblox.CFrame

export type Built =
	{ name: string, frame: any, lobby: Headquarters.Room, floor: Headquarters.Room, unit: any }

local function ground(k: Kit.Kit, frame: any, hw: number, front: number)
	local function slab(
		name: string,
		x0: number,
		x1: number,
		z0: number,
		z1: number,
		rgb: { number },
		material: string
	)
		k.part(
			"Ground",
			name,
			{ x1 - x0, 1, z1 - z0 },
			frame * CF.new((x0 + x1) / 2, -0.5, (z0 + z1) / 2),
			rgb,
			{
				material = material,
			}
		)
	end
	slab("paving", -hw - 30, hw + 30, -70, front, { 126, 128, 132 }, "Concrete")
	slab("paving side", -hw - 30, -hw, front, 100, { 112, 114, 118 }, "Concrete")
	slab("paving side", hw, hw + 30, front, 100, { 112, 114, 118 }, "Concrete")
end

return function(): (any, { Built })
	local stage = roblox.Instance.new("Model") :: any
	stage.Name = "HQStage"
	local builds: { Built } = {}

	local function company(name: string, frame: any, style: string, centre: string, bow: number, pad: number)
		local kit = Kit.new(name, stage)
		local options: Headquarters.Options = {
			style = Headquarters.styles[style],
			mark = Marks[style],
			centrepiece = centre,
			room = if style == "TESSUM" then "servers" else "table",
			bow = bow,
			pad = pad,
		}
		local lobby = Headquarters.lobby(kit, frame, options)
		local upper = Headquarters.floor(kit, frame * CF.new(0, 28, 0), options)
		-- The plain roof, so that the upper floor is a room.
		ground(Kit.new(name .. " ground", stage), frame, 48, math.min(0, -bow))
		table.insert(builds, { name = name, frame = frame, lobby = lobby, floor = upper, unit = kit.unit })
	end

	company("ORVANE", CF.new(400, 0, 0), "ORVANE", "ring", 0, 1)
	company("TESSUM", CF.new(640, 0, 0) * CF.Angles(0, math.rad(25), 0), "TESSUM", "stack", -6, -1)

	-- "Now": what stands inside the ORVANE tower of the present city.
	local city = roblox.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1] :: any
	local now = roblox.Instance.new("Model") :: any
	now.Name = "Now"
	now.Parent = stage
	for _, item in city:GetDescendants() do
		if item:IsA("BasePart") then
			local p = item.CFrame.Position
			if p.X > -232 and p.X < -124 and p.Z > -232 and p.Z < -124 and p.Y > 20 and p.Y < 100 then
				item.Parent = now
			end
		end
	end
	return stage, builds
end
