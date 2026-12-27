--!strict
-- The look without EditableMesh (switched off in the experience, or no memory left): the wall painted violet with soft
-- slanted bands drifting across. A wall with a portal on it shows only the paint, so nothing fights the portal's view.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.PortalSurface)

export type Plain = {
	gui: SurfaceGui,
	move: (time: number) -> (),
}

local Plain = {}

local function face(anchor: BasePart, front: Vector3): Enum.NormalId
	local best, most = Enum.NormalId.Front, -2
	for _, normal in Enum.NormalId:GetEnumItems() do
		local along = anchor.CFrame:VectorToWorldSpace(Vector3.fromNormalId(normal)):Dot(front)
		if along > most then
			best, most = normal, along
		end
	end
	return best
end

function Plain.new(anchor: BasePart, front: Vector3, phase: number, parent: Instance): Plain
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PortalSheetPlain"
	gui.Adornee = anchor
	gui.Face = face(anchor, front)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.LightInfluence = 0.2
	gui.Brightness = 1.2
	gui.Archivable = false

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.Parent = gui

	local deep, body, crest = Config.DEEP, Config.BODY, Config.CREST
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 24
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, deep),
		ColorSequenceKeypoint.new(0.18, body),
		ColorSequenceKeypoint.new(0.24, crest),
		ColorSequenceKeypoint.new(0.3, deep),
		ColorSequenceKeypoint.new(0.52, body),
		ColorSequenceKeypoint.new(0.68, deep),
		ColorSequenceKeypoint.new(0.76, crest:Lerp(body, 0.4)),
		ColorSequenceKeypoint.new(0.82, deep),
		ColorSequenceKeypoint.new(1, body),
	})
	gradient.Parent = frame
	gui.Parent = parent

	return {
		gui = gui,
		move = function(time)
			gradient.Offset = Vector2.new(0.22 * math.sin(time * 0.45 + phase), 0)
		end,
	}
end

return Plain
