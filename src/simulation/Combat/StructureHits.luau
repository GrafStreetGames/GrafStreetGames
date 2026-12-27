--!strict
-- Server only. Bullets that ended on something breakable, noted by the simulation step and dealt with after it by
-- src/server/DestructionHits: nothing may be destroyed inside the simulation.
export type Hit = {
	attacker: Player,
	weapon: string,
	part: BasePart,
	position: Vector3,
	normal: Vector3,
	direction: Vector3,
}

local LIMIT = 600

local StructureHits = {}
local queue: { Hit } = {}

function StructureHits.queue(
	attacker: Player,
	weapon: string,
	part: BasePart,
	position: Vector3,
	normal: Vector3,
	direction: Vector3
)
	if #queue >= LIMIT or not (part:GetAttribute("Mat") or part:HasTag("BreakablePane")) then
		return
	end
	table.insert(queue, {
		attacker = attacker,
		weapon = weapon,
		part = part,
		position = position,
		normal = normal,
		direction = direction,
	})
end

function StructureHits.drain(): { Hit }
	local taken = queue
	queue = {}
	return taken
end

return StructureHits
