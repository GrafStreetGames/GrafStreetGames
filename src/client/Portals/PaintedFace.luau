--!strict
-- A ViewportFrame draws no SurfaceGuis, and the city's windows, shop walls, screens and signs are painted with them.
-- This draws what one shows into a picture, for a decal on the copy.
-- ponytail: a still of plain, upright boxes, their gradients and blocky letters. Whatever changes later stays as it was.

local AssetService = game:GetService("AssetService")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

-- The colour in the view of a colour in the scene. The second is how much the scene's light matters to it.
export type Shade = (color: Color3, lightInfluence: number) -> Color3

local PaintedFace = {}

local MAX_SIDE = 1024 -- the engine's limit
local GRADIENT_STEPS = 8

-- Letters are five squares wide and seven high, a row per number, from the top.
local LETTERS: { [string]: { number } } = {
	["0"] = { 14, 17, 19, 21, 25, 17, 14 },
	["1"] = { 4, 12, 4, 4, 4, 4, 14 },
	["2"] = { 14, 17, 1, 2, 4, 8, 31 },
	["3"] = { 31, 2, 4, 2, 1, 17, 14 },
	["4"] = { 2, 6, 10, 18, 31, 2, 2 },
	["5"] = { 31, 16, 30, 1, 1, 17, 14 },
	["6"] = { 6, 8, 16, 30, 17, 17, 14 },
	["7"] = { 31, 1, 2, 4, 8, 8, 8 },
	["8"] = { 14, 17, 17, 14, 17, 17, 14 },
	["9"] = { 14, 17, 17, 15, 1, 2, 12 },
	A = { 14, 17, 17, 31, 17, 17, 17 },
	B = { 30, 17, 17, 30, 17, 17, 30 },
	C = { 14, 17, 16, 16, 16, 17, 14 },
	D = { 30, 17, 17, 17, 17, 17, 30 },
	E = { 31, 16, 16, 30, 16, 16, 31 },
	F = { 31, 16, 16, 30, 16, 16, 16 },
	G = { 14, 17, 16, 23, 17, 17, 15 },
	H = { 17, 17, 17, 31, 17, 17, 17 },
	I = { 14, 4, 4, 4, 4, 4, 14 },
	J = { 7, 2, 2, 2, 2, 18, 12 },
	K = { 17, 18, 20, 24, 20, 18, 17 },
	L = { 16, 16, 16, 16, 16, 16, 31 },
	M = { 17, 27, 21, 21, 17, 17, 17 },
	N = { 17, 25, 21, 19, 17, 17, 17 },
	O = { 14, 17, 17, 17, 17, 17, 14 },
	P = { 30, 17, 17, 30, 16, 16, 16 },
	Q = { 14, 17, 17, 17, 21, 18, 13 },
	R = { 30, 17, 17, 30, 20, 18, 17 },
	S = { 15, 16, 16, 14, 1, 1, 30 },
	T = { 31, 4, 4, 4, 4, 4, 4 },
	U = { 17, 17, 17, 17, 17, 17, 14 },
	V = { 17, 17, 17, 17, 17, 10, 4 },
	W = { 17, 17, 17, 21, 21, 21, 10 },
	X = { 17, 17, 10, 4, 10, 17, 17 },
	Y = { 17, 17, 10, 4, 4, 4, 4 },
	Z = { 31, 1, 2, 4, 8, 16, 31 },
	["▲"] = { 0, 4, 4, 14, 14, 31, 31 },
	["▼"] = { 0, 31, 31, 14, 14, 4, 4 },
}

local function faceSize(part: BasePart, face: Enum.NormalId): Vector2
	local size = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return Vector2.new(size.X, size.Y)
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return Vector2.new(size.Z, size.Y)
	end
	return Vector2.new(size.X, size.Z)
end

-- `pixels` is how many a stud of it covers on the screen at the most, which is all the picture needs to hold.
-- nil when the device has no room left for pictures, or the experience does not allow them.
function PaintedFace.new(part: BasePart, gui: SurfaceGui, pixels: number, shade: Shade): Decal?
	local face = faceSize(part, gui.Face)
	local canvas = if gui.SizingMode == Enum.SurfaceGuiSizingMode.FixedSize
		then gui.CanvasSize
		else face * gui.PixelsPerStud
	local density = math.min(canvas.X / face.X * PortalView.PaintDetail, pixels)
	local width = math.clamp(math.ceil(face.X * density), 4, MAX_SIDE)
	local height = math.clamp(math.ceil(face.Y * density), 4, MAX_SIDE)
	local allowed, image = pcall(function(): EditableImage?
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not allowed or not image then
		return nil
	end
	local scale = Vector2.new(width, height) / canvas
	-- See-through in the wall's own colour, or edges would blend into black.
	image:DrawRectangle(Vector2.zero, image.Size, shade(part.Color, 1), 1, Enum.ImageCombineType.Overwrite)

	local function box(at: Vector2, size: Vector2, color: Color3, transparency: number)
		local x, y = math.round(at.X * scale.X), math.round(at.Y * scale.Y)
		local left, top = math.max(x, 0), math.max(y, 0)
		-- At least a pixel, or thin lines would go.
		local right = math.min(math.max(x + 1, math.round((at.X + size.X) * scale.X)), width)
		local bottom = math.min(math.max(y + 1, math.round((at.Y + size.Y) * scale.Y)), height)
		if transparency < 1 and right > left and bottom > top then
			image:DrawRectangle(
				Vector2.new(left, top),
				Vector2.new(right - left, bottom - top),
				shade(color, gui.LightInfluence),
				transparency,
				Enum.ImageCombineType.BlendSourceOver
			)
		end
	end

	local function letters(label: TextLabel, at: Vector2, size: Vector2)
		local text: { { number } } = {}
		local none: { number } = {}
		for _, code in utf8.codes(label.Text:upper()) do
			table.insert(text, LETTERS[utf8.char(code)] or none)
		end
		local high = math.min(if label.TextScaled then size.Y else label.TextSize, size.Y) * 0.72
		local square = math.min(high / 7, size.X / math.max(1, #text * 6 - 1))
		local from = at + (size - Vector2.new(#text * 6 - 1, 7) * square) / 2
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			from = Vector2.new(at.X, from.Y)
		end
		for index, rows in text do
			for row, bits in rows do
				local start = -1 -- of the run of squares being read
				for column = 0, 5 do
					local isOn = column < 5 and bit32.btest(bits, 2 ^ (4 - column))
					if isOn and start < 0 then
						start = column
					elseif not isOn and start >= 0 then
						local corner = Vector2.new((index - 1) * 6 + start, row - 1) * square
						local run = Vector2.new(column - start, 1) * square
						box(from + corner, run, label.TextColor3, label.TextTransparency)
						start = -1
					end
				end
			end
		end
	end

	local function draw(parent: Instance, from: Vector2, room: Vector2)
		for _, child in parent:GetChildren() do
			if not child:IsA("GuiObject") or not child.Visible then
				continue
			end
			local size = Vector2.new(
				child.Size.X.Scale * room.X + child.Size.X.Offset,
				child.Size.Y.Scale * room.Y + child.Size.Y.Offset
			)
			local at = from
				+ Vector2.new(
					child.Position.X.Scale * room.X + child.Position.X.Offset,
					child.Position.Y.Scale * room.Y + child.Position.Y.Offset
				)
				- child.AnchorPoint * size
			local color, clear = child.BackgroundColor3, child.BackgroundTransparency
			local gradient = child:FindFirstChildOfClass("UIGradient")
			if gradient and gradient.Enabled and clear < 1 then
				local strip = Vector2.new(size.X, size.Y / GRADIENT_STEPS)
				for step = 0, GRADIENT_STEPS - 1 do
					local share = (step + 0.5) / GRADIENT_STEPS
					local first, last =
						gradient.Color.Keypoints[1].Value,
						gradient.Color.Keypoints[#gradient.Color.Keypoints].Value
					local tint = first:Lerp(last, share)
					local fades = gradient.Transparency.Keypoints
					local fade = fades[1].Value + (fades[#fades].Value - fades[1].Value) * share
					box(
						at + Vector2.new(0, strip.Y * step),
						strip,
						Color3.new(color.R * tint.R, color.G * tint.G, color.B * tint.B),
						1 - (1 - clear) * (1 - fade)
					)
				end
			else
				box(at, size, color, clear)
			end
			if child:IsA("TextLabel") then
				letters(child, at, size)
			end
			draw(child, at, size)
		end
	end
	draw(gui, Vector2.zero, canvas)

	local decal = Instance.new("Decal")
	decal.Name = "PaintedFace"
	decal.Face = gui.Face
	decal.TextureContent = Content.fromObject(image)
	return decal
end

-- Gives the memory back at once.
function PaintedFace.destroy(copy: BasePart)
	for _, child in copy:GetChildren() do
		if child:IsA("Decal") and child.Name == "PaintedFace" then
			local image = child.TextureContent.Object :: EditableImage?
			child:Destroy()
			if image then
				image:Destroy()
			end
		end
	end
end

return PaintedFace
