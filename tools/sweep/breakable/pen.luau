--!strict
-- One breakable structure and the put function of each of its pieces. Format: docs/ARCHITECTURE.md (destruction).
local r = require("@lune/roblox")

local Wall = require("../street/Wall")

local CF = r.CFrame

local Pen = {}

local LOW = 28
local STAGE = 1

export type Put = (
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	tone: Wall.Colour,
	mat: string,
	detail: boolean?
) -> any

function Pen.tone(rgb: { number }, material: string, clear: number?): Wall.Colour
	return { rgb = rgb, material = material, shine = 0, clear = clear }
end

function Pen.half(n: number): number
	return math.round(n * 2) / 2
end

function Pen.structure(k: any, id: string, frame: any)
	local model = k.I.new("Model")
	model.Name = "break " .. (id:gsub("/", "."))
	model:AddTag("MapStructure")
	model:SetAttribute("StructureId", id)
	model:SetAttribute("Origin", frame * CF.new(0, LOW, 0))
	model:SetAttribute("Kind", "building")
	model:SetAttribute("ContactSupport", true)
	model:SetAttribute("CutUnit", 2)
	model:SetAttribute("Stage", STAGE)
	model.Parent = k.unit

	return function(pieceId: string, role: string, storey: number, restsOn: string?): (Put, any)
		local piece = k.I.new("Model")
		piece.Name = pieceId
		piece:SetAttribute("PieceId", pieceId)
		piece:SetAttribute("Role", role)
		piece:SetAttribute("Storey", storey)
		if restsOn then
			assert(#restsOn <= 50, "RestsOn is too long")
			piece:SetAttribute("RestsOn", restsOn)
		end
		piece.Parent = model
		local function put(name, x0, y0, z0, x1, y1, z1, look, mat, detail)
			if not detail then
				for _, v in { x0, y0, z0, x1, y1, z1 } do
					assert(v == Pen.half(v), `{id}/{pieceId} {name}: {v} is off the half stud grid`)
				end
			end
			local size = { math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0) }
			local at = frame * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
			local clear = look.clear or 0
			local part = k.part("breakable", name, size, at, look.rgb, {
				material = look.material,
				clear = clear,
				solid = clear < 1 and not (detail and look.material == "Neon"),
				shadow = clear == 0 and look.material ~= "Neon",
			})
			part.Parent = piece
			part:SetAttribute("Mat", mat)
			if detail then
				part:SetAttribute("Detail", true)
			end
			return part
		end
		return put, piece
	end
end

return Pen
