--!strict
-- Lifts of the curved city. The frame is the middle of the shaft's front at height 0; z goes into the shaft, which is
-- 11 x 11. `put` places a working lift, `stub` closed doors only. See docs/MAP_SWEEP.md.
local r = require("@lune/roblox")

local Config = require("../../../src/shared/Config/Lifts")
local Elevator = require("../../city/parts/Elevator")
local Frame = require("../frame")
local Kit = require("../../city/kit")

local V, CF = r.Vector3, r.CFrame

export type Stop = { y: number, name: string, doors: { string }, slim: boolean? }
export type Options = {
	name: string,
	stops: { Stop }, -- lowest first
	home: number?, -- the stop the car parks at; 1 if left out
	panel: number?, -- the side of the doors the call panels stand on: 1 (+x of the frame, the default) or -1
	accent: { number }?,
}

local FACES: { [string]: string } = { front = "o", back = "i" }
-- A car and its doorway are 9 tall; with sill and header two floors need this much between them.
local APART = 11

local Lift = {}

-- Takes away what a building kit put in the front of the shaft: the kit's own door wall, 2 deep, which the car would
-- otherwise drive through. The lift brings its own front and doors.
function Lift.clear(k: Kit.Kit, frame: any)
	local found = {}
	for _, item in k.unit:GetDescendants() do
		if item:IsA("BasePart") and item.Name == "wall" then
			local at = frame:PointToObjectSpace(item.CFrame.Position)
			if math.abs(at.X) < Config.hole and at.Z > 0 and at.Z < 2.5 then
				table.insert(found, item)
			end
		end
	end
	assert(#found > 0, "no core wall in front of this shaft")
	for _, item in found do
		item:Destroy()
	end
end

-- A working lift. Returns its model. The building leaves the shaft free: nothing is cut here.
function Lift.put(k: Kit.Kit, frame: any, o: Options): any
	assert(frame.UpVector.Y > 0.999, "a lift shaft stands upright")
	assert(#o.stops >= 2, "a lift needs two stops")
	local home = o.home or 1
	assert(o.stops[home], "no such home stop")
	local stops, doors, names, slim = {}, {}, {}, {}
	for index, stop in o.stops do
		assert(index == 1 or stop.y - o.stops[index - 1].y >= APART, `stops must be {APART} apart`)
		assert(not stop.name:find(",", 1, true), "no commas in a stop's name")
		assert(#stop.doors > 0, `stop {stop.name} has no door`)
		local faces = {}
		for _, door in stop.doors do
			table.insert(faces, (assert(FACES[door], `a door is "front" or "back", not {door}`)))
		end
		stops[index], doors[index], names[index], slim[index] = stop.y, faces, stop.name, stop.slim == true
	end

	-- The builder's x goes through the doors, "o" at +x: +x to the front (-z of the frame), +z to the frame's +x.
	local middle = frame * CF.new(0, 0, Config.hole)
	local at = CF.fromMatrix(
		middle.Position,
		-middle:VectorToWorldSpace(V.zAxis),
		V.yAxis,
		middle:VectorToWorldSpace(V.xAxis)
	)
	local base = stops[1] - 1
	local pen = Elevator.pen(k, at, o.accent or { 140, 205, 245 })
	local spec: Elevator.Spec = {
		name = o.name,
		stops = stops,
		doors = doors,
		home = home,
		mx = 0,
		cz = 0,
		side = 1,
		way = o.panel or 1,
		base = base,
		top = stops[#stops] + Config.height + 2,
		slim = slim,
		names = names,
	}
	local H = Config.hole
	pen.box("lift pit", -H, base, -H, H, base + 0.96, H, { 42, 44, 50 }, "Concrete")
	local model = Elevator.shaft(pen, spec)
	Elevator.car(pen, spec, model)
	return model
end

function Lift.stub(k: any, frame: any, stops: { number })
	local put = Frame.put(k, frame, "lifts_greybox")
	for _, y in stops do
		put("lift floor_greybox", -5.5, y - 2, 0, 5.5, y, 11, { 120, 120, 122 })
		put("lift door_greybox", -4, y, -0.2, -0.05, y + 9, 0.6, { 176, 184, 188 })
		put("lift door_greybox", 0.05, y, -0.2, 4, y + 9, 0.6, { 176, 184, 188 })
	end
end

return Lift
