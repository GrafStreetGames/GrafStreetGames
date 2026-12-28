--!strict
-- A portal pad is one surface made of flat pieces side by side. Placement, the liquid sheet and the tools read it
-- here. Pure: no services, so Lune loads it too. See docs/MAP.md.
--
-- A piece is a thin part with attributes Width, Height, Front, Pad (the pad's name, unique under its parent) and
-- Piece (1, 2, 3... from left to right, seen from the front). All pieces of a pad share one parent.
--
-- A sheet frame has X to the right as seen from the front, Y up the pad and Z out of the wall.

export type Piece = {
	part: BasePart,
	index: number,
	frame: CFrame, -- sheet frame at the middle of the front face
	width: number,
	height: number,
	s: number, -- distance along the pad from its left end to this piece's left edge
}

-- A part to make for one piece: see `layout`.
export type Blank = {
	cframe: CFrame,
	size: Vector3,
	front: Vector3,
	width: number,
	height: number,
	index: number,
}

-- One flat stretch of a pad's shape, in the pad's own space (X right, Z out): from (x, z) at distance s.
export type Segment = { s: number, width: number, x: number, z: number, tx: number, tz: number }

export type Shape = {
	frame: CFrame, -- the pad's sheet frame: the middle of the box round its front line
	width: number, -- along the front line
	height: number,
	-- Half the box round the front line, across and out. Both are zero-centred on `frame`.
	halfX: number,
	halfZ: number,
	segments: { Segment },
	key: string, -- equal for pads of the same form
}

local PortalPad = {}

PortalPad.MinPiece = 14
PortalPad.MaxTurn = 10 -- degrees between neighbours

-- The sheet frame, width and height of one panel part.
function PortalPad.frameOf(part: BasePart): (CFrame, number, number)
	local front = part:GetAttribute("Front")
	local out: Vector3 = if typeof(front) == "Vector3" and front.Magnitude > 0.5
		then front.Unit
		else part.CFrame.LookVector
	-- A face that looks up or down (a shuttle's underside) takes its "up" from the part.
	local lean = if math.abs(out.Y) > 0.7 then part.CFrame.ZVector else Vector3.yAxis
	-- A slanted or flat ceiling made as a pad says which way is up its surface with its own UpVector.
	if part:GetAttribute("Pad") ~= nil then
		lean = part.CFrame.UpVector
	end
	local up = (lean - out * out:Dot(lean)).Unit
	local right = up:Cross(out)
	local function extent(axis: Vector3): number
		local at = part.CFrame:VectorToObjectSpace(axis)
		return math.abs(at.X) * part.Size.X + math.abs(at.Y) * part.Size.Y + math.abs(at.Z) * part.Size.Z
	end
	local width: number = (part:GetAttribute("Width") :: any) or extent(right)
	local height: number = (part:GetAttribute("Height") :: any) or extent(up)
	return CFrame.fromMatrix(part.Position + out * extent(out) / 2, right, up, out), width, height
end

-- The pieces of the pad that `part` belongs to, left to right. A part without a Pad is a pad of one.
function PortalPad.pieces(part: BasePart): { Piece }
	local name = part:GetAttribute("Pad")
	local parts = { part }
	local parent = part.Parent
	if name ~= nil and parent then
		parts = {}
		for _, other in parent:GetChildren() do
			if other:IsA("BasePart") and other:GetAttribute("Pad") == name then
				table.insert(parts, other :: BasePart)
			end
		end
		table.sort(parts, function(a: BasePart, b: BasePart)
			return (a:GetAttribute("Piece") :: number) < (b:GetAttribute("Piece") :: number)
		end)
	end
	local pieces, s = {}, 0
	for _, each in parts do
		local frame, width, height = PortalPad.frameOf(each)
		local index = (each:GetAttribute("Piece") :: number?) or 1
		table.insert(
			pieces,
			{ part = each, index = index, frame = frame, width = width, height = height, s = s }
		)
		s += width
	end
	return pieces
end

-- The pad's form in its own space: pieces joined end to end, bent about the pad's up.
function PortalPad.shape(pieces: { Piece }): Shape
	local first = pieces[1].frame
	local up = first.UpVector
	local out = Vector3.zero
	for _, piece in pieces do
		out += piece.frame.ZVector * piece.width
	end
	out = (out - up * up:Dot(out)).Unit
	local base = CFrame.fromMatrix(first * Vector3.new(-pieces[1].width / 2, 0, 0), up:Cross(out), up, out)

	local segments: { Segment } = {}
	local lowX: number, highX: number, lowZ: number, highZ: number = 0, 0, 0, 0
	local x: number, z: number, s: number = 0, 0, 0
	for _, piece in pieces do
		local right = base:VectorToObjectSpace(piece.frame.RightVector)
		local flat = math.sqrt(right.X * right.X + right.Z * right.Z)
		local tx, tz = right.X / flat, right.Z / flat
		table.insert(segments, { s = s, width = piece.width, x = x, z = z, tx = tx, tz = tz })
		x += tx * piece.width
		z += tz * piece.width
		s += piece.width
		if x < lowX then
			lowX = x
		elseif x > highX then
			highX = x
		end
		if z < lowZ then
			lowZ = z
		elseif z > highZ then
			highZ = z
		end
	end
	local midX, midZ = (lowX + highX) / 2, (lowZ + highZ) / 2
	local key = { `{math.round(s * 10)}x{math.round(pieces[1].height * 10)}` }
	for _, segment in segments do
		segment.x -= midX
		segment.z -= midZ
		if #segments > 1 then
			table.insert(
				key,
				`{math.round(segment.width * 10)}:{math.round(math.atan2(segment.tz, segment.tx) * 100)}`
			)
		end
	end
	return {
		frame = base * CFrame.new(midX, 0, midZ),
		width = s,
		height = pieces[1].height,
		halfX = (highX - lowX) / 2,
		halfZ = (highZ - lowZ) / 2,
		segments = segments,
		key = table.concat(key, " "),
	}
end

-- The point of the front line `s` studs from the left end, and the way out of the surface there: x, z, nx, nz, tx, tz.
-- At a joint the way out is halfway between the two pieces, stretched so that both faces stay met when pushed out.
function PortalPad.at(shape: Shape, s: number): (number, number, number, number, number, number)
	local segments = shape.segments
	local index = 1
	while index < #segments and s > segments[index + 1].s + 1e-4 do
		index += 1
	end
	local segment = segments[index]
	local along = s - segment.s
	local x, z = segment.x + segment.tx * along, segment.z + segment.tz * along
	-- Out of a sheet frame: right (tx, tz) turned a quarter about up.
	local nx, nz = -segment.tz, segment.tx
	local tx, tz = segment.tx, segment.tz
	local other: Segment? = nil
	if index < #segments and math.abs(s - segments[index + 1].s) <= 1e-4 then
		other = segments[index + 1]
	elseif index > 1 and along <= 1e-4 then
		other = segments[index - 1]
	end
	if other then
		local ox, oz = -other.tz, other.tx
		local scale = 1 / (1 + nx * ox + nz * oz)
		nx, nz = (nx + ox) * scale, (nz + oz) * scale
		local mx, mz = tx + other.tx, tz + other.tz
		local length = math.sqrt(mx * mx + mz * mz)
		tx, tz = mx / length, mz / length
	end
	return x, z, nx, nz, tx, tz
end

-- The nearest point of the pad to a point in the world: distance along it, height from its middle, and how far.
function PortalPad.nearest(pieces: { Piece }, point: Vector3): (number, number, number)
	local bestS, bestY, best = 0, 0, math.huge
	for _, piece in pieces do
		local at = piece.frame:PointToObjectSpace(point)
		local x = math.clamp(at.X, -piece.width / 2, piece.width / 2)
		local y = math.clamp(at.Y, -piece.height / 2, piece.height / 2)
		local distance = (at - Vector3.new(x, y, 0)).Magnitude
		if distance < best then
			bestS, bestY, best = piece.s + piece.width / 2 + x, y, distance
		end
	end
	return bestS, bestY, best
end

-- The parts of a pad whose front face follows `points`: the bottom corners at its ends and joints, from left to right
-- as seen from the front. `up` runs up the surface (straight up for a wall), `thick` goes back into the wall.
function PortalPad.layout(points: { Vector3 }, height: number, up: Vector3?, thick: number?): { Blank }
	local rise = (up or Vector3.yAxis).Unit
	local depth = thick or 0.15
	local blanks = {}
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		local width = (to - from).Magnitude
		local right = (to - from).Unit
		local front = right:Cross(rise).Unit
		local centre = (from + to) / 2 + rise * height / 2 - front * depth / 2
		table.insert(blanks, {
			cframe = CFrame.fromMatrix(centre, right, rise, front),
			size = Vector3.new(width, height, depth),
			front = front,
			width = width,
			height = height,
			index = index,
		})
	end
	return blanks
end

return PortalPad
