-- Tests the five rules of `lune run clip-check` and their exceptions on made-up cases. It does not look at the city.
-- Usage: lune run test-clip
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Clip = require("../tools/city/check/Clip")
local Shuttles = require("../src/shared/Config/Shuttles")
local Timetable = require("../src/shared/ShuttleTimetable")

local failures, checks = 0, 0
local function check(ok: boolean, name: string)
	checks += 1
	if not ok then
		failures += 1
		print(`FAIL: {name}`)
	end
end

type Extra = {
	look: string?,
	name: string?,
	unit: string?,
	owner: any?,
	clear: number?,
	solid: boolean?,
	round: boolean?,
	wedge: boolean?,
}
local function box(at: { number }, size: { number }, extra: Extra?): Clip.P
	local made: any = if extra then table.clone(extra) else {}
	made.at, made.size = at, size
	return Clip.make(made)
end

-------------------------------------------------------------------------------------------------------------- flicker
local function flicker(...: Clip.P): number
	return #Clip.flicker({ ... })
end
local floor = box({ 0, 0, 0 }, { 4, 1, 4 }, { look = "a" })
check(flicker(floor, box({ 2, 0, 0 }, { 4, 1, 4 }, { look = "b" })) > 0, "two looks sharing a top flicker")
check(flicker(floor, box({ 2, 0, 0 }, { 4, 1, 4 }, { look = "a" })) == 0, "the same look does not flicker")
check(
	flicker(floor, box({ 2, 0.05, 0.05 }, { 4, 1, 4 }, { look = "b" })) == 0,
	"planes 0.05 apart do not flicker"
)
check(flicker(floor, box({ 4, 0, 0 }, { 4, 1, 4 }, { look = "b" })) == 0, "parts edge to edge do not flicker")
check(
	flicker(floor, box({ 2, 0, 0 }, { 4, 1, 4 }, { look = "b", owner = {} })) == 0,
	"a moving part is not compared with a still one"
)
check(
	flicker(floor, box({ 2, 0, 0 }, { 4, 1, 4 }, { look = "b", round = true })) == 0,
	"round parts are skipped"
)
-- Two small slabs sharing top and bottom, inside one solid block: nothing of them is seen.
check(
	flicker(
		box({ 0, 0, 0 }, { 2, 1, 2 }, { look = "a" }),
		box({ 1, 0, 0 }, { 2, 1, 2 }, { look = "b" }),
		box({ 0, 0, 0 }, { 10, 10, 10 }, { look = "c" })
	) == 0,
	"a shared patch buried in a solid does not count"
)

---------------------------------------------------------------------------------------------------------------- stuck
local wall = box({ 0, 0, 0 }, { 2, 6, 6 }, { look = "wall", name = "wall" })
local function stuck(...: Clip.P): number
	return #Clip.stuck({ ... })
end
local function crate(x: number): Clip.P
	return box({ x, 0, 0 }, { 2, 2, 2 }, { look = "wood", name = "crate" })
end
check(stuck(wall, crate(1)) == 1, "a crate half in a wall is stuck")
check(stuck(wall, crate(2.05)) == 0, "a crate beside a wall is free")
check(
	stuck(wall, box({ 1, 0, 0 }, { 2, 2, 2 }, { look = "wood", name = "beam end" })) == 0,
	"structure may run into structure"
)
check(stuck(box({ 0, 0, 0 }, { 2, 6, 6 }, { look = "g", name = "leaves" }), crate(1)) == 0, "leaves are soft")
check(
	stuck(
		box({ 0, 0, 0 }, { 1, 1, 1 }, { look = "coat", name = "torso" }),
		box({ 0.4, 0, 0 }, { 1, 1, 1 }, { look = "skin", name = "arm L" })
	) == 0,
	"the parts of a person may overlap"
)
-- A door "head" is its lintel, built into the piers beside it.
check(
	stuck(wall, box({ 1, 0, 0 }, { 2, 1, 2 }, { look = "steel", name = "head" })) == 0,
	"a lintel is structure"
)

------------------------------------------------------------------------------------------------------------- floating
local ground = box({ 0, 0, 0 }, { 40, 1, 40 }, { name = "ground" })
local function floating(...: Clip.P): number
	-- A group of three or more parts stands for the city's structure.
	return #Clip.floating({ ground, box({ 0, -1, 0 }, { 2, 1, 2 }), box({ 0, -2, 0 }, { 2, 1, 2 }), ... }, 3)
end
check(floating(box({ 0, 3, 0 }, { 1, 1, 1 })) == 1, "a part in the air floats")
check(floating(box({ 0, 1.1, 0 }, { 1, 1, 1 })) == 0, "a part 0.1 above the ground counts as resting")
check(floating(box({ 0, 1.4, 0 }, { 1, 1, 1 })) == 1, "a part 0.4 above the ground floats")
check(floating(box({ 0, 9, 0 }, { 1, 1, 1 }, { name = "bird" })) == 0, "a bird may float")
check(
	floating(box({ 0, 9, 0 }, { 1, 1, 1 }, { owner = {} })) == 0,
	"moving parts are left to the moving rule"
)

----------------------------------------------------------------------------------------------------------------- gaps
local function gaps(...: Clip.P): number
	return #Clip.gaps({ ... }, 0)
end
local left = box({ -5, -0.5, 0 }, { 10, 1, 10 })
check(gaps(left, box({ 6, -0.5, 0 }, { 10, 1, 10 })) > 0, "a slot of 1 stud between decks is a gap")
check(gaps(left, box({ 5, -0.5, 0 }, { 10, 1, 10 })) == 0, "decks that meet have no gap")
check(gaps(left, box({ 10, -0.5, 0 }, { 10, 1, 10 })) == 0, "a street 5 wide is not a slot")
check(
	gaps(left, box({ 6, -0.5, 0 }, { 10, 1, 10 }), box({ 0.5, -1.5, 0 }, { 1, 1, 10 })) == 0,
	"a slot with a floor just under it is closed"
)

-- One tooth of a saw-tooth edge: a hole half a stud square. Teeth lie apart, so each must count alone.
local tooth = {
	box({ 5, -0.5, -2.5 }, { 10, 1, 5 }),
	box({ 5, -0.5, 2.75 }, { 10, 1, 4.5 }),
	box({ 5.25, -0.5, 0.25 }, { 9.5, 1, 0.5 }),
}
check(gaps(left, table.unpack(tooth)) == 1, "a single notch half a stud square is a gap")

--------------------------------------------------------------------------------------------------------------- moving
local post = box({ 0, 3, 0 }, { 1, 6, 1 }, { name = "post", look = "p" })
local function walker(z: number): Clip.Group
	return {
		root = "test/walker",
		attributes = {
			Kind = "walker",
			A = roblox.Vector3.new(-6, 0, z),
			B = roblox.Vector3.new(6, 0, z),
			Width = 0,
		},
		pivot = nil,
		parts = {},
	}
end
check(#Clip.moving({ post }, { walker(0) }) > 0, "a walker's lane through a post is found")
check(#Clip.moving({ post }, { walker(3) }) == 0, "a walker's lane beside a post is clear")

local function arm(reach: number): Clip.Group
	return {
		root = "test/arm",
		attributes = { Kind = "motion", Motion = "spin" },
		pivot = roblox.CFrame.new(0, 3, 0),
		parts = { box({ reach / 2, 3, 0 }, { reach, 0.4, 0.4 }, { look = "m", owner = {} }) },
	}
end
local side = box({ 0, 3, 4 }, { 1, 1, 1 }, { look = "p" })
check(#Clip.moving({ side }, { arm(6) }) > 0, "a spinning arm that reaches a post is found")
check(#Clip.moving({ side }, { arm(2) }) == 0, "a short spinning arm clears the post")
local _, unknown = Clip.moving({}, {
	{ root = "test/odd", attributes = { Motion = "teleport" }, pivot = roblox.CFrame.new(), parts = {} },
})
check(#unknown == 1, "an unknown motion is reported as unchecked")

local ride, entry = next(Shuttles.fleet)
local start = Timetable.pose(Shuttles.routes[(entry :: any).route] :: any, (entry :: any).mirror, 0)
local function shuttle(y: number): number
	local deck = box({ start.x, y, start.z }, { 4, 1, 4 }, { owner = {} })
	local block = box({ start.x, 500, start.z }, { 2, 2, 2 }, { look = "p" })
	local group = {
		root = "test/shuttle",
		attributes = { Kind = "shuttle", Shuttle = ride },
		pivot = nil,
		parts = { deck },
	}
	return #Clip.moving({ block }, { group })
end
check(shuttle(500) > 0, "a shuttle that flies through a block is found")
check(shuttle(520) == 0, "a shuttle that passes above a block is clear")

if failures > 0 then
	print(`{failures} of {checks} clip checks failed`)
	process.exit(1)
end
print(`All {checks} clip checks passed.`)
