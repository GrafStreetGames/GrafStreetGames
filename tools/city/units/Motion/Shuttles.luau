--!strict
-- The flying shuttles, one model each, built where their timetable has them at the start. The simulation flies what
-- can be touched or hit (deck, hull, rails, portal panels), the client the rest. A dotted light marks each route.
local Config = require("../../../../src/shared/Config/Shuttles")
local Kit = require("../../kit")
local Palette = require("../../palette")
local Timetable = require("../../../../src/shared/ShuttleTimetable")

local HULL = { 222, 214, 198 }
local BAND = { 214, 126, 64 }
local DARK = { 46, 52, 66 }
local PLATE = { 92, 100, 116 }
local SEAM = { 60, 66, 80 }
local GLASS = { 120, 196, 214 }
local CYAN = { 90, 222, 230 }
local TAIL = { 255, 108, 92 }
local WARM = { 255, 208, 140 }
local PANEL = { 126, 142, 152 }

return function(k: Kit.Kit)
	local CF, V, I = k.CF, k.V, k.I
	local METAL = { material = "Metal" }
	local PLAIN = { material = "SmoothPlastic" }
	local DECOR = { material = "Metal", solid = false }
	local GLOW = Palette.GLOW

	for _, name in { "loop east", "loop west", "cross north", "cross south" } do
		local entry = Config.fleet[name]
		local pose = Timetable.pose(Config.routes[entry.route] :: any, entry.mirror, 0)
		local at = CF.new(pose.x, pose.y, pose.z) * CF.Angles(0, pose.yaw, 0)
		local model = I.new("Model")
		model.Name = "Shuttle " .. name
		model.ModelStreamingMode = k.r.Enum.ModelStreamingMode.Persistent
		model:SetAttribute("Shuttle", name)
		model:AddTag(Config.tag)
		model.Parent = k.unit

		-- Boxes in the shuttle's own frame: y up from the underside of the hull, the nose towards -z.
		local function b(n, x0, y0, z0, x1, y1, z1, rgb, options): any
			local cf = at * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
			local p = k.part("Fleet", n, { x1 - x0, y1 - y0, z1 - z0 }, cf, rgb, options)
			p.Parent = model
			p:SetAttribute("Offset", at:ToObjectSpace(cf))
			return p
		end

		-- Hull: a dark keel, a pale body with a colour band, stepped nose and tail.
		b("keel", -6, 0, -11, 6, 1.2, 11, DARK, METAL)
		b("hull", -8, 1.2, -10, 8, 3.6, 10, HULL, METAL)
		for _, s in { -1, 1 } do
			local function ends(n, half, y0, y1, from, to, rgb)
				b(n, -half, y0, math.min(s * from, s * to), half, y1, math.max(s * from, s * to), rgb, METAL)
			end
			ends("nose", 6.5, 1.4, 3.5, 10, 12, HULL)
			ends("nose tip", 4.5, 1.7, 3.3, 12, 13.6, HULL)
			ends("nose keel", 4, 0.4, 1.4, 11, 12.4, DARK)
			-- Head and tail lights.
			for _, x in { -3, 3 } do
				b(
					"lamp",
					x - 0.8,
					2.2,
					s * 13.65 - 0.15,
					x + 0.8,
					2.8,
					s * 13.65 + 0.15,
					if s < 0 then WARM else TAIL,
					GLOW
				)
			end
			b("cockpit", -4, 2.6, s * 12.05 - 0.1, 4, 3.1, s * 12.05 + 0.1, GLASS, GLOW)
		end
		-- The deck one rides on: flat, with a low rim on the long sides only.
		local deck = b("deck", -8, 3.6, -11, 8, 5, 11, PLATE, METAL)
		deck:SetAttribute("Lead", true)
		for z = -8, 8, 4 do
			b("tread", -6.5, 5, z - 0.25, 6.5, 5.15, z + 0.25, SEAM, DECOR)
		end
		b("centre line", -0.2, 5, -10, 0.2, 5.22, 10, CYAN, GLOW)
		for _, s in { -1, 1 } do
			b("rim", s * 7.7 - 0.3, 5, -10, s * 7.7 + 0.3, 5.5, 10, DARK, METAL)
			b("rim light", s * 7.7 - 0.12, 5.5, -9, s * 7.7 + 0.12, 5.64, 9, WARM, GLOW)
			-- Side: a colour band and lit windows, clear of the panel in the middle.
			b("band", s * 8.08 - 0.12, 2.9, -10, s * 8.08 + 0.12, 3.45, -3.6, BAND, DECOR)
			b("band", s * 8.08 - 0.12, 2.9, 3.6, s * 8.08 + 0.12, 3.45, 10, BAND, DECOR)
			for _, z in { -8.6, -6.6, -4.6, 4.6, 6.6, 8.6 } do
				b("window", s * 8.08 - 0.12, 1.7, z - 0.7, s * 8.08 + 0.12, 2.6, z + 0.7, WARM, GLOW)
			end
			-- Upright panel for a portal. Untagged until portals can follow a moving wall.
			local side =
				b("Panel side " .. name, s * 8.3 - 0.2, -0.6, -3.25, s * 8.3 + 0.2, 8.4, 3.25, PANEL, PLAIN)
			side:SetAttribute("SidePanel", true)
			side:SetAttribute("Moving", true)
			for _, z in { -3.55, 3.55 } do
				b("panel frame", s * 8.35 - 0.3, -0.9, z - 0.28, s * 8.35 + 0.3, 8.5, z + 0.28, DARK, DECOR)
				b("panel light", s * 8.72 - 0.08, -0.4, z - 0.07, s * 8.72 + 0.08, 8, z + 0.07, CYAN, GLOW)
			end
			b("panel sill", s * 8.35 - 0.3, -0.9, -3.83, s * 8.35 + 0.3, -0.6, 3.83, DARK, DECOR)
			-- Engine pods at the four corners, with a hot ring below and a short trail.
			for _, z in { -8, 8 } do
				local x = s * 10
				b(
					"strut",
					math.min(s * 8, s * 9),
					1.8,
					z - 0.8,
					math.max(s * 8, s * 9),
					2.8,
					z + 0.8,
					DARK,
					DECOR
				)
				b("pod", x - 1.4, 0.8, z - 2.4, x + 1.4, 3.4, z + 2.4, HULL, DECOR)
				b("pod cap", x - 1, 3.4, z - 1.8, x + 1, 4, z + 1.8, BAND, DECOR)
				b("pod nozzle", x - 1.1, 0, z - 1.6, x + 1.1, 0.8, z + 1.6, DARK, DECOR)
				b("thrust", x - 0.8, -0.25, z - 1.2, x + 0.8, 0, z + 1.2, CYAN, GLOW)
				b("thrust haze", x - 0.55, -2.4, z - 0.8, x + 0.55, -0.25, z + 0.8, CYAN, {
					material = "Neon",
					clear = 0.7,
					solid = false,
					shadow = false,
				})
			end
			local pod = b("trail mount", s * 10 - 0.1, 1.9, -0.1, s * 10 + 0.1, 2.1, 0.1, DARK, {
				clear = 1,
				solid = false,
				shadow = false,
			})
			local top, bottom = I.new("Attachment"), I.new("Attachment")
			top.CFrame, bottom.CFrame = CF.new(0, 0.5, 0), CF.new(0, -0.5, 0)
			top.Parent, bottom.Parent = pod, pod
			k.effect(pod, "Trail", {
				Attachment0 = top,
				Attachment1 = bottom,
				Lifetime = 0.8,
				LightEmission = 1,
				LightInfluence = 0,
				Color = k.r.ColorSequence.new(k.C.fromRGB(CYAN[1], CYAN[2], CYAN[3])),
				Transparency = k.r.NumberSequence.new(0.45, 1),
			})
		end
		b("frame", -8, -0.6, -8, 8, 0, 8, DARK, DECOR)
		local under = b("Panel under " .. name, -7, -0.9, -7, 7, -0.6, 7, PANEL, {
			material = "SmoothPlastic",
			solid = false,
			shadow = false,
		})
		under.CanQuery = true
		under:AddTag("PortalSurface")
		under:SetAttribute("Width", 14)
		under:SetAttribute("Height", 14)
		under:SetAttribute("Facing", "down")
		under:SetAttribute("Front", V.new(0, -1, 0))
		under:SetAttribute("Pair", if entry.route == "loop" then 13 else 14)
		under:SetAttribute("Moving", true)
		local belly = b("belly lamp", -0.5, -1.3, 9, 0.5, -0.9, 10, CYAN, GLOW)
		k.light(belly, CYAN, 26, 1.2)
	end

	-- The routes: short dashes of light under them, lit one after the other in the direction of travel.
	local function dash(x: number, y: number, z: number, yaw: number, order: number)
		local pose = CF.new(x, y, z) * CF.Angles(0, yaw, 0)
		local group = k.mover("route dash", pose, { { "pulse", Seconds = 2.4, Dim = 0.1 } }, {
			phase = -order * 0.3,
			range = 520,
		})
		k.part(group, "dash", { 0.3, 0.18, 2.6 }, pose, CYAN, {
			material = "Neon",
			clear = 0.25,
			solid = false,
			shadow = false,
		})
	end
	local loop = Config.routes.loop
	for i = 0, 35 do
		local a = math.rad(i * 10)
		local r = loop.radius :: number
		dash(r * math.cos(a), loop.y - 2.4, r * math.sin(a), -a, i)
	end
	local cross = Config.routes.cross
	for _, s in { -1, 1 } do
		local i = 0
		for x = -310, 310, 20 do
			i += 1
			dash(s * x, cross.y - 6, s * (cross.z :: number), math.pi / 2, i)
		end
	end
	local _ = V
end
