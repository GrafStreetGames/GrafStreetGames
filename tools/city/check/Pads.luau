-- Checks the form of every bent portal pad (parts that share a Pad attribute): pieces numbered left to right, wide
-- enough, turning little enough, and joined edge to edge. Used by map-check. See docs/MAP.md.
local MIN_PIECE, MAX_TURN = 14, 10
local GAP = 0.1

return function(model, fail: (any, string) -> ())
	local pads = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Pad") ~= nil then
			local byName = pads[p.Parent] or {}
			pads[p.Parent] = byName
			local name = p:GetAttribute("Pad")
			byName[name] = byName[name] or {}
			table.insert(byName[name], p)
		end
	end
	for _, byName in pads do
		for name, pieces in byName do
			table.sort(pieces, function(a, b)
				return (a:GetAttribute("Piece") or 0) < (b:GetAttribute("Piece") or 0)
			end)
			local previous
			for index, piece in pieces do
				local front, width = piece:GetAttribute("Front"), piece:GetAttribute("Width")
				local height = piece:GetAttribute("Height")
				if piece:GetAttribute("Piece") ~= index or not front or not width or not height then
					fail(
						piece,
						`pad {name}: pieces must be numbered 1, 2, 3 and have Front, Width and Height`
					)
					break
				end
				local up = piece.CFrame.UpVector
				local right = up:Cross(front)
				-- The two ends of the face's bottom edge.
				local face = piece.CFrame.Position
					+ front * (math.abs(front:Dot(piece.CFrame.LookVector)) * piece.Size.Z / 2)
					- up * height / 2
				local left, far = face - right * width / 2, face + right * width / 2
				if #pieces > 1 and width < MIN_PIECE - 0.01 then
					fail(piece, `pad {name}: a piece is {width} wide, less than {MIN_PIECE}`)
				end
				if previous then
					local turn = math.deg(math.acos(math.clamp(front:Dot(previous.front), -1, 1)))
					if turn > MAX_TURN + 0.1 then
						fail(piece, `pad {name}: turns {math.round(turn)} degrees, more than {MAX_TURN}`)
					end
					if (left - previous.far).Magnitude > GAP or math.abs(height - previous.height) > GAP then
						fail(piece, `pad {name}: does not meet the piece before it`)
					end
					if up:Dot(previous.up) < 0.999 then
						fail(piece, `pad {name}: pieces do not share one up direction`)
					end
				end
				previous = { front = front, far = far, up = up, height = height }
			end
		end
	end
end
