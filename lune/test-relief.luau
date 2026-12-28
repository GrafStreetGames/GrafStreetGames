-- The wall relief rule on made-up cases.
local Relief = require("../tools/city/relief")
local r = require("@lune/roblox")
local V = r.Vector3

local model = r.Instance.new("Model") :: any
local function part(name: string, at: any, size: any, solid: boolean): any
	local p = r.Instance.new("Part") :: any
	p.Name, p.CFrame, p.Size, p.CanCollide = name, r.CFrame.new(at), size, solid
	p.Parent = model
	return p
end
part("floor", V.new(0, -1, 0), V.new(100, 2, 100), true)
-- A wall along x whose face at z = 0 looks toward +z.
part("wall", V.new(0, 10, -1), V.new(40, 20, 2), true)
part("rib", V.new(5, 6, 0.5), V.new(0.5, 12, 1), false)
part("flush paint", V.new(10, 6, 0.05), V.new(4, 4, 0.1), false)
part("high cornice", V.new(0, 19, 0.5), V.new(10, 1, 1), false)
part("free post", V.new(0, 6, 30), V.new(1, 4, 1), false)
part("long arm", V.new(-10, 6, 2.5), V.new(1, 1, 5), false)

local scan = Relief.scan(model)
assert(#scan.static == 1 and scan.static[1].part.Name == "rib", "only the rib is relief")
assert(math.abs(scan.static[1].out - 1) < 1e-3, "rib depth")
assert(#scan.deep == 1 and scan.deep[1].part.Name == "long arm", "deeper than relief is listed")
assert(#scan.open == 1 and scan.open[1].part.Name == "long arm", "where a run passes, that fails the bake")
assert(not scan.static[1].part:HasTag(Relief.tag), "an untagged rib is what map-check fails on")
Relief.apply(model)
assert(scan.static[1].part:HasTag(Relief.tag), "the bake tags it")
assert(scan.deep[1].part:HasTag(Relief.deepTag), "and marks what is deeper for the client to hide")
assert(#Relief.unmarked(Relief.scan(model)) == 0, "nothing left unmarked")

local marker = part("run marker", V.new(0, 7, 0), V.new(30, 12, 0.05), false)
marker.Transparency = 1
marker:AddTag("WallRun")
marker:SetAttribute("Front", V.new(0, 0, 1))
assert(#Relief.scan(model).marked == 1, "only the long arm is too deep for the marked face")
part("deep frame", V.new(3, 6, 0.6), V.new(1, 4, 1.2), false)
assert(#Relief.scan(model).marked == 2, "1.2 deep on a marked face fails")
part("lintel", V.new(30, 8, 0.1), V.new(12, 1, 1), false)
assert(#Relief.scan(model).open == 1, "a long piece level with the wall sticks out of nothing")
print("Wall relief rules passed")
