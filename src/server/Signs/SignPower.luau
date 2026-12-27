--!strict
-- Power of the signs. A sign is one electrical unit: the first broken part kills all of it until the next round. The state lives in attributes of the sign's folder, so everybody gets it,
-- late joiners included; the show is made by src/client/Signs.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Names = require(ReplicatedStorage.Shared.Signs.Names)

local SignPower = {}

-- The one call for destruction and weapons: this part was broken at this position by this player.
-- Call it BEFORE the part is destroyed, replaced or let go from its building. Parts that belong to no sign are
-- ignored. Returns true if this killed a sign.
function SignPower.PartBroken(part: Instance, position: Vector3, player: Player?): boolean
	local circuit: Instance? = part
	while circuit and not CollectionService:HasTag(circuit, Names.circuitTag) do
		circuit = circuit.Parent
	end
	if not circuit or circuit:GetAttribute(Names.deadSince) ~= nil then
		return false
	end
	circuit:SetAttribute(Names.deadAt, position)
	circuit:SetAttribute(Names.deadBy, if player then player.UserId else nil)
	circuit:SetAttribute(Names.deadSince, Workspace:GetServerTimeNow())
	return true
end

-- False once destruction has taken parts of it away.
local function whole(circuit: Instance): boolean
	local parts = 0
	for _, item in circuit:GetDescendants() do
		if item:IsA("BasePart") then
			parts += 1
		end
	end
	return parts >= ((circuit:GetAttribute(Names.parts) :: number?) or 0)
end

-- Every sign gets its power back, when a round starts. A sign that lost parts with its wall stays dark: its
-- building comes back from a copy that has the whole sign.
function SignPower.Reset()
	-- Copies that destruction keeps in ServerStorage carry the tag too, and are cleared with the rest.
	for _, circuit in CollectionService:GetTagged(Names.circuitTag) do
		if whole(circuit) then
			for _, name in { Names.deadSince, Names.deadAt, Names.deadBy } do
				circuit:SetAttribute(name, nil)
			end
		end
	end
end

return SignPower
