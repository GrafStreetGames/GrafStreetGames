--!strict
-- Build from the worktree root: lune run art/weapons/forge
-- Units are 1/40 stud. Author along the bore, with right and up in camera space.
local fs = require("@lune/fs")
local r = require("@lune/roblox")
local V, CF = r.Vector3.new, r.CFrame.new
local unit = 1 / 40
local paints = {
	carbon = "16212E",
	rubber = "101923",
	steel = "45596B",
	edge = "708997",
	shadow = "26394B",
	copper = "B56A46",
	ceramic = "CED7CF",
	brass = "E4A550",
	void = "080F19",
	lamp = "FFAB43",
	ice = "79F6FF",
	warning = "FF5943",
}
-- Receiver limits, fore-end, muzzle station, sight height, stock reach and finish.
local plans = {
	Relay = { -12, 26, 62, 84, 31, 39, "527C83", "70F9DD", "E9B755" },
	Zip = { -11, 18, 37, 53, 29, 29, "B84F56", "FF9B53", "F2C6A1" },
	Breaker = { -13, 28, 60, 77, 30, 41, "CC773D", "FFB733", "E2C393" },
	Vesper = { -17, 30, 69, 139, 35, 47, "A8BFC2", "63E9FF", "E56E54" },
	Cadence = { -27, 22, 57, 79, 32, 38, "36628B", "FF6C89", "EAB96C" },
	Beacon = { -8, 17, 23, 32, 28, 0, "E3B862", "84F3D5", "EC8057" },
}
local function build(name, plan, field)
	local rear, front, nose, muzzle, eye, stock, coat, light, trim = table.unpack(plan)
	local palette = table.clone(paints)
	palette.coat, palette.light, palette.trim = coat, light, trim
	local model = r.Instance.new("Model")
	model.Name = name .. (if field then "_Field" else "")
	local pistol = name == "Beacon"
	local sniper = name == "Vesper"
	local smg = name == "Zip"
	local pump = name == "Breaker"
	local bull = name == "Cadence"
	local body = if pistol then 4.6 elseif pump or bull then 7 else 6
	local height = if pistol then 21 elseif smg then 22 else 24
	local motion = nil
	local function box(tag, color, from, to, x, w, low, high, fine)
		if field and fine then
			return
		end
		assert(to > from and high > low and w > 0, tag)
		local p = r.Instance.new("Part")
		p.Name = tag
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = field
		p.Size = V(w, high - low, to - from) * unit
		p.CFrame = CF(x * unit, (low + high) * unit / 2, -(from + to) * unit / 2)
		p.Color = r.Color3.fromHex(assert(palette[color], color))
		if color == "light" or color == "lamp" or color == "ice" or color == "warning" then
			p.Material = r.Enum.Material.Neon
		elseif color == "rubber" or color == "void" then
			p.Material = r.Enum.Material.SmoothPlastic
		else
			p.Material = r.Enum.Material.Metal
			p.Reflectance = if color == "edge" then 0.09 else 0.025
		end
		if motion and not field then
			p:SetAttribute("Motion", motion)
		end
		p.Parent = model
		return p
	end
	-- Cylinder axes follow the bore unless a transverse pin is requested.
	local function lathe(tag, color, a, b, y, d, fine)
		local p = box(tag, color, a, b, 0, d, y - d / 2, y + d / 2, fine)
		if p then
			p.Shape = r.Enum.PartType.Cylinder
			p.Size = V(b - a, d, d) * unit
			p.CFrame = p.CFrame * r.CFrame.Angles(0, math.pi / 2, 0)
		end
		return p
	end
	local function chamfer(tag, color, a, b, x, h, w, angle)
		for _, side in { -1, 1 } do
			local p = box(tag, color, a, b, x * side, w, h - 0.6, h + 0.6)
			p.CFrame = p.CFrame * r.CFrame.Angles(0, 0, math.rad(angle * side))
		end
	end
	local function sides(tag, color, a, b, offset, width, bottom, top, fine)
		for _, sign in { -1, 1 } do
			box(tag, color, a, b, sign * offset, width, bottom, top, fine)
		end
	end
	local function ribbed(a, b, h, w)
		for i = a, b, 3 do
			box("RailTooth", "shadow", i, i + 2, 0, w, h, h + 1, true)
		end
	end
	-- Backstrap, trigger well, stepped grip and finger pads.
	model.PrimaryPart = box("Grip", "rubber", -5, 5, 0, 9, -12, 12)
	box("Throat", "shadow", -6, 8, 0, 10, 6, 12)
	box("Guard", "steel", 4, 15, 0, 4, 0, 2)
	box("GuardFront", "steel", 13, 15, 0, 4, 2, 10)
	box("Trigger", "copper", 8, 10, 0, 2, 4, 9, true)
	box("Hook", "copper", 9, 11, 0, 2, 3, 5, true)
	for j = 0, 3 do
		box("Backstrap", "carbon", -6 - j, -4, 0, 8, 3 - j * 4, 7 - j * 4, true)
		sides("GripTile", if j == 0 then "coat" else "shadow", -5 - j, 4, 4.6, 1, 3 - j * 4, 6 - j * 4, true)
	end
	box("GripHeel", "steel", -9, 5, 0, 10, -13, -10)
	if not pistol then
		local butt = -stock
		box("Buffer", "carbon", butt + 2, rear + 2, 0, 9, 14, 20)
		box("Butt", "rubber", butt, butt + 4, 0, 12, 3, 21)
		if smg then
			sides("Wire", "edge", butt + 3, rear + 1, 4, 2, 7, 9)
			box("Latch", "trim", butt + 4, butt + 7, 0, 10, 14, 20)
		elseif bull then
			box("BullStock", "coat", butt + 3, rear + 5, 0, 14, 8, 21)
			box("Comb", "shadow", butt + 2, rear + 7, 0, 12, 20, 23)
		else
			box("Comb", "shadow", butt + 3, rear + 4, 0, 12, 15, 22)
			box("CheekRest", "coat", butt + 5, rear - 2, 0, 13, 18, 23)
			box("StockHeel", "steel", butt + 3, butt + 10, 0, 10, 6, 15)
			for j = 0, 3 do
				box("Brace", "steel", butt + 7 + j * 5, butt + 13 + j * 5, 0, 6, 7 + j * 2, 10 + j * 2)
			end
			if sniper then
				box("Adjuster", "brass", butt + 9, butt + 15, 0, 9, 5, 9)
				box("Pad", "carbon", butt + 6, rear - 5, 0, 11, 23, 25)
			end
		end
		for i = 0, 3 do
			box("PadGroove", "shadow", butt - 1, butt, 0, 10, 5 + i * 4, 7 + i * 4, true)
		end
	end
	-- Magazines move as a unit, including the witness strip and shoe.
	local mag = if bull then -18 elseif pistol or smg then -1 else 21
	local size = if sniper then 8 elseif pistol or smg then 5 else 6
	local base = if sniper then -4 elseif pump then -6 elseif smg then -24 elseif pistol then -16 else -15
	local width = if pistol or smg then 8 else 10
	motion = "Magazine"
	box("Magazine", "carbon", mag - size, mag + size, 0, width, base, 11)
	box("Shoe", "coat", mag - size - 1, mag + size + 1, 0, width + 2, base - 2, base + 1)
	for j = 0, 2 do
		sides(
			"Flute",
			"steel",
			mag - size + 1 + j * 3,
			mag - size + 2 + j * 3,
			width / 2,
			1,
			base + 2,
			6,
			true
		)
	end
	if not pistol and not smg then
		sides("CountStrip", "brass", mag + size - 3, mag + size - 1, width / 2 + 0.5, 1, base + 4, 5, true)
	end
	motion = nil
	box("Receiver", "carbon", rear, front, 0, body * 2, 9, height - 2)
	box("Lower", "steel", rear + 2, front - 2, 0, body * 2 - 1, 7, 12)
	box("Spine", "shadow", rear, nose, 0, body * 2 - 2, height - 3, height)
	if pistol then
		motion = "Action"
	end
	box("Cowl", "coat", rear + 2, front - 1, 0, body * 2 + 1, 16, height - 1)
	box("RearCap", "steel", rear - 1, rear + 2, 0, body * 2, 12, height - 1)
	sides("Shutter", "void", rear + 4, front - 5, body + 0.5, 1, 14, 19)
	sides("Breech", "steel", rear + 6, front - 9, body + 1, 1, 15, 18, true)
	sides("Lock", "trim", rear + 5, rear + 9, body + 1.5, 1, 15, 18, true)
	for i = 0, 3 do
		sides("Serration", "edge", rear + 2 + i * 2, rear + 3 + i * 2, body + 1, 1, 18, height, true)
	end
	sides("Sideplate", "coat", front - 8, front + 1, body, 2, 10, height - 1)
	sides("Seam", "trim", front - 5, front - 3, body + 1.5, 1, 11, height - 2, true)
	if not pistol then
		motion = "Action"
	end
	box("Bolt", "steel", rear + 9, rear + 15, -body - 2, 4, 15, 18)
	box("BoltKnob", "carbon", rear + 10, rear + 14, -body - 4, 2, 14, 19, true)
	motion = nil
	-- Inlaid fasteners and illuminated service panel, visible on reload.
	for _, pos in { rear + 3, front - 3 } do
		sides("Rivet", "carbon", pos - 1, pos + 1, body + 1.5, 1, 11, 13, true)
	end
	sides("Service", "shadow", rear + 5, front - 8, body, 1, 9, 13, true)
	for i = 0, 2 do
		sides("Code", "light", rear + 6 + i * 3, rear + 8 + i * 3, body + 0.6, 1, 10, 12, true)
	end
	lathe("Barrel", "carbon", front - 2, muzzle - 1, 17, if sniper then 4 else 5.5)
	-- Different fore-end construction and muzzle assemblies for each role.
	if pump then
		lathe("UpperTube", "steel", front, muzzle - 4, 17, 9)
		lathe("FeedTube", "shadow", front, muzzle - 8, 9.5, 7)
		box("Clamp", "trim", nose + 3, nose + 6, 0, 10, 6, 21)
		motion = "Action"
		box("Pump", "carbon", front + 4, nose, 0, 14, 4, 14)
		sides("SlidePanel", "coat", front + 4, nose, 7, 3, 6, 15)
		for x = front + 5, nose - 2, 4 do
			box("PumpRib", "shadow", x, x + 2, 0, 18, 3, 11, true)
			sides("PumpTip", "trim", x, x + 2, 8, 2, 11, 13, true)
		end
		motion = nil
	elseif pistol then
		box("Frame", "steel", front - 1, nose + 2, 0, 10, 10, 19)
		box("RecoilSpring", "carbon", nose, nose + 5, 0, 5, 11, 14)
		motion = "Action"
		box("Slide", "coat", front - 2, nose + 3, 0, 11, 14, height)
		box("TopRib", "carbon", rear, nose + 1, 0, 6, height, height + 1)
		for j = 0, 2 do
			sides("Port", "void", front + j * 3, front + 2 + j * 3, 5.5, 1, 16, 19, true)
		end
		motion = nil
	else
		box("HeatSink", "steel", front, nose, 0, body * 2 - 2, 10, 21)
		box("UnderRail", "carbon", front, nose - 2, 0, 8, 8, 11)
		local breakAt = if smg then 29 elseif sniper then 51 else 42
		for _, run in { { front, breakAt - 1 }, { breakAt + 1, nose } } do
			local a, b = run[1], run[2]
			box("Shell", if a == front then "coat" else "shadow", a, b, 0, body * 2 + 1, 11, 21)
			sides("Lip", "edge", a, b, body - 1, 2, 21, 23, true)
			sides("Intake", "void", a + 1, b - 1, body + 0.5, 1, 14, 19)
			for i = a + 2, b - 2, 4 do
				sides("Louvre", "steel", i, i + 2, body + 1, 1, 14, 19, true)
				sides("Fin", "edge", i, i + 1, body + 1, 1, 19, 20, true)
			end
			sides("Conduit", "trim", a + 1, b - 2, body + 0.6, 1, 11, 13, true)
		end
		box("Band", "trim", breakAt - 1, breakAt + 1, 0, body * 2, 10, 23)
		if smg then
			box("HandStop", "carbon", nose - 6, nose, 0, 8, 0, 12)
			box("FingerRest", "coat", nose - 10, nose - 4, 0, 8, 3, 9)
			lathe("Can", "shadow", nose + 1, muzzle - 3, 17, 10)
		elseif bull then
			box("Bridge", "coat", front - 4, nose - 7, 0, 9, 3, 7)
			box("AngledGrip", "shadow", nose - 14, nose - 6, 0, 9, 4, 11)
			lathe("Coil", "steel", nose, muzzle - 5, 17, 8)
			for j = 0, 2 do
				lathe("Inductor", "trim", nose + 2 + j * 4, nose + 3 + j * 4, 17, 9)
			end
		elseif sniper then
			sides("Bipod", "carbon", front + 5, nose + 6, 5, 3, 6, 9)
			sides("Foot", "coat", nose + 2, nose + 8, 5, 4, 5, 10)
			lathe("Sleeve", "steel", nose, muzzle - 16, 17, 4.5)
			box("Isolator", "trim", nose + 2, nose + 5, 0, 9, 13, 21)
			lathe("Dampener", "shadow", muzzle - 16, muzzle - 4, 17, 6.5)
			for j = 0, 3 do
				lathe("Baffle", "steel", muzzle - 15 + j * 2, muzzle - 14 + j * 2, 17, 7, true)
			end
		else
			box("Stop", "coat", nose - 9, nose - 5, 0, 10, 4, 11)
			box("GasBlock", "steel", nose - 1, nose + 4, 0, 10, 12, 23)
			lathe("Sleeve", "edge", nose + 3, nose + 11, 17, 6)
		end
	end
	if not pistol then
		ribbed(front - 3, nose - 2, height, 8)
	end
	local brake = if pump then 11 elseif sniper then 7 else 8
	lathe("Brake", "steel", muzzle - 7, muzzle, 17, brake)
	lathe("Crown", "carbon", muzzle - 2, muzzle, 17, brake + 0.7)
	lathe("Bore", "void", muzzle, muzzle + 0.15, 17, brake - 2, true)
	for j = 1, 2 do
		sides("Cut", "void", muzzle - 2 - j * 2, muzzle - 1 - j * 2, brake / 2, 0.4, 16, 18, true)
	end
	chamfer("ReceiverBevel", "steel", rear + 1, front, body - 0.6, height - 1.4, 3, -36)
	chamfer("TopEdge", "edge", front, nose, body - 1, height - 2, 3.4, -45)
	chamfer("Undercut", "steel", rear + 2, front, body - 0.7, 10, 3, 42)
	for _, f in { rear + 3, front - 4, nose - 4 } do
		local pin = box("Pin", "carbon", f - 1.2, f + 1.2, 0, body * 2 + 4, 12, 14.4, true)
		if pin then
			pin.Shape = r.Enum.PartType.Cylinder
		end
		sides("PinSlot", "edge", f - 0.65, f + 0.65, body + 2.1, 0.35, 13, 13.4, true)
	end
	-- Raised sight picture. Keep the entire optical axis free of geometry.
	local optic = if pistol then -6 elseif bull then 2 elseif sniper then -5 else -2
	local radius = if sniper then 7.5 elseif pistol or pump then 4.4 elseif smg then 5 else 6
	local depth = if sniper then 41 elseif bull then 12 elseif pump or pistol then 3 else 6
	local bottom = eye - radius
	box("Saddle", "carbon", optic - 2, optic + depth + 2, 0, radius * 2, height - 1, bottom + 1)
	box("Mount", "steel", optic - 1, optic + depth, 0, radius * 2 + 2, bottom - 1, bottom + 1)
	if sniper then
		-- A hollow, faceted tube leaves the world visible through the bore.
		local function ring(a, b, rad, thickness, color, steps)
			for k = 0, steps - 1 do
				local theta = k * 2 * math.pi / steps
				local w = 2 * (rad + thickness / 2) * math.tan(math.pi / steps)
				local p = box("Ocular", color, a, b, 0, w, 0, thickness)
				p.CFrame = CF(0, eye * unit, -(a + b) * unit / 2)
					* r.CFrame.Angles(0, 0, theta)
					* CF(0, rad * unit, 0)
			end
		end
		local count = if field then 8 else 12
		ring(optic, optic + depth, radius, 1.45, "steel", count)
		ring(optic - 2, optic + 4, radius, 2.1, "carbon", count)
		ring(optic + depth - 6, optic + depth + 2, radius, 2.3, "carbon", count)
		for _, f in { optic + 7, optic + 26 } do
			ring(f, f + 3, radius + 1, 1.5, "shadow", count)
			box("ScopeBase", "steel", f, f + 3, 0, 8, height, bottom)
		end
		if not field then
			ring(optic + 4, optic + 5, radius + 1, 0.9, "trim", count)
			ring(optic - 2.5, optic - 2, radius - 0.45, 0.6, "edge", count)
			local lens = lathe("Glass", "steel", optic + 0.5, optic + 1, eye, 2 * radius)
			lens.Material = r.Enum.Material.Glass
			lens.Transparency = 0.86
			lens.Color = r.Color3.fromRGB(53, 139, 179)
		end
		local turret = box("Dial", "carbon", optic + 12, optic + 21, 0, 6, eye + radius, eye + radius + 5)
		turret.Shape = r.Enum.PartType.Cylinder
		turret.Size = V(6, 9, 9) * unit
		turret.CFrame = turret.CFrame * r.CFrame.Angles(0, 0, math.pi / 2)
		if not field then
			for _, top in { eye + radius + 1, eye + radius + 4.5 } do
				local lip = box("DialLip", "steel", optic + 12, optic + 21, 0, 1, top, top + 1)
				lip.Shape = r.Enum.PartType.Cylinder
				lip.Size = V(1, 10, 10) * unit
				lip.CFrame = lip.CFrame * r.CFrame.Angles(0, 0, math.pi / 2)
			end
			for j = 0, 9 do
				local tick = box("Knurl", if j == 0 then "trim" else "shadow", 0, 1, 0, 0.65, 0, 3)
				tick.CFrame = CF(0, (eye + radius + 3) * unit, -(optic + 16.5) * unit)
					* r.CFrame.Angles(0, j * math.pi / 5, 0)
					* CF(0, 0, 4.48 * unit)
			end
		end
		local knob = box("Windage", "carbon", optic + 13, optic + 20, 0, 23, eye - 3.5, eye + 3.5)
		knob.Shape = r.Enum.PartType.Cylinder
		-- Only the outer knobs should be solid.
		knob.Size = V(4, 7, 7) * unit
		knob.CFrame = knob.CFrame * CF(10 * unit, 0, 0)
		local handle = box("BoltStem", "steel", rear + 5, rear + 7, body + 4, 10, 15, 17)
		handle.Shape = r.Enum.PartType.Cylinder
		handle:SetAttribute("Motion", "Action")
		local ball = box("BoltHandle", "carbon", rear + 3, rear + 9, body + 9, 6, 13, 19)
		ball.Shape = r.Enum.PartType.Ball
		ball:SetAttribute("Motion", "Action")
	elseif not pump and not pistol then
		local top = eye + radius
		sides("Housing", "shadow", optic, optic + depth, radius, 2, bottom, top - 2)
		sides("Shoulder", "steel", optic, optic + depth, radius - 1, 2, top - 2, top)
		if not smg then
			box("Hood", "carbon", optic, optic + depth, 0, 2 * radius - 2, top - 1, top + 1)
			box("Crest", "coat", optic + 1, optic + depth - 1, 0, 2 * radius - 3, top + 1, top + 2, true)
		end
		for _, station in { optic - 1, optic + depth - 1 } do
			sides("Bezel", "carbon", station, station + 2, radius, 3, bottom, top - 2)
			if not smg then
				box("Brow", "steel", station, station + 2, 0, radius * 2 - 1, top - 1, top + 1)
			end
			sides("Cap", "edge", station, station + 2, radius - 1, 2, top - 3, top, true)
		end
		sides("Inlay", "coat", optic + 1, optic + depth - 1, radius + 1, 1, bottom + 1, eye - 1, true)
	else
		sides("Fork", "shadow", optic, optic + depth, radius, 3, bottom, eye + 2)
		box("Blade", "carbon", nose - 4, nose, 0, 3, height, eye - 1)
		box("BladePip", "lamp", nose - 5, nose - 3, 0, 2, eye - 2, eye - 1)
	end
	if not sniper then
		sides("Pip", "light", optic - 2, optic - 1, radius, 1, eye - 0.5, eye + 0.5)
	end
	-- Individual sight profiles, with the detailing concentrated around the ocular face.
	if sniper then
		box("Index", "trim", optic - 3, optic - 2, 0, 1, eye + radius, eye + radius + 1, true)
	elseif bull then
		-- Offset burst counter and a luminous three-tick identity.
		box("Computer", "steel", optic - 1, optic + 12, -11, 6, height - 2, eye + 3)
		box("Module", "carbon", optic - 2, optic - 1, -11, 5, height, eye + 2)
		for j = 0, 2 do
			box("Burst", "lamp", optic - 3, optic - 2, -11, 3, eye - 2 - j * 2, eye - 1 - j * 2, true)
		end
		box("Shield", "coat", optic - 2, optic + depth + 2, 0, 18, eye + radius + 1, eye + radius + 3)
	elseif pump then
		sides("Shoulder", "coat", optic - 1, optic + 3, radius + 2, 2, bottom - 1, eye + 1)
		sides("Shoulder", "trim", optic - 1, optic + 3, radius + 3, 1, bottom - 1, eye - 1, true)
	elseif not pistol then
		sides("Screw", "edge", optic - 2, optic - 1, radius, 1, eye - 4, eye - 3, true)
		sides("Lip", "coat", optic - 2, optic - 1, radius, 2, eye + 2, eye + radius - 2, true)
		if not smg then
			for j = 0, 2 do
				box(
					"Stencil",
					"trim",
					optic - 2,
					optic - 1,
					2 + j * 1.6,
					1,
					eye + radius - 1,
					eye + radius + 1,
					true
				)
			end
		end
	end
	if not field and stock > 0 then
		-- The comb is close to the camera. Break up its large top plane with
		-- inset pads, an off-centre inspection channel and a witness line.
		local seat = if smg then 20 elseif sniper then 25 elseif bull then 24 else 23
		local station = if bull then -12 else rear - 3
		local length = if smg then 10 elseif bull then 12 else 16
		box("Inset", "carbon", station - length, station, 0, 10, seat, seat + 1)
		box("Welt", "edge", station - length, station, -5, 1, seat + 1, seat + 2)
		box("Runner", "steel", station - length, station, 4, 2, seat + 1, seat + 2)
		box("Latch", "trim", station - 3, station, -2, 4, seat + 1, seat + 2)
		for j = 1, 3 do
			box("Groove", "shadow", station - 3 - j * 2, station - 2 - j * 2, 0, 6, seat + 1, seat + 2)
		end
		sides("Catch", "steel", rear - 2, rear + 2, body, 1, 14, 20)
		sides("Safety", "trim", rear - 1, rear + 1, body + 1, 1, 15, 18)
	end
	-- A rear-facing segmented charge gauge fits under the sight.
	if not field then
		local f = if pistol then rear - 2 else optic - 3
		local y = if pistol then height - 4 else height
		box("Gauge", "void", f, f + 3, 0, 12, y - 1, y + 3)
		for i = 1, 5 do
			box("Cell" .. i, "light", f - 1, f, 2 * i - 6, 1.1, y + 0.25, y + 1.6)
		end
		box("Pilot", "lamp", rear - 2, rear - 1, -3, 2, 13, 15)
	end
	local rest = if pistol
		then V(-9, -1, 1)
		elseif smg then V(-10, 5, -28)
		elseif pump then V(-11, 7, -46)
		elseif bull then V(-11, 5, -39)
		elseif sniper then V(-11, 8, -56)
		else V(-11, 8, -44)
	for tag, pos in
		{
			Support = rest,
			MagGrip = V(-9, base + 3, -mag),
			Muzzle = V(0, 17, -muzzle - 1.2),
			Sight = V(0, eye, -optic),
		}
	do
		local pin = r.Instance.new("Attachment")
		pin.Name = tag
		pin.CFrame = CF(pos * unit)
		pin.Parent = model.PrimaryPart
	end
	local path = "assets/weapons/" .. model.Name .. ".rbxm"
	local data = r.serializeModel({ model })
	local check = r.deserializeModel(data)[1]
	assert(check.PrimaryPart == check.Grip and check.Grip.CFrame == CF())
	assert(check.Grip.Muzzle.CFrame.Z < 0 and check.Grip.Sight.CFrame.Y > 0)
	assert(check.Magazine and check.Barrel and check.Receiver)
	local n = #check:GetChildren()
	assert(n * 12 <= (if field then 4000 else 15000))
	for _, p in check:GetChildren() do
		assert(p:IsA("Part") and p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery)
		-- Check the sight axis through the entire optic, including its rear lip.
		-- Panels rotate about the bore. Cylinders have an axial or transverse orientation.
		local origin = check.Grip.Sight.CFrame.Position
		local point = p.CFrame:PointToObjectSpace(V(origin.X, origin.Y, p.CFrame.Z))
		local half = p.Size / 2
		assert(
			p.Name == "Glass"
				or math.abs(point.X) > half.X
				or math.abs(point.Y) > half.Y
				or math.abs(point.Z) > half.Z,
			p.Name
		)
	end
	fs.writeFile(path, data)
	print(check.Name, n, "parts")
end
for name, plan in plans do
	build(name, plan, false)
	build(name, plan, true)
end
