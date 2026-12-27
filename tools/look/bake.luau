--!strict
-- Turns collected kits into one model file. Parts are Locked and Anchored.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Kit = require("./kit")
local Types = require("./types")

local Instance, Vector3, Vector2, CFrame, Color3, UDim2, UDim, Enum =
	roblox.Instance,
	roblox.Vector3,
	roblox.Vector2,
	roblox.CFrame,
	roblox.Color3,
	roblox.UDim2,
	roblox.UDim,
	roblox.Enum

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STREAK = "rbxasset://textures/particles/sparkles_main.dds"
local RAIN = { 150, 165, 190 }

local PANEL_THICK = 0.2
local PIXELS_PER_STUD = 10
local MAX_CANVAS = 2000
local PANEL_VIEW_DISTANCE = 5000

local HAZE_SECONDS = 12
local RAIN_SPEED = 62
local RAIN_HEIGHT = 50

local FACES: { [string]: any } = {
	["+x"] = Enum.NormalId.Right,
	["-x"] = Enum.NormalId.Left,
	["+z"] = Enum.NormalId.Back,
	["-z"] = Enum.NormalId.Front,
	["+y"] = Enum.NormalId.Top,
	["-y"] = Enum.NormalId.Bottom,
}

local function rgb(colour: Types.Rgb): any
	return Color3.fromRGB(colour[1], colour[2], colour[3])
end

local function newPart(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number): any
	local part = Instance.new("Part") :: any
	part.Name = name
	part.Anchored = true
	part.Locked = true
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = CFrame.new(x + sx / 2, y + sy / 2, z + sz / 2)
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function ghost(part: any)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

local function bakeBox(box: Types.Box, flip: boolean): any
	local y = if flip then -(box.y + box.sy) else box.y
	local name = box.options.name or (if box.glow then "Glow" else "Solid")
	local part = newPart(name, box.x, y, box.z, box.sx, box.sy, box.sz)
	local turn = box.options.turn
	if turn then
		part.CFrame *= CFrame.Angles(0, turn.yaw, 0) * CFrame.Angles(
			if flip then -turn.pitch else turn.pitch,
			0,
			0
		)
	end
	part.Color = rgb(box.colour)
	if box.glow then
		part.Material = Enum.Material.Neon
		part.CastShadow = false
	elseif box.options.material then
		part.Material = (Enum.Material :: any)[box.options.material]
	end
	part.Transparency = box.options.transparency or 0
	part.Reflectance = box.options.reflectance or 0
	if box.options.shadow == false then
		part.CastShadow = false
	end
	if box.options.query == false then
		part.CanQuery = false
	end
	if box.options.detail or flip then
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end
	return part
end

local function bakePanel(panel: Types.Panel, flip: boolean): any
	local y = if flip then -(panel.y + panel.h) else panel.y
	local part
	if panel.face == "+z" then
		part = newPart("Panel", panel.x, y, panel.z, panel.w, panel.h, PANEL_THICK)
	elseif panel.face == "-z" then
		part = newPart("Panel", panel.x, y, panel.z - PANEL_THICK, panel.w, panel.h, PANEL_THICK)
	elseif panel.face == "+x" then
		part = newPart("Panel", panel.x, y, panel.z, PANEL_THICK, panel.h, panel.w)
	elseif panel.face == "-x" then
		part = newPart("Panel", panel.x - PANEL_THICK, y, panel.z, PANEL_THICK, panel.h, panel.w)
	else
		part = newPart("Panel", panel.x, y, panel.z, panel.w, PANEL_THICK, panel.h)
	end
	ghost(part)
	if panel.back then
		part.Color = rgb(panel.back)
	else
		part.Transparency = 1
	end

	local gui = Instance.new("SurfaceGui") :: any
	gui.Name = "Lights"
	gui.Face = FACES[panel.face]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.min(panel.pixels or PIXELS_PER_STUD, MAX_CANVAS / math.max(panel.w, panel.h))
	gui.LightInfluence = 0
	gui.Brightness = panel.bright
	gui.MaxDistance = PANEL_VIEW_DISTANCE
	gui.ResetOnSpawn = false
	gui.Parent = part
	for _, pane in panel.panes do
		local v = if flip then panel.h - pane.v - pane.h else pane.v
		local frame = Instance.new("Frame") :: any
		frame.Name = "Pane"
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = rgb(pane.colour)
		frame.BackgroundTransparency = pane.alpha or 0
		if panel.face == "+y" then
			-- On a top face the canvas runs north (x) and east (y).
			frame.Position = UDim2.fromScale(v / panel.h, pane.u / panel.w)
			frame.Size = UDim2.fromScale(pane.h / panel.h, pane.w / panel.w)
		else
			frame.Position = UDim2.fromScale(pane.u / panel.w, 1 - (v + pane.h) / panel.h)
			frame.Size = UDim2.fromScale(pane.w / panel.w, pane.h / panel.h)
		end
		if pane.ring then
			frame.BackgroundTransparency = 1
			local corner = Instance.new("UICorner") :: any
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
			local stroke = Instance.new("UIStroke") :: any
			stroke.Color = rgb(pane.colour)
			stroke.Transparency = pane.alpha or 0
			stroke.Thickness = 1
			stroke.Parent = frame
		end
		frame.Parent = gui
	end
	return part
end

local function bakeLight(light: Types.Light): any
	local holder = newPart("Light", light.x - 0.1, light.y - 0.1, light.z - 0.1, 0.2, 0.2, 0.2)
	ghost(holder)
	holder.Transparency = 1
	local item = Instance.new(if light.angle then "SpotLight" else "PointLight") :: any
	if light.angle then
		item.Angle = light.angle
		item.Face = FACES[light.face or "-y"]
	end
	item.Color = rgb(light.colour)
	item.Range = light.range
	item.Brightness = light.brightness
	item.Shadows = light.shadows
	item.Parent = holder
	return holder
end

local function fade(alpha: number): any
	local Keypoint = roblox.NumberSequenceKeypoint
	return roblox.NumberSequence.new({
		Keypoint.new(0, 1),
		Keypoint.new(0.3, alpha),
		Keypoint.new(0.7, alpha),
		Keypoint.new(1, 1),
	})
end

local function newEmitter(): any
	local emitter = Instance.new("ParticleEmitter") :: any
	emitter.LightInfluence = 0
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	return emitter
end

local function bakeHaze(haze: Types.Haze): any
	local part = newPart("Haze", haze.x, haze.y, haze.z, haze.sx, haze.sy, haze.sz)
	ghost(part)
	part.Transparency = 1
	local emitter = newEmitter()
	emitter.Texture = SMOKE
	emitter.Rate = haze.count / HAZE_SECONDS
	emitter.Lifetime = roblox.NumberRange.new(HAZE_SECONDS - 2, HAZE_SECONDS + 2)
	emitter.Speed = roblox.NumberRange.new(0.3, 1)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = roblox.NumberRange.new(0, 360)
	emitter.RotSpeed = roblox.NumberRange.new(-4, 4)
	emitter.Size = roblox.NumberSequence.new(haze.puff)
	emitter.Color = roblox.ColorSequence.new(rgb(haze.colour))
	emitter.LightEmission = 0.2
	emitter.Transparency = fade(haze.alpha)
	emitter.Parent = part
	return part
end

local function bakeRain(rain: Types.Rain): any
	local part = newPart("Rain", rain.x, rain.y, rain.z, rain.sx, 1, rain.sz)
	ghost(part)
	part.Transparency = 1
	local emitter = newEmitter()
	emitter.Texture = STREAK
	emitter.Rate = rain.rate
	emitter.Lifetime = roblox.NumberRange.new(RAIN_HEIGHT / RAIN_SPEED)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Speed = roblox.NumberRange.new(RAIN_SPEED)
	emitter.SpreadAngle = Vector2.new(0, 0)
	emitter.Acceleration = Vector3.new(4, 0, 0)
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Size = roblox.NumberSequence.new(0.35)
	emitter.Squash = roblox.NumberSequence.new(-2.6)
	emitter.Color = roblox.ColorSequence.new(rgb(RAIN))
	emitter.LightEmission = 0.3
	emitter.Transparency = roblox.NumberSequence.new(0.3)
	emitter.Parent = part
	return part
end

local function bakeCloud(cloud: Types.Cloud): any
	local part = newPart("Cloud", cloud.x, cloud.y, cloud.z, 1, 1, 1)
	ghost(part)
	part.Transparency = 1
	local gui = Instance.new("BillboardGui") :: any
	gui.Size = UDim2.fromScale(cloud.size, cloud.size * 0.7)
	gui.LightInfluence = 0
	gui.Brightness = cloud.bright
	gui.MaxDistance = PANEL_VIEW_DISTANCE
	gui.ResetOnSpawn = false
	local image = Instance.new("ImageLabel") :: any
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Rotation = cloud.turn
	image.Image = SMOKE
	image.ImageColor3 = rgb(cloud.colour)
	image.ImageTransparency = cloud.alpha
	image.Parent = gui
	gui.Parent = part
	return part
end

local BEAM_LAYERS = { 0.35, 0.48, 0.61, 0.74, 0.87, 1 } -- widths laid over each other, so the edge of the cone is soft

local function bakeBeam(beam: Types.Beam): any
	local from, to = beam.from, beam.to
	local part = newPart("Beam", from[1] - 0.5, from[2] - 0.5, from[3] - 0.5, 1, 1, 1)
	ghost(part)
	part.Transparency = 1
	local start = Instance.new("Attachment") :: any
	start.Name = "Start"
	start.Parent = part
	local stop = Instance.new("Attachment") :: any
	stop.Name = "Stop"
	stop.CFrame = CFrame.new(to[1] - from[1], to[2] - from[2], to[3] - from[3])
	stop.Parent = part
	local Keypoint = roblox.NumberSequenceKeypoint
	for _, share in BEAM_LAYERS do
		local item = Instance.new("Beam") :: any
		item.Attachment0 = start
		item.Attachment1 = stop
		item.FaceCamera = true
		item.Width0 = beam.w0 * share
		item.Width1 = beam.w1 * share
		item.Segments = 12
		item.Color = roblox.ColorSequence.new(rgb(beam.colour))
		item.LightEmission = 0.6
		item.LightInfluence = 0
		item.Transparency = roblox.NumberSequence.new({
			Keypoint.new(0, beam.alpha),
			Keypoint.new(0.5, beam.alpha + (1 - beam.alpha) * 0.35),
			Keypoint.new(1, 1),
		})
		item.Parent = part
	end
	return part
end

export type Count = { parts: number, panes: number, lights: number, shadows: number, emitters: number }

local function bake(kits: { Kit.Kit }, path: string): { [string]: Count }
	local root = Instance.new("Folder") :: any
	root.Name = "CityLook"
	local counts: { [string]: Count } = {}

	for _, kit in kits do
		local unit = Instance.new("Folder") :: any
		unit.Name = kit.name
		local folders: { [string]: any } = {}
		local count: Count = { parts = 0, panes = 0, lights = 0, shadows = 0, emitters = 0 }
		local function put(group: string, part: any)
			local folder = folders[group]
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = group
				folder.Parent = unit
				folders[group] = folder
			end
			part.Parent = folder
			count.parts += 1
		end

		for _, box in kit.boxes do
			put(box.group, bakeBox(box, false))
			if box.options.mirror then
				put("Mirror", bakeBox(box, true))
			end
		end
		for _, panel in kit.panels do
			put(panel.group, bakePanel(panel, false))
			count.panes += #panel.panes
			if panel.mirror then
				put("Mirror", bakePanel(panel, true))
				count.panes += #panel.panes
			end
		end
		for _, light in kit.lights do
			put(light.group, bakeLight(light))
			count.lights += 1
			count.shadows += if light.shadows then 1 else 0
		end
		for _, haze in kit.hazes do
			put(haze.group, bakeHaze(haze))
			count.emitters += 1
		end
		for _, rain in kit.rains do
			put(rain.group, bakeRain(rain))
			count.emitters += 1
		end
		for _, beam in kit.beams do
			put(beam.group, bakeBeam(beam))
		end
		for _, cloud in kit.clouds do
			put(cloud.group, bakeCloud(cloud))
		end
		counts[kit.name] = count
		unit.Parent = root
	end

	fs.writeFile(path, roblox.serializeModel({ root }))
	return counts
end

return bake
