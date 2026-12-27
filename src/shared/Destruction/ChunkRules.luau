--!strict
-- When a chunk may stop, how fast it may move, and where a buried player can go. Pure.
local ChunkRules = {}

export type Sample = {
	speed: number,
	spin: number,
	contact: boolean, -- something that is not moving is right below
	anyContact: boolean, -- anything is right below
	dropped: number, -- studs fallen since it was let go
	room: boolean, -- part of it still has space to drop into
	stillFor: number,
	age: number,
	kicks: number,
}
export type Limits = { maxSideSpeed: number, maxUpSpeed: number, maxFallSpeed: number, maxSpin: number }
export type BreakRules = {
	speed: number,
	fullSpeed: number,
	smallest: number,
	fineVolume: number,
	finePieces: number,
	coarseVolume: number,
	coarsePieces: number,
	fairPieces: number,
	largestPiece: number,
	maxMoving: number,
	maxTimes: number,
	againFall: number,
	againVolume: number,
}
export type Rules = {
	restSpeed: number,
	restSpin: number,
	restSeconds: number,
	minDrop: number,
	maxKicks: number,
	forceRestSeconds: number,
	forceRestSpeed: number,
	maxSideSpeed: number,
	maxUpSpeed: number,
	maxFallSpeed: number,
	maxSpin: number,
	maxMoving: number,
	perFall: number,
	minPerFall: number,
	giveUpSeconds: number,
	giveUpSpeed: number,
	hardSeconds: number,
}
export type PartRules = {
	partScaleFrom: number,
	partScaleTo: number,
	partReserve: number,
	reservePieces: number,
}

-- A chunk with nothing under it is never stopped, so nothing hangs in the air.
-- "place": it has moved far too long and is set down on whatever is below.
function ChunkRules.restState(s: Sample, rules: Rules): "moving" | "rest" | "kick" | "place"
	if s.age >= rules.hardSeconds then
		return "place"
	end
	if s.contact and s.age >= rules.forceRestSeconds and s.speed < rules.forceRestSpeed then
		return "rest"
	end
	-- Jammed between moving ones, or trembling in place.
	if s.anyContact and s.age >= rules.giveUpSeconds then
		if s.speed < rules.giveUpSpeed or s.age >= rules.giveUpSeconds * 2 then
			return "rest"
		end
	end
	if s.speed >= rules.restSpeed or s.spin >= rules.restSpin or s.stillFor < rules.restSeconds then
		return "moving"
	end
	if s.contact and (s.dropped >= rules.minDrop or not s.room or s.kicks >= rules.maxKicks) then
		return "rest"
	end
	-- Balanced on something: nudge it off.
	return if s.anyContact and s.kicks < rules.maxKicks then "kick" else "moving"
end

-- Returns vx, vy, vz, spin scale, and whether anything had to be limited.
function ChunkRules.clampVelocity(
	x: number,
	y: number,
	z: number,
	spin: number,
	rules: Limits
): (number, number, number, number, boolean)
	local side = math.sqrt(x * x + z * z)
	local share = if side > rules.maxSideSpeed then rules.maxSideSpeed / side else 1
	local up = math.clamp(y, -rules.maxFallSpeed, rules.maxUpSpeed)
	local turn = if spin > rules.maxSpin then rules.maxSpin / spin else 1
	return x * share, up, z * share, turn, share < 1 or up ~= y or turn < 1
end

-- The pieces a break may make as the parts run out: fewer the fuller it is, and only a few once nothing but the
-- reserve is left, so that a late collapse still breaks. The second result: parts are getting scarce, so cut along
-- coarse voxels. The third: only the reserve is left.
function ChunkRules.allowance(
	count: number,
	extra: number,
	max: number,
	rules: PartRules
): (number, boolean, boolean)
	local open = max - rules.partReserve
	local least = math.min(count, rules.reservePieces)
	if extra >= open then
		return least, true, true
	end
	local from = max * rules.partScaleFrom
	if extra <= from then
		return count, false, false
	end
	local t = (extra - from) / (open - from)
	return math.max(math.round(count * (1 - (1 - rules.partScaleTo) * t)), least), true, false
end

-- How many chunks a new fall may make when `moving` are already in the air.
function ChunkRules.budget(moving: number, rules: Rules): number
	return math.min(rules.perFall, math.max(rules.minPerFall, rules.maxMoving - moving))
end

-- The fewest pieces that leave none of them a great slab.
function ChunkRules.needed(volume: number, rules: BreakRules): number
	return math.clamp(math.ceil(volume / rules.largestPiece), 2, rules.finePieces)
end

-- How many pieces a landing chunk may break into; 0: it stays whole, -1: not now,
-- too much is moving. `times` is how often it broke before,
-- `fallen` the studs since then, `moving` the pieces already in motion, `others` how many
-- landed chunks are waiting for the same room, this one included.
function ChunkRules.pieces(
	volume: number,
	speed: number,
	times: number,
	fallen: number,
	fine: boolean,
	moving: number,
	others: number,
	rules: BreakRules
): number
	if speed < rules.speed or volume < rules.smallest or times >= rules.maxTimes then
		return 0
	end
	if times > 0 and (fallen < rules.againFall or volume < rules.againVolume) then
		return 0
	end
	local force = math.clamp((speed - rules.speed) / (rules.fullSpeed - rules.speed), 0, 1)
	local count = if fine
		then math.clamp(math.round(volume / rules.fineVolume * (0.5 + 0.5 * force)), 3, rules.finePieces)
		else math.clamp(math.round(volume / rules.coarseVolume), 2, rules.coarsePieces)
	-- Enough pieces that none stays a great slab leaning over the heap; without room for those it waits.
	local needed = ChunkRules.needed(volume, rules)
	count = math.max(count, needed)
	local room = rules.maxMoving - moving
	if room < needed then
		return -1
	end
	-- Leave some of it to the others that landed with this one.
	local own = math.max(math.ceil(room / math.clamp(others, 1, 4)), rules.fairPieces)
	return math.min(count, room, math.max(own, needed))
end

-- When a chunk that is ready at `now` falls. `first` is when the lowest storey was ready: that one never waits.
function ChunkRules.releaseAt(now: number, first: number, storeysUp: number, delay: number): number
	return math.max(now, first + storeysUp * delay)
end

-- Which waiting chunks may be let go now (indices into `releaseAt`), earliest first, up to the moving cap.
function ChunkRules.due(releaseAt: { number }, now: number, moving: number, maxMoving: number): { number }
	local ready = {}
	for i, at in releaseAt do
		if now >= at then
			table.insert(ready, i)
		end
	end
	table.sort(ready, function(a: number, b: number)
		return if releaseAt[a] == releaseAt[b] then a < b else releaseAt[a] < releaseAt[b]
	end)
	while #ready > math.max(maxMoving - moving, 0) do
		table.remove(ready)
	end
	return ready
end

-- The nearest free offset from where a player is stuck: rings outwards, each also tried higher up.
function ChunkRules.escape(
	range: number,
	free: (number, number, number) -> boolean
): (number?, number?, number?)
	local best: { number }? = nil
	local nearest = math.huge
	local offsets = {}
	for _, up in { 0, 2, 4, 6, 8, 10 } do
		table.insert(offsets, { 0, up, 0 })
		for radius = 2, range, 2 do
			for i = 0, 7 do
				local angle = i * math.pi / 4
				table.insert(offsets, { math.cos(angle) * radius, up, math.sin(angle) * radius })
			end
		end
	end
	for _, o in offsets do
		local distance = o[1] * o[1] + o[2] * o[2] + o[3] * o[3]
		if distance < nearest and distance <= range * range + 0.01 and free(o[1], o[2], o[3]) then
			best, nearest = o, distance
		end
	end
	if not best then
		return nil, nil, nil
	end
	return best[1], best[2], best[3]
end

return ChunkRules
