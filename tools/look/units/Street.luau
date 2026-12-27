--!strict
-- Everything at player height: paving, puddles, kerbs, shop fronts, lamps, props, the raised roads, the deck and the water tower.
-- Return true once this unit draws its own content: the blockout for it is then left out.
local Kit = require("../kit")
local ground = require("./StreetParts/Ground")
local props = require("./StreetParts/Props")
local roads = require("./StreetParts/Roads")
local shops = require("./StreetParts/Shops")
local unstick = require("./StreetParts/unstick")

local function build(kit: Kit.Kit): boolean
	ground(kit)
	roads(kit)
	shops(kit)
	props(kit)
	unstick(kit.boxes)
	return true
end

return build
