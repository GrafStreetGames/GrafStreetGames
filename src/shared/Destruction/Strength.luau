--!strict
-- Strength classes: which one a part has, what it takes to break, and whether a storey may fall yet. Pure, and
-- it requires nothing, so the Lune tests load it directly. `rules` is Config/Strength.
local Strength = {}

export type Class = "weak" | "normal" | "reinforced" | "unbreakable"

local RANK: { [string]: number } = { weak = 1, normal = 2, reinforced = 3, unbreakable = 4 }
local SUPPORTS: { [string]: boolean } = { pier = true, core = true, ring = true }

function Strength.rank(class: string): number
	return RANK[class] or RANK.normal
end

-- A piece's class from its attributes. Without `Strength`, the role decides.
function Strength.classOf(strength: unknown, role: string, unbreakable: boolean): Class
	if unbreakable then
		return "unbreakable"
	end
	if type(strength) == "string" and RANK[strength] then
		return strength :: any
	end
	if role == "foundation" then
		return "unbreakable"
	end
	return if SUPPORTS[role] then "reinforced" else "normal"
end

-- May damage take this piece down? The ring girder is the frame that holds the supports above it, so it only
-- falls with its storey.
function Strength.targetable(role: string): boolean
	return role ~= "ring"
end

-- One part of a piece: glass and signs are weak wherever they sit, unless nothing can break them.
function Strength.partClass(piece: Class, mat: string): Class
	if piece ~= "unbreakable" and (mat == "glass" or mat == "sign") then
		return "weak"
	end
	return piece
end

function Strength.pool(rules: any, role: string, toughness: unknown): number
	if type(toughness) == "number" and toughness > 0 then
		return toughness
	end
	return if role == "slab" or role == "roof" then rules.floorPool else rules.pool
end

-- 0 whole, 1 chipped, 2 bare steel, 3 gone.
function Strength.stage(rules: any, left: number, full: number): number
	if left <= 0 then
		return 3
	elseif left / full <= rules.bare then
		return 2
	elseif left / full <= rules.chipped then
		return 1
	end
	return 0
end

-- May a storey of a structure of this kind fall now? "never": the match's quota is used up.
function Strength.fallAllowed(
	rules: any,
	kind: string,
	sinceRound: number,
	sinceFall: number?,
	falls: number
): "yes" | "wait" | "never"
	local limits = rules.limits
	if falls >= (limits.quota[kind] or limits.quota.building) then
		return "never"
	end
	if sinceRound < limits.notBefore or (sinceFall ~= nil and sinceFall < limits.between) then
		return "wait"
	end
	return "yes"
end

return Strength
