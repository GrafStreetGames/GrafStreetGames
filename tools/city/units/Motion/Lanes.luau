--!strict
-- What moves along the lanes of Config/CityMotion: people on the pavements above, delivery pods under the promenade.
local Config = require("../../../../src/shared/Config/CityMotion")
local Kit = require("../../kit")
local Palette = require("../../palette")
local Path = require("../../../../src/client/Ambient/Path")
local Person = require("../Upper/Person")

local LANES = { "walkSpoke1", "walkSpoke2", "walkSpoke3", "walkEast1", "walkEast2" }
local PODS = { "podOuter", "podInner" }
local DARK = { 34, 38, 50 }
local SHELL = { { 176, 120, 70 }, { 108, 116, 130 } }

return function(k: Kit.Kit)
	local CF, V = k.CF, k.V
	local person = Person(k)

	local function place(name: string, at: number): any
		local lane = Config.paths[name]
		local path = Path.new(lane.points, lane.corner)
		local x, z, dx, dz = Path.at(path, at)
		return CF.lookAlong(V.new(x, lane.y, z), V.new(dx, 0, dz)), path.length
	end

	for n, lane in LANES do
		for _, half in { "North", "South" } do
			local name = lane .. half
			local _, long = place(name, 0)
			for i = 0, 3 do
				local at = long * (i + 0.17 * (n + i % 3) + 0.04) / 4
				local pose = place(name, at)
				local speed = (3.2 + (n + i) % 4 * 0.45) * (if i % 3 == 0 then -1 else 1)
				local group = k.walker({ Pivot = pose, Path = name, At = at, Speed = speed })
				person(group, if speed < 0 then pose * CF.Angles(0, math.pi, 0) else pose, true)
			end
		end
	end

	local pods = 0
	for n, lane in PODS do
		for _, half in { "North", "South" } do
			local name = lane .. half
			local _, long = place(name, 0)
			for i = 0, 1 do
				pods += 1
				local at = long * (i / 2 + 0.07 * n)
				local pose = place(name, at)
				local group = k.mover(
					"pod",
					pose,
					{ { "travel", Path = name, At = at, Speed = 17 + n * 3 } },
					{ range = 320 }
				)
				local function p(x, y, z, sx, sy, sz, rgb, options)
					return k.part(group, "pod", { sx, sy, sz }, pose * CF.new(x, y, z), rgb, options)
				end
				local metal = { material = "Metal", solid = false, shadow = false }
				p(0, 0, 0, 3.2, 1.2, 5, SHELL[pods % 2 + 1], metal)
				p(0, 0.85, 0.3, 2.2, 0.5, 2.8, DARK, metal)
				p(0, -0.75, 0, 2.2, 0.3, 3.4, DARK, metal)
				for _, s in { -1, 1 } do
					p(s * 2.1, 0.1, 0, 1, 0.5, 1.6, DARK, metal)
					p(s * 2.1, -0.24, 0, 0.7, 0.18, 1.2, { 90, 222, 230 }, Palette.GLOW)
				end
				p(0, 0.1, -2.6, 2.4, 0.35, 0.2, { 255, 226, 176 }, Palette.GLOW)
				local tail = p(0, 0.1, 2.6, 2.4, 0.3, 0.2, { 255, 96, 80 }, Palette.GLOW)
				if i == 0 and half == "North" and n == 1 then
					k.light(tail, { 255, 120, 90 }, 14, 1)
				end
			end
		end
	end
end
