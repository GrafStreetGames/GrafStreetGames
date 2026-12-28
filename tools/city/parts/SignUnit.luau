--!strict
-- The one helper that makes a neon sign of the curved city's kits one electrical unit (src/shared/Signs/Names): break
-- any part of it and the whole sign goes dark, its light included. Two steps, because the bake moves, cuts and takes
-- off parts after a sign is drawn:
--   SignUnit.draw(k, kind, function() ... end)   marks every part drawn inside as one sign
--   SignUnit.finish(model)                       at the end of the bake: folders, tags, attributes
local r = require("@lune/roblox")

local Names = require("../../../src/shared/Signs/Names")

local SignUnit = {}

local KEY = "SignKey" -- only between draw and finish

-- Off unless a bake that calls finish turns it on: the old city's bake shares the headquarters kit.
SignUnit.on = false

local count = 0

function SignUnit.draw(k: any, kind: string, draw: () -> ())
	local part = k.part
	-- A sign drawn inside another belongs to the outer one.
	if not SignUnit.on or k.signing then
		draw()
		return
	end
	count += 1
	local key = `{kind}:{count}`
	k.signing = true
	k.part = function(...)
		local made = part(...)
		made:SetAttribute(KEY, key)
		return made
	end
	draw()
	k.part, k.signing = part, nil
end

-- Paint in the sign's colour (the plate between a letter's tubes): it goes dead with the tubes.
local PAINT = { ["letter fill"] = true }

local function one(id: string, kind: string, parts: { any })
	local circuit = r.Instance.new("Folder") :: any
	circuit.Name = id
	circuit.Parent = parts[1].Parent
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	local function glow(item: any, stroke: number)
		item:SetAttribute(Names.id, id)
		item:SetAttribute(Names.stroke, stroke)
		item:AddTag(Names.glowTag)
	end
	for _, part in parts do
		part.Parent = circuit
		local p = part.CFrame.Position
		for i, v in { p.X, p.Y, p.Z } do
			low[i], high[i] = math.min(low[i], v), math.max(high[i], v)
		end
		-- Bullets hit every part; players and portals pass what they passed before. It is no part of a wall's volume.
		part.CanQuery, part.CanTouch = true, false
		part:SetAttribute("Mat", "sign")
		part:SetAttribute("Detail", true)
		if part.Material == r.Enum.Material.Neon or PAINT[part.Name] then
			glow(part, 1)
		end
		for _, child in part:GetChildren() do
			if child:IsA("PointLight") or child:IsA("SpotLight") or child:IsA("SurfaceLight") then
				glow(child, 0)
			end
		end
	end
	circuit:SetAttribute(Names.id, id)
	circuit:SetAttribute(Names.kind, kind)
	circuit:SetAttribute(Names.pattern, "steady")
	circuit:SetAttribute(Names.strokes, 1)
	circuit:SetAttribute(
		Names.centre,
		r.Vector3.new((low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2)
	)
	circuit:SetAttribute(Names.parts, #parts)
	circuit:AddTag(Names.circuitTag)
end

-- Makes a circuit of every marked sign left in `model` and returns how many. Signs with no tube left stay plain.
function SignUnit.finish(model: any): number
	local signs: { [string]: { any } } = {}
	local order = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local key = part:GetAttribute(KEY)
			if key then
				part:SetAttribute(KEY, nil)
				if not signs[key] then
					signs[key] = {}
					table.insert(order, key)
				end
				table.insert(signs[key], part)
			end
		end
	end
	local made = 0
	local used: { [string]: number } = {}
	for _, key in order do
		local parts = signs[key]
		local lit = false
		for _, part in parts do
			lit = lit or part.Material == r.Enum.Material.Neon
		end
		if not lit then
			continue
		end
		local kind = key:match("^(.-):") :: string
		local p = parts[1].CFrame.Position
		local id = `{kind}:{math.round(p.X * 10)},{math.round(p.Y * 10)},{math.round(p.Z * 10)}`
		used[id] = (used[id] or 0) + 1
		if used[id] > 1 then
			id = `{id}:{used[id]}`
		end
		one(id, kind, parts)
		made += 1
	end
	return made
end

return SignUnit
