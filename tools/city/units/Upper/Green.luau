--!strict
-- Where the trees once stood: lamp, sign and vent pylons, and six potted trees in all; channels along the rift; flags.
local Kit = require("../../kit")
local Layout = require("../../layout")
local Lib = require("./Lib")
local Tech = require("../../tech")

local UP, RING, TERRACE = Layout.UP, Layout.RING, Layout.TERRACE

return function(k: Kit.Kit)
	local cos, sin, rad = math.cos, math.sin, math.rad
	local box, CF = k.box, k.CF
	local spots = 0
	local function spot(x: number, y: number, z: number, small: boolean)
		spots += 1
		Tech.pylon(k, x, y, z, if small then 2 else 3.5, spots)
	end

	for i = 0, 15 do
		local a = rad(i * 22.5 + 11.25)
		-- Six trees on the whole map, in pairs that are each other turned half round.
		if i == 4 or i == 12 then
			Tech.tree(k, 102 * cos(a), UP, 102 * sin(a))
		else
			spot(102 * cos(a), UP, 102 * sin(a), false)
		end
		if i == 3 or i == 11 then
			Tech.tree(k, 55 * cos(a), RING, 55 * sin(a))
		elseif i % 2 == 1 then
			spot(55 * cos(a), RING, 55 * sin(a), true)
		end
	end
	for _, a in Layout.BRIDGES do
		for _, o in { -17, -8, 8, 17 } do
			spot(122 * cos(rad(a + o)), TERRACE, 122 * sin(rad(a + o)), true)
		end
	end
	for n, g in Layout.grid do
		-- Every second spot, and the same for a spot and its twin in the other half.
		local twin = (math.abs(g[1]) + math.abs(g[2])) % 84 < 42
		if n > 0 and twin and Layout.upperFree(g[1], g[2], 7) and Layout.radius(g[1], g[2]) > 190 then
			spot(g[1], UP, g[2], false)
		end
	end

	-- A pair of pylons marks the foot of each terrace stair.
	for _, a in Layout.BRIDGES do
		for _, o in { -7.5, 7.5 } do
			local x, z = 170 * cos(rad(a + o)), 170 * sin(rad(a + o))
			if Layout.upperFree(x, z, 4) and not Layout.rift(x, z) then
				if o > 0 and a % 180 == 0 then
					Tech.tree(k, x, UP, z)
				else
					spot(x, UP, z, true)
				end
			end
		end
	end

	-- A cable channel outside the rift, a lit edge to the glass.
	for _, a in { 0, 180 } do
		for i = 0, 11 do
			local q = rad(a - 30 + i * 5.45)
			local x, z = 183.5 * cos(q), 183.5 * sin(q)
			if Layout.upperFree(x, z, 2) then
				local at = CF.new(x, 0, z) * CF.Angles(0, -q, 0)
				k.part(
					"Green",
					"cable channel",
					{ 3, 0.3, 11 },
					at * CF.new(0, UP + 0.15, 0),
					Tech.DARK,
					Tech.GRATE
				)
				k.part(
					"Glow",
					"channel line",
					{ 0.3, 0.2, 9 },
					at * CF.new(1.75, UP + 0.11, 0),
					Tech.WARM,
					Lib.GLOW
				)
				if i % 3 == 1 then
					k.part(
						"Green",
						"junction box",
						{ 1.8, 1.1, 2.4 },
						at * CF.new(0, UP + 0.85, 0),
						Tech.WORN,
						Tech.METAL
					)
				end
			end
		end
	end

	-- Flags: at the foot of each bridge, round the courts and in front of the bases.
	local flags = 0
	local function flag(x: number, y: number, z: number, yaw: number, rgb: Lib.Rgb)
		flags += 1
		box("Green", "flag pole", x - 0.3, y, z - 0.3, x + 0.3, y + 17, z + 0.3, Lib.STEEL, Lib.METAL)
		local at = CF.new(x, y + 13, z) * CF.Angles(0, yaw, 0)
		-- The pivot's Y is the pole: spinning it a little to and fro would need a swing, so the cloth waves with sway
		-- about the line where it is tied.
		local group = k.mover(
			"flag",
			at * CF.Angles(0, math.pi / 2, 0),
			{ { "sway", Degrees = 5, Seconds = 2.6 + flags % 4 * 0.3 } },
			{ range = 220, phase = flags * 1.3 }
		)
		k.part(
			group,
			"flag",
			{ 4.2, 6.6, 0.2 },
			at * CF.new(2.4, 0, 0),
			rgb,
			{ material = "Fabric", solid = false }
		)
		k.part(
			group,
			"flag band",
			{ 4.3, 1.1, 0.3 },
			at * CF.new(2.4, 1.4, 0),
			{ 236, 232, 222 },
			{ material = "Fabric", solid = false }
		)
	end
	for _, a in Layout.BRIDGES do
		for _, side in { -9, 9 } do
			local q = rad(a)
			local x, z = 87.4 * cos(q) - side * sin(q), 87.4 * sin(q) + side * cos(q)
			flag(x, UP, z, -q, if a % 180 == 0 then { 224, 168, 88 } else { 70, 140, 150 })
		end
	end
	for _, s in { -1, 1 } do
		for _, z in { -26, 26 } do
			flag(s * 384 + s * 30, UP, z, if s < 0 then math.pi else 0, { 224, 168, 88 })
		end
		for _, x in { -76, 76 } do
			flag(x, UP, s * 366, if x < 0 then math.pi else 0, { 70, 140, 150 })
		end
	end
end
