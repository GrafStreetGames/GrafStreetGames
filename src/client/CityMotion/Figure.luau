--!strict
-- One voxel civilian: smaller than a player, in soft colours, never a team colour. Eight kinds: long coat, shoulder
-- bag, umbrella, hat, backpack, dress, hood and shopping bags. Every part is named after the joint it turns with, which
-- ./Walkers reads: "thigh L", "shin R", "arm L", "fore R", "head", "torso".
-- Used by the bake (tools/city/units/Motion/Person) and by ./Crowd, so it takes CFrame and the config from the caller.

local COATS = {
	{ 176, 214, 190 },
	{ 242, 190, 160 },
	{ 240, 216, 138 },
	{ 232, 170, 178 },
	{ 168, 212, 226 },
	{ 190, 206, 148 },
	{ 238, 226, 198 },
	{ 226, 150, 124 },
}
local TROUSERS =
	{ { 92, 108, 132 }, { 138, 112, 92 }, { 88, 122, 112 }, { 118, 118, 126 }, { 164, 140, 112 } }
local SKIN = { { 236, 196, 160 }, { 196, 144, 108 }, { 138, 98, 72 } }
local HAIR = { { 70, 50, 40 }, { 172, 128, 82 }, { 44, 38, 40 }, { 192, 188, 182 }, { 156, 84, 56 } }
local SHOE = { 74, 66, 66 }
local ACCENT = { { 214, 112, 92 }, { 84, 150, 142 }, { 222, 168, 72 }, { 118, 144, 96 } }

export type Pose = {
	sit: boolean?, -- on a seat 2 studs high; `at` is the floor under the hips
	hold: boolean?, -- right forearm forward: a cup
}

local Figure = {}

-- Whether this one carries something in a raised right hand (the umbrella).
function Figure.carries(number: number): boolean
	return number % 8 + 1 == 3
end

-- `emit` gets every part: its joint, size, CFrame relative to the pose at the feet, and colour. Returns the scale used.
function Figure.build(
	CF: any,
	Config: any,
	number: number,
	pose: Pose?,
	emit: (string, number, number, number, any, { number }) -> ()
): number
	local p: Pose = pose or {}
	local kind = number % 8 + 1
	local size = 0.8 + (number * 7 % 5) * 0.022
	local coat = COATS[number * 3 % #COATS + 1]
	local legs = TROUSERS[number % #TROUSERS + 1]
	local skin = SKIN[number % #SKIN + 1]
	local hair = HAIR[number * 2 % #HAIR + 1]
	local accent = ACCENT[number % #ACCENT + 1]
	local J = Config.joints
	-- Seated people are baked seated: hips on the seat, thighs forward, shins down.
	local Sit = Config.sit
	local drop = if p.sit then J.hip * size - Sit.seat else 0

	local function turn(y: number, z: number, degrees: number): any
		return CF.new(0, y * size, z * size)
			* CF.Angles(math.rad(degrees), 0, 0)
			* CF.new(0, -y * size, -z * size)
	end
	local function part(
		name: string,
		w: number,
		h: number,
		d: number,
		x: number,
		y: number,
		z: number,
		rgb: { number },
		joint: any?
	)
		local cf = CF.new(0, -drop, 0) * (joint or CF.new()) * CF.new(x * size, y * size, z * size)
		emit(name, w * size, h * size, d * size, cf, rgb)
	end

	local hipTurn = if p.sit then turn(J.hip, 0, Sit.thigh) else CF.new()
	local kneeTurn = if p.sit then hipTurn * turn(J.knee, 0, Sit.shin) else CF.new()
	local skirt = kind == 6
	for _, side in { -1, 1 } do
		local s = if side < 0 then " L" else " R"
		part("thigh" .. s, 0.56, 1.2, 0.62, side * 0.34, 1.75, 0, if skirt then skin else legs, hipTurn)
		part("shin" .. s, 0.5, 1.02, 0.54, side * 0.34, 0.72, 0, if skirt then skin else legs, kneeTurn)
		part("shin" .. s, 0.6, 0.34, 0.9, side * 0.34, 0.24, -0.11, SHOE, kneeTurn)
		local elbow = if side > 0 and (p.hold or kind == 3) then turn(J.elbow, 0, Config.hold) else CF.new()
		part("arm" .. s, 0.42, 0.95, 0.5, side * 1.01, 3.58, 0, coat)
		part("fore" .. s, 0.36, 0.82, 0.44, side * 1.01, 2.72, 0, coat, elbow)
		part("fore" .. s, 0.34, 0.34, 0.4, side * 1.01, 2.14, 0, skin, elbow)
	end
	part("torso", 1.34, 0.42, 0.78, 0, 2.42, 0, legs)
	part("torso", 1.54, 1.5, 0.88, 0, 3.36, 0, coat)
	if kind == 2 or kind == 5 then -- an open front shows a shirt
		part("torso", 0.34, 1.3, 0.1, 0, 3.3, -0.49, accent)
	elseif kind == 4 or kind == 8 then -- a belt
		part("torso", 1.6, 0.22, 0.94, 0, 2.74, 0, accent)
	end
	part("head", 0.36, 0.2, 0.36, 0, 4.18, 0, skin)
	part("head", 0.94, 0.92, 0.9, 0, 4.72, 0, skin)
	part("head", 0.52, 0.12, 0.06, 0, 4.8, -0.48, { 66, 52, 50 })
	part("head", 1.04, 0.34, 1.02, 0, 5.3, 0.03, hair)
	part("head", 1.04, 0.66, 0.24, 0, 4.82, 0.52, hair)
	if kind == 1 then -- long coat and scarf
		part("torso", 1.66, 1.05, 0.98, 0, 2.12, 0.06, coat)
		part("torso", 1.1, 0.3, 1, 0, 4.14, 0, accent)
	elseif kind == 2 then -- bag on a strap
		part("torso", 0.42, 0.9, 1.04, -0.86, 2.62, 0.04, accent)
		part("torso", 0.18, 1.6, 0.1, -0.5, 3.36, -0.5, SHOE)
	elseif kind == 3 then -- umbrella in the right hand
		part("torso", 0.14, 3.3, 0.14, 1.3, 4.6, -0.95, { 120, 120, 126 })
		part("torso", 2.8, 0.24, 2.8, 0.9, 6.3, -0.6, accent)
		part("torso", 1.9, 0.24, 1.9, 0.9, 6.52, -0.6, coat)
		part("torso", 0.9, 0.22, 0.9, 0.9, 6.73, -0.6, accent)
	elseif kind == 4 then -- brimmed hat
		part("head", 1.5, 0.14, 1.5, 0, 5.42, 0, accent)
		part("head", 0.92, 0.42, 0.92, 0, 5.68, 0, accent)
	elseif kind == 5 then -- backpack
		part("torso", 1.1, 1.2, 0.54, 0, 3.34, 0.72, accent)
		part("torso", 0.8, 0.36, 0.2, 0, 3.02, 1.06, SHOE)
	elseif kind == 6 then -- dress and long hair
		part("torso", 1.72, 0.9, 1.1, 0, 2.06, 0, coat)
		part("head", 1.12, 0.9, 0.34, 0, 4.2, 0.56, hair)
	elseif kind == 7 then -- hood
		part("head", 1.18, 0.3, 1.16, 0, 5.42, 0.04, coat)
		part("head", 1.18, 0.9, 0.3, 0, 4.86, 0.66, coat)
	else -- two shopping bags
		part("fore L", 0.34, 0.7, 0.8, -1.04, 1.6, 0, accent)
		part("fore R", 0.34, 0.6, 0.7, 1.04, 1.66, 0, COATS[number % #COATS + 1])
	end
	return size
end

return Figure
