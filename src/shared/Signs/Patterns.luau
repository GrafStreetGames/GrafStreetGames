--!strict
-- How bright each stroke of a sign is at a moment. Pure: the same time gives every player the same picture.
local Config = require("../Config/Signs")

local WRAP = 100003 -- keeps the numbers inside sin() small

local Patterns = {}

local function hash(a: number, b: number): number
	return math.abs(math.sin(a * 78.233 + (b % WRAP) * 12.9898) * 43758.5453) % 1
end

-- 0 to 1 from a sign's id, so that no two signs run in step.
function Patterns.seed(id: string): number
	local sum = 7
	for index = 1, #id do
		sum = (sum * 31 + string.byte(id, index)) % 1000003
	end
	return sum / 1000003
end

local function dips(slot: number, seed: number): boolean
	local buzz = Config.buzz
	return hash(seed, slot // buzz.burstSlots) < buzz.burstShare and hash(seed + 1, slot) < buzz.dipShare
end

function Patterns.level(pattern: string, stroke: number, strokes: number, now: number, seed: number): number
	if pattern == "sequence" then
		local all = Config.sequence
		local lit = strokes * all.step + all.hold
		local cycle = lit + all.gap
		local t = (now + seed * cycle) % cycle
		return if t >= (stroke - 1) * all.step and t < lit then 1 else 0
	elseif pattern == "chase" then
		local period = math.max(strokes * Config.chase.step, Config.chase.minPeriod)
		local spot = 1 + ((now + seed * period) % period) // Config.chase.step
		return if spot == stroke then Config.chase.dim else 1
	elseif pattern == "buzz" then
		-- One bad stroke flickers, the rest stays calm.
		if stroke ~= 1 + math.floor(seed * strokes) % strokes then
			return 1
		end
		local slot = now // Config.buzz.slot
		local early = now - slot * Config.buzz.slot < Config.buzz.dip
		return if early and dips(slot, seed) then Config.buzz.dim else 1
	end
	return 1
end

function Patterns.page(pages: number, now: number, seed: number): number
	return 1 + (now // Config.page.hold + math.floor(seed * 97)) % pages
end

-- How often a dying sign may light up again, so that the last second stays under the limit.
function Patterns.relights(pattern: string, now: number, seed: number): number
	local recent = 0
	if pattern == "buzz" then
		local slot = now // Config.buzz.slot
		for index = slot - math.ceil(1 / Config.buzz.slot), slot do
			if now - index * Config.buzz.slot <= 1 + Config.buzz.dip and dips(index, seed) then
				recent += 1
			end
		end
	elseif pattern ~= "steady" then
		recent = 1
	end
	return math.max(0, Config.death.flashesPerSecond - 1 - recent)
end

-- Light level of a dying sign, or nil once it is dead. The last flicker it is allowed glows down to nothing.
function Patterns.dying(age: number, relights: number): number?
	local death = Config.death
	if age >= death.seconds then
		return nil
	end
	local level, lit = 0, 0
	for _, step in death.stutter do
		if age < step[1] then
			break
		end
		if step[2] <= 0 then
			if lit < relights then
				level = 0
			end
		elseif lit < relights then
			lit += 1
			level = step[2]
			if lit == relights or step == death.stutter[#death.stutter] then
				local left = math.max(0, (death.seconds - age) / (death.seconds - step[1]))
				level = step[2] * left * left
			end
		end
	end
	return level
end

return Patterns
