-- Neon signs of the old street, all living signs (tools/city/parts/LiveSigns): each is one electrical unit that
-- goes dark when any part of it is hit. The signs of the plan hang flat on their walls; blades stand out along the
-- streets, so that they are seen down the whole view.
local Kit = require("../../kit")
local Layout = require("../../layout")
local LiveSigns = require("../../parts/LiveSigns")
local Shared = require("./shared")
local Smooth = require("../../smooth")

local LIT = 8 -- the nearest signs carry a real light, which dies with them
local FLAT = { "screen", "arrow", "tube", "shop" }
local SHOPS = { "RAMU", "UDO", "MOKA", "VOLT" }
local BLADES = { "UDO", "KAI", "VOX", "ZIM", "ART", "DOM", "OKA", "LUM", "TEA" }
local COLOURS = { "orange", "cyanHot", "amber", "lime", "pink" }
local MOST = 15 -- blades

local function face(n: { number }): any
	return if n[1] > 0 then "+x" elseif n[1] < 0 then "-x" elseif n[2] > 0 then "+z" else "-z"
end

return function(k: Kit.Kit)
	local signs, WAY = Layout.signs, Layout.WAY
	local order = {}
	for i, s in signs do
		table.insert(order, { i = i, s = s, d = Layout.radius(s.at[1], s.at[2]) })
	end
	table.sort(order, function(a, b)
		if a.d ~= b.d then
			return a.d < b.d
		end
		return a.i < b.i
	end)
	for rank, entry in order do
		local i, s = entry.i, entry.s
		local kind = FLAT[(i - 1) % #FLAT + 1]
		local circuit = LiveSigns.place(k, kind :: any, {
			face = face(WAY[s.face]),
			x = s.at[1] + WAY[s.face][1] * 0.03,
			y = 14.47,
			z = s.at[2] + WAY[s.face][2] * 0.03,
		}, {
			colour = COLOURS[i % #COLOURS + 1],
			name = if kind == "shop" then SHOPS[i % #SHOPS + 1] else nil,
			light = rank <= LIT,
			street = true,
		})
		-- Short, so that no light comes through the floor of the upper city.
		for _, item in circuit:GetDescendants() do
			if item:IsA("PointLight") then
				item.Range = 12
			end
		end
	end

	local _, long = Shared.walls()
	local taken: { { number } } = {}
	for _, sign in signs do
		table.insert(taken, { sign.at[1], sign.at[2] })
	end
	-- One large screen over the market row on each side of the courts of A and C.
	for _, court in { -384, 384 } do
		for _, side in { -1, 1 } do
			local best: Shared.Bay?, score = nil, math.huge
			for _, run in long do
				local d = math.sqrt((run.x - court) ^ 2 + (run.z - side * 30) ^ 2)
				if
					not run.flush
					and not Smooth.front(run)
					and not run.tower
					and run.wide >= 14
					and run.z * side > 0
					and d < score
					and d < 90
				then
					best, score = run, d
				end
			end
			if best then
				local n = WAY[best.face]
				local x, z = best.x + n[1] * 0.04, best.z + n[2] * 0.04
				table.insert(taken, { x, z })
				LiveSigns.place(k, "screen", { face = face(n), x = x, y = 16.4, z = z }, {
					colour = if side > 0 then "cyanHot" else "amber",
				})
			end
		end
	end
	local blades = 0
	-- Walls in the courts and along the judged streets get their signs first.
	local hot = { { -384, 0 }, { 384, 0 }, { -94, -200 }, { -80, -150 }, { 250, -110 }, { 0, -300 } }
	local function far(run): number
		local least = math.huge
		for _, p in hot do
			least = math.min(least, (run.x - p[1]) ^ 2 + (run.z - p[2]) ^ 2)
		end
		return least
	end
	local order2 = table.clone(long)
	table.sort(order2, function(a, b)
		if far(a) ~= far(b) then
			return far(a) < far(b)
		end
		return a.x * 1000 + a.z < b.x * 1000 + b.z
	end)
	for _, run in order2 do
		if run.flush or run.tower or Smooth.front(run) then
			continue
		end
		for at = run.at - run.wide / 2 + 5, run.at + run.wide / 2 - 5, 9 do
			if blades >= MOST then
				break
			end
			local n = WAY[run.face]
			local x = if n[1] ~= 0 then run.plane else at
			local z = if n[1] ~= 0 then at else run.plane
			local free = Layout.radius(x, z) < 360
			for _, t in taken do
				free = free and (t[1] - x) ^ 2 + (t[2] - z) ^ 2 > 34 * 34
			end
			if not free then
				continue
			end
			blades += 1
			table.insert(taken, { x, z })
			-- A little off the round numbers: no face of a bracket in one plane with a pipe or a window behind it.
			local bx = x + if n[1] ~= 0 then n[1] * 0.03 else 0.03
			local bz = z + if n[1] ~= 0 then 0.03 else n[2] * 0.03
			-- Two blades stand a hair higher: their lowest tubes would lie in the plane of a ledge.
			local low = (math.abs(bx + 9) < 3 and math.abs(bz + 274) < 3)
				or (math.abs(bx + 317) < 3 and math.abs(bz + 51) < 3)
			local lift = if low then 15.77 else 15.73
			LiveSigns.place(k, "blade", { face = face(n), x = bx, y = lift, z = bz }, {
				colour = COLOURS[blades % #COLOURS + 1],
				name = BLADES[blades % #BLADES + 1],
				pattern = if blades % 3 == 0 then "chase" else "steady",
			})
		end
	end

	-- Warm places: one lit front per long view, a canopy with lamps and their pool of light on floor and wall. Built
	-- in pairs, so that both halves are alike.
	local WARM = { 255, 176, 104 }
	local spots = { { -240, -150 }, { -240, -230 }, { -80, -200 }, { -384, -30 }, { -20, -300 }, { 40, -40 } }
	local used: { { number } } = {}
	for _, spot in spots do
		local best: Shared.Bay?, score = nil, 70 * 70
		for _, run in long do
			local d = (run.x - spot[1]) ^ 2 + (run.z - spot[2]) ^ 2
			if d >= score or run.flush or run.tower or Smooth.front(run) or run.wide < 10 then
				continue
			end
			local free = true
			for _, u in used do
				free = free and (u[1] - run.x) ^ 2 + (u[2] - run.z) ^ 2 > 40 * 40
			end
			if free then
				best, score = run, d
			end
		end
		if not best then
			continue
		end
		table.insert(used, { best.x, best.z })
		local n = WAY[best.face]
		for _, t in { 1, -1 } do
			local x, z = best.x * t, best.z * t
			local function slab(
				name: string,
				along: number,
				wide: number,
				out: number,
				deep: number,
				y: number,
				high: number,
				rgb,
				opts
			): any
				local px = x + n[1] * t * out + (if n[1] == 0 then along * t else 0)
				local pz = z + n[2] * t * out + (if n[2] == 0 then along * t else 0)
				local size = if n[1] ~= 0 then { deep, high, wide } else { wide, high, deep }
				return k.part("UnderStreets", name, size, k.CF.new(px, y, pz), rgb, opts)
			end
			slab("canopy", 0, 8, 1.3, 2.6, 12.4, 0.5, Shared.TRIM, Shared.DECOR)
			for i = -1, 1 do
				local lens = slab("lens", i * 2.5, 1.8, 1.8, 0.5, 12.05, 0.2, { 190, 150, 110 }, Shared.GLOW)
				-- The middle lamp carries the light.
				if i == 0 then
					local lamp = k.I.new("SpotLight")
					lamp.Face = k.r.Enum.NormalId.Bottom
					lamp.Angle, lamp.Range, lamp.Brightness, lamp.Shadows = 130, 30, 9, false
					lamp.Color = k.C.fromRGB(WARM[1], WARM[2], WARM[3])
					lamp.Parent = lens
					k.light(lens, WARM, 14, 2.4)
				end
			end
		end
	end
end
