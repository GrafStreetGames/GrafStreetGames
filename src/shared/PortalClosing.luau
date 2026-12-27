--!strict
-- When a dead or departed player's portals close: plain functions, so `lune run test` runs them.
local PortalClosing = {}

-- `openings` are the pair's two places, `insides` the openings that living bodies are partly in. A linked pair
-- stays open while someone is in one, so they arrive, but never longer than `hold` seconds.
function PortalClosing.mayClose(
	openings: { CFrame },
	insides: { CFrame },
	waited: number,
	hold: number
): boolean
	if #openings < 2 or waited >= hold then
		return true -- one portal alone leads nowhere
	end
	for _, inside in insides do
		if table.find(openings, inside) then
			return false
		end
	end
	return true
end

return PortalClosing
