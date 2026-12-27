-- The test stage: one wall with every kind of sign, a deck with a rail round its corner, a stair down from it.
local r = require("@lune/roblox")

local LiveSigns = require("../../tools/city/parts/LiveSigns")
local Rails = require("../../tools/city/parts/Rails")
local StubKit = require("./StubKit")

return function()
	local stage = r.Instance.new("Model")
	stage.Name = "SignsStage"
	stage.ModelStreamingMode = r.Enum.ModelStreamingMode.Persistent
	local k = StubKit("Stage", stage)
	local function box(name: string, x0, y0, z0, x1, y1, z1, rgb, material)
		local p = k.part(
			"Ground",
			name,
			{ x1 - x0, y1 - y0, z1 - z0 },
			r.CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			rgb,
			{ material = material }
		)
		return p
	end
	box("floor", -80, -2, -20, 80, 0, 90, { 54, 48, 53 })
	box("wall", -40, 0, -24, 40, 30, -20, { 50, 52, 64 })
	local function sign(kind: any, x: number, y: number, options: any?)
		return LiveSigns.place(k, kind, { face = "+z", x = x, y = y, z = -20 }, options)
	end
	sign("shop", -26, 11, { name = "VOLU", light = true })
	sign("blade", -15, 17, { name = "KETTA" })
	sign("screen", -3, 16, { light = true })
	sign("arrow", 13, 12)
	sign("tube", 27, 13, { light = true })
	sign("shop", 13, 22, { name = "ZUMI", colour = "teal", pattern = "chase" })
	sign("shop", -27, 23, { name = "ODAX", colour = "lime", pattern = "steady" })

	-- A deck 8 high with a rail round three sides, and a stair that comes down from the fourth.
	box("deck", 20, 7.2, 20, 44, 8, 40, { 88, 80, 82 })
	for _, x in { 21, 42 } do
		for _, z in { 21, 37 } do
			box("column", x, 0, z, x + 1, 7.2, z + 1, { 46, 42, 46 })
		end
	end
	Rails.around(k, 20, 20, 44, 40, 8, "nes")
	Rails.stair(k, { axis = "x", side = 26, wide = 6, foot = 4, head = 20, base = 0, top = 8 })
	-- The two rest pieces of the fourth side, beside the stair.
	Rails.line(k, { { 20.35, 8, 20.35 }, { 20.35, 8, 25.8 } }, { from = "joined", to = "post" })
	Rails.line(k, { { 20.35, 8, 32.2 }, { 20.35, 8, 39.65 } }, { from = "post", to = "joined" })

	local spawn = r.Instance.new("SpawnLocation")
	spawn.Anchored, spawn.Size = true, r.Vector3.new(6, 0.4, 6)
	spawn.CFrame = r.CFrame.new(0, 0.2, 16)
	spawn.Color = r.Color3.fromRGB(78, 70, 72)
	spawn.Parent = stage
	return stage, k
end
