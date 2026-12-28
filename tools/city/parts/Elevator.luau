--!strict
-- The shaft, car, doors, call panels and signs of one lift, built in a frame of its own: x goes through the doors,
-- y up, z across them, and the shaft's middle is at (mx, cz). The towers (units/Lifts) build at identity, the curved
-- city (tools/sweep/parts/Lift) in a turned building's frame. src/simulation/Lifts moves whatever carries the
-- attributes set here, at any yaw. Only yaw: a frame must stand upright.
local r = require("@lune/roblox")

local Config = require("../../../src/shared/Config/Lifts")
local Kit = require("../kit")

local V, CF = r.Vector3, r.CFrame

local DARK, FRAME, GLASS = { 42, 44, 50 }, { 118, 122, 130 }, { 120, 150, 170 }
local WARM, WARMWALL = { 255, 206, 150 }, { 172, 128, 92 }
-- The letters of the sign, as straight strokes in a box 0.6 wide and 1 high: from x, y to x, y.
local LETTERS = {
	L = { { 0, 0, 0, 1 }, { 0, 0, 0.6, 0 } },
	I = { { 0.3, 0, 0.3, 1 }, { 0.1, 0, 0.5, 0 }, { 0.1, 1, 0.5, 1 } },
	F = { { 0, 0, 0, 1 }, { 0, 1, 0.6, 1 }, { 0, 0.55, 0.45, 0.55 } },
	T = { { 0.3, 0, 0.3, 1 }, { 0, 1, 0.6, 1 } },
}

export type Spec = {
	name: string,
	stops: { number }, -- heights of the car's floor in the frame, lowest first
	doors: { { string } }, -- per stop: "o" (towards side), "i" (away from it)
	home: number, -- the stop the car is built at and returns to
	mx: number,
	cz: number,
	side: number, -- 1: "o" faces +x
	way: number, -- the side of the doors the call panels stand on, along z
	base: number, -- the bottom of the shaft
	top: number, -- the underside of its head
	slim: { [number]: boolean }, -- stops with a narrow panel and no board or sign above it
	names: { string }?, -- written on the model with the heights and home; the four towers are in Config instead
	behind: ((x: number, y: number, z0: number, z1: number) -> ())?, -- clears what stands behind an "i" door
}

local Elevator = {}

-- Neon this large blooms white in the dark.
local function dim(c: { number }): { number }
	return { c[1] * 0.55, c[2] * 0.55, c[3] * 0.55 }
end
Elevator.dim = dim

-- Boxes, glows, tubes and the "LIFT" sign in the frame `at`, in the lift's accent colour.
function Elevator.pen(k: Kit.Kit, at: any, accent: { number })
	local function box(name, x0, y0, z0, x1, y1, z1, rgb, material: string?, solid: boolean?)
		return k.part(
			"Lifts",
			name,
			{ math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0) },
			at * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			rgb,
			{
				material = material or "Metal",
				solid = solid,
				far = true,
			}
		)
	end
	local function glow(name, x0, y0, z0, x1, y1, z1, rgb)
		local made = box(name, x0, y0, z0, x1, y1, z1, dim(rgb or accent), "Neon", false)
		made.CastShadow = false
		return made
	end
	local function tube(name, x0, y0, z0, x1, y1, z1, rgb)
		local made = box(name, x0, y0, z0, x1, y1, z1, rgb, "Neon", false)
		made.CastShadow = false
		return made
	end
	-- "LIFT" in thin tubes on a dark box. `middle` is the middle of its face, `out` the way it faces.
	local function sign(middle, out, tall: number)
		local face = at * CF.lookAt(middle, middle + out)
		local wide = tall * 0.6
		local step = wide + tall * 0.3
		-- The tube is as thin against its letter at every size. The small ones are seen close, so they glow less.
		local thick = math.max(tall * 0.057, 0.05)
		local colour = if tall < 2.8 then dim(accent) else accent
		local long = 3 * step + wide
		k.part(
			"Lifts",
			"lift sign",
			{ long + 0.8, tall + 0.8, 0.5 },
			face * CF.new(0, 0, 0.3),
			DARK,
			{ material = "Metal", solid = false, far = true }
		)
		for index, letter in { "L", "I", "F", "T" } do
			for _, stroke in (LETTERS :: any)[letter] do
				local u = -long / 2 + (index - 1) * step + (stroke[1] + stroke[3]) / 2 * tall
				local v = -tall / 2 + (stroke[2] + stroke[4]) / 2 * tall
				local made = k.part(
					"Lifts",
					"lift letter",
					{
						math.abs(stroke[3] - stroke[1]) * tall + thick,
						math.abs(stroke[4] - stroke[2]) * tall + thick,
						0.16,
					},
					face * CF.new(-u, v, -0.02),
					colour,
					{
						material = "Neon",
						solid = false,
						far = true,
					}
				)
				made.CastShadow = false
			end
		end
	end

	return { k = k, at = at, accent = accent, box = box, glow = glow, tube = tube, sign = sign }
end

-- The shaft with its doors and panels. Returns the lift's model.
function Elevator.shaft(pen: any, spec: Spec): any
	local k, accent, stops = pen.k, pen.accent, spec.stops
	local box, glow, tube = pen.box, pen.glow, pen.tube
	local mx, cz, side, way, base, top = spec.mx, spec.cz, spec.side, spec.way, spec.base, spec.top
	local H, D = Config.hole, Config.doorHalf

	-- The shaft: glass between frames, open for a door at each stop, and two light lines up its height.
	local outer, innerX = mx + side * H, mx - side * H
	local function wall(x0, z0, x1, z1, y0, y1)
		if y1 - y0 > 0.05 then
			local made = box("lift shaft", x0, y0, z0, x1, y1, z1, GLASS, "Glass")
			made.Transparency, made.CastShadow = 0.7, false
			made.CollisionGroup = Config.group
		end
	end
	for _, e in { -1, 1 } do
		local z = cz + e * H
		wall(mx - H, z - e * 0.3, mx + H, z, base, top)
		for _, x in { mx - H + 0.3, mx + H - 0.3 } do
			box("lift frame", x - 0.35, base, z - e * 0.7, x + 0.35, top, z - e * 0.06, DARK, "Metal", false)
		end
		local lx = mx - side * (H - 1.05)
		glow("lift line", lx - 0.08, base + 1, z - e * 0.5, lx + 0.08, top, z - e * 0.34)
	end
	box("lift head", mx - H - 0.5, top, cz - H - 0.5, mx + H + 0.5, top + 1.2, cz + H + 0.5, DARK)
	glow("lift head light", mx - H - 0.52, top + 0.3, cz - H - 0.52, mx + H + 0.52, top + 0.7, cz + H + 0.52)

	local model = r.Instance.new("Model")
	model.Name = `Lift {spec.name}`
	model:SetAttribute("Lift", spec.name)
	if spec.names then
		local heights = {}
		for _, y in stops do
			table.insert(heights, tostring(pen.at.Position.Y + y))
		end
		model:SetAttribute("Stops", table.concat(heights, ","))
		model:SetAttribute("Names", table.concat(spec.names, ","))
		model:SetAttribute("Home", spec.home)
	end
	model:AddTag(Config.tag)
	model.ModelStreamingMode = r.Enum.ModelStreamingMode.Persistent
	model.Parent = k.unit

	for _, face in { "o", "i" } do
		local x = if face == "o" then outer else innerX
		local into = if x > mx then -1 else 1 -- towards the middle of the shaft
		local open = {}
		for index, y in stops do
			if table.find(spec.doors[index], face) then
				table.insert(open, { index = index, y = y })
			end
		end
		for _, e in { -1, 1 } do
			wall(x, cz + e * D, x + into * 0.3, cz + e * H, base, top)
		end
		local low = base
		for _, stop in open do
			local y = stop.y
			wall(x, cz - D, x + into * 0.3, cz + D, low, y - 1)
			box("lift sill", x, y - 1, cz - D, x + into * 0.3, y, cz + D, DARK)
			low = y + Config.height
			local H9 = Config.height
			local doorway = pen.at * CF.new(x + into * 0.15, y + H9 / 2, cz)
			-- Two leaves of glass with a pale stile at their meeting edges; each draws back into its jamb.
			for _, e in { -1, 1 } do
				local leaf = box(
					"lift door",
					x + into * 0.05,
					y,
					cz,
					x + into * 0.25,
					y + H9,
					cz + e * D,
					GLASS,
					"Glass"
				)
				leaf.Transparency, leaf.CastShadow, leaf.CollisionGroup = 0.55, false, Config.group
				local stile = box(
					"lift door stile",
					x - into * 0.02,
					y,
					cz + e * 0.05,
					x + into * 0.32,
					y + H9,
					cz + e * 0.4,
					FRAME,
					"Metal",
					false
				)
				for _, piece in { leaf, stile } do
					piece:SetAttribute("LiftStop", stop.index)
					piece:SetAttribute("Home", piece.CFrame)
					piece:SetAttribute("Slide", pen.at:VectorToWorldSpace(V.new(0, 0, e)))
					piece:SetAttribute("Wide", D)
					piece.Parent = model
				end
				stile:SetAttribute("Stile", true)
				if e == 1 then
					leaf:SetAttribute("Doorway", doorway)
				end
			end
			-- The frame: thick and pale, lined with one thin tube. The sides and the top of the tube meet at the corners,
			-- and it glows low enough to keep its colour.
			local out = x - into * 0.7
			local thin, inner = 0.07, D + 0.1
			local high = y + H9 + 0.02 + thin
			for _, e in { -1, 1 } do
				box("lift jamb", x, y, cz + e * D, out, y + H9, cz + e * (D + 0.9), FRAME, "Metal", false)
				tube(
					"lift door light",
					out,
					y,
					cz + e * inner,
					out - into * thin,
					high,
					cz + e * (inner + thin),
					dim(accent)
				):SetAttribute("LiftFrame", stop.index)
			end
			box(
				"lift header",
				x,
				y + H9,
				cz - D - 0.9,
				out,
				y + H9 + 1.4,
				cz + D + 0.9,
				FRAME,
				"Metal",
				false
			)
			tube(
				"lift door light",
				out,
				high - thin,
				cz - inner,
				out - into * thin,
				high,
				cz + inner,
				dim(accent)
			):SetAttribute("LiftFrame", stop.index)
			local facing = if into < 0 then "Right" else "Left"
			-- The call panel beside the door, off the way in: a large square button and what the car is doing.
			-- On the side towards the mouth of the hall below: the other side of the door is solid there.
			-- Narrow on the roof, between the door and the wing wall, where no sign is needed.
			local slim = spec.slim[stop.index] == true
			local broad = if slim then 1.8 else 3.4
			local z0 = if way > 0 then cz + D + 1 else cz - D - 1 - broad
			local z1 = z0 + broad
			local bz = (z0 + z1) / 2 -- the button sits in the middle
			if face == "i" and not slim and spec.behind then
				spec.behind(x, y, z0, z1)
			end
			box("lift call post", x, y, bz - 0.3, x - into * 0.3, y + 2, bz + 0.3, DARK, "Metal", false)
			local post =
				box("lift call", x, y + 2, bz - 0.9, x - into * 0.4, y + 5.6, bz + 0.9, DARK, "Metal", false)
			post:SetAttribute("LiftCall", stop.index)
			post.Parent = model
			local face = x - into * 0.4
			for _, v in { 2.4, 3.8 } do
				tube(
					"lift call light",
					face,
					y + v,
					bz - 0.63,
					face - into * 0.12,
					y + v + 0.14,
					bz + 0.57,
					accent
				):SetAttribute("LiftFrame", stop.index)
			end
			for _, z in { bz - 0.63, bz + 0.43 } do
				tube("lift call light", face, y + 2.54, z, face - into * 0.12, y + 3.8, z + 0.14, accent):SetAttribute(
					"LiftFrame",
					stop.index
				)
			end
			local small = box(
				"lift display",
				face,
				y + 4.3,
				bz - 0.8,
				face - into * 0.08,
				y + 5.3,
				bz + 0.8,
				DARK,
				"SmoothPlastic",
				false
			)
			small:SetAttribute("LiftPanel", stop.index)
			small:SetAttribute("Face", facing)
			small.Parent = model
			-- Where the car is, and the sign, above the button at the height of the eyes.
			if not slim then
				box("lift board", x, y + 5.6, z0, x - into * 0.4, y + 8.3, z1, DARK, "Metal", false)
				local show = box(
					"lift display",
					face,
					y + 5.75,
					z0 + 0.2,
					face - into * 0.08,
					y + 6.75,
					z1 - 0.2,
					DARK,
					"SmoothPlastic",
					false
				)
				show:SetAttribute("LiftDisplay", stop.index)
				show:SetAttribute("Face", facing)
				show.Parent = model
				pen.sign(V.new(face - into * 0.45, y + 7.55, bz), V.new(-into, 0, 0), 0.9)
			end
		end
		wall(x, cz - D, x + into * 0.3, cz + D, low, top)
	end

	return model
end

-- The car of `model`, parked at home.
function Elevator.car(pen: any, spec: Spec, model: any)
	local k, box, stops = pen.k, pen.box, spec.stops
	local mx, cz = spec.mx, spec.cz

	-- The car, parked at its home stop. Open towards the doors, glazed on the other two sides.
	local y = stops[spec.home]
	local h = Config.half
	local function car(name, x0, y0, z0, x1, y1, z1, rgb, material: string?, solid: boolean?)
		local made = box(name, x0, y0, z0, x1, y1, z1, rgb, material, solid)
		made:SetAttribute("Home", made.CFrame)
		made.Parent = model
		return made
	end
	car("lift floor", mx - h, y - 1, cz - h, mx + h, y, cz + h, DARK, "DiamondPlate"):SetAttribute(
		"LiftState",
		true
	)
	car("lift roof", mx - h, y + Config.height, cz - h, mx + h, y + Config.height + 0.6, cz + h, DARK)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			car(
				"lift post",
				mx + sx * h,
				y,
				cz + sz * h,
				mx + sx * (h - 0.8),
				y + Config.height,
				cz + sz * (h - 0.8),
				WARMWALL
			)
		end
	end
	-- One warm lamp in the ceiling, small and in a dark case, so that the cabin reads from outside.
	car(
		"lift lamp case",
		mx - 1.1,
		y + Config.height - 0.12,
		cz - 1.1,
		mx + 1.1,
		y + Config.height,
		cz + 1.1,
		DARK,
		nil,
		false
	)
	local ceiling = car(
		"lift lamp",
		mx - 0.6,
		y + Config.height - 0.2,
		cz - 0.6,
		mx + 0.6,
		y + Config.height - 0.12,
		cz + 0.6,
		{ 235, 190, 135 },
		"Neon",
		false
	)
	ceiling.CastShadow = false
	k.light(ceiling, WARM, 14, 1.4)
	for _, e in { -1, 1 } do
		car("lift kick", mx - h + 0.8, y, cz + e * h, mx + h - 0.8, y + 1.5, cz + e * (h - 0.3), WARMWALL)
		local pane = car(
			"lift pane",
			mx - h + 0.8,
			y + 1.5,
			cz + e * (h - 0.05),
			mx + h - 0.8,
			y + Config.height,
			cz + e * (h - 0.2),
			GLASS,
			"Glass"
		)
		pane.Transparency, pane.CastShadow, pane.CollisionGroup = 0.75, false, Config.group
	end
	-- Where the car is, over each of its two open sides: clear of the way out and of what is aimed at through the
	-- glass.
	for _, e in { -1, 1 } do
		local show = car(
			"lift display",
			mx + e * (h - 0.35),
			y + Config.height - 1.1,
			cz - 2,
			mx + e * (h - 0.2),
			y + Config.height - 0.1,
			cz + 2,
			DARK,
			"SmoothPlastic",
			false
		)
		show:SetAttribute("LiftDisplay", 0)
		show:SetAttribute("Face", if e > 0 then "Left" else "Right")
	end
	-- The car's two controls have no place of their own: each client shows them in front of its own eyes.
	for _, b in { "up", "down" } do
		local button =
			car("lift button", mx - 0.2, y + 4, cz - 0.2, mx + 0.2, y + 4.4, cz + 0.2, DARK, nil, false)
		button.Transparency, button.CastShadow = 1, false
		button:SetAttribute("LiftButton", b)
	end
end

return Elevator
