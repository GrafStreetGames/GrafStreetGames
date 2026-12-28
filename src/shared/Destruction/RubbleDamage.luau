--!strict
-- How much a falling piece of building hurts a player. Pure: the server calls it and applies the result.
-- Damage is a share of full health, 0 to 1, where 1 kills. Size and fall must both be large to kill.
local RubbleDamage = {}

export type State = "falling" | "landing" | "pushed" | "resting"
export type Rules = {
	minVolume: number,
	lethalVolume: number,
	minFall: number,
	lethalFall: number,
	minSpeed: number,
	fullSpeed: number,
	fallingSpeed: number,
	landingShare: number,
	landingSeconds: number,
	killShare: number,
}
export type Impact = {
	volume: number,
	fallen: number, -- studs dropped in this fall
	speed: number, -- towards the player; see `approach`
	state: State,
}
-- Who brought a piece down: `who` as passed to `strike`, and the team they were in at that moment.
export type Cause = { who: any, team: any? }
export type Hit = { share: number, fallen: number }
-- One per chunk. A new descent after a landing or a rest is a new fall and may hit the same player again.
export type Fall = {
	state: State,
	volume: number,
	fallen: number,
	peak: number, -- fastest descent so far
	vx: number, -- velocity before the landing braked it
	vy: number,
	vz: number,
	landingFor: number,
	hit: { [any]: Hit }, -- who this fall already hurt, and how much
	-- Shared by the pieces of a broken chunk until they rest: whoever one of them hurt is safe from the others.
	family: { [any]: boolean }?,
	cause: Cause?, -- the latest player who set the piece moving; nil when nobody is known to have
}

local function ramp(value: number, low: number, high: number): number
	return math.clamp((value - low) / (high - low), 0, 1)
end

function RubbleDamage.damage(impact: Impact, rules: Rules): number
	if impact.state ~= "falling" and impact.state ~= "landing" then
		return 0
	end
	return ramp(impact.volume, rules.minVolume, rules.lethalVolume)
		* ramp(impact.fallen, rules.minFall, rules.lethalFall)
		* ramp(impact.speed, rules.minSpeed, rules.fullSpeed)
end

-- The piece's own speed towards the player. (dx, dy, dz) goes from the nearest point of the piece to the
-- player's centre. The player's speed is left out on purpose: running into rubble never hurts.
function RubbleDamage.approach(vx: number, vy: number, vz: number, dx: number, dy: number, dz: number): number
	local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
	if distance < 0.01 then
		return math.max(-vy, 0) -- already around the player: count it as coming from above
	end
	return math.max((vx * dx + vy * dy + vz * dz) / distance, 0)
end

function RubbleDamage.newFall(cause: Cause?): Fall
	return {
		state = "resting",
		volume = 0,
		fallen = 0,
		peak = 0,
		vx = 0,
		vy = 0,
		vz = 0,
		landingFor = 0,
		hit = {},
		cause = cause,
	}
end

-- Whether two changes were made by the same player (or both by nobody).
function RubbleDamage.sameCause(a: Cause?, b: Cause?): boolean
	return (if a then a.who else nil) == (if b then b.who else nil)
end

-- Rubble hurts enemies and whoever caused it, never the teammates of whoever caused it.
function RubbleDamage.mayHurt(cause: Cause?, who: any, team: any?): boolean
	if not cause or cause.who == who or cause.team == nil then
		return true
	end
	return cause.team ~= team
end

-- The piece came to rest.
function RubbleDamage.stop(fall: Fall)
	fall.state = "resting"
	fall.family = nil
end

-- Call every step while the piece moves, before anything splits or slows it.
function RubbleDamage.advance(
	fall: Fall,
	volume: number,
	vx: number,
	vy: number,
	vz: number,
	delta: number,
	rules: Rules
)
	local down = -vy
	if fall.state == "landing" then
		fall.landingFor += delta
		if fall.landingFor < rules.landingSeconds then
			return
		end
		fall.state = "pushed"
	elseif
		fall.state == "falling" and down < math.max(fall.peak * rules.landingShare, rules.fallingSpeed)
	then
		-- Volume and velocity stay as they were just before the landing.
		fall.state = "landing"
		fall.landingFor = 0
		return
	end
	if down < rules.fallingSpeed then
		fall.state = "pushed"
		return
	end
	if fall.state ~= "falling" then
		fall.state = "falling"
		fall.fallen = 0
		fall.peak = 0
		fall.hit = {}
	end
	fall.fallen += down * delta
	fall.peak = math.max(fall.peak, down)
	fall.volume = volume
	fall.vx, fall.vy, fall.vz = vx, vy, vz
end

-- For a part broken off `parent`: in the air it goes on with the same fall, and cannot hurt again whom the
-- parent already hurt. Off a landed or resting piece it starts from nothing. The cause always stays.
function RubbleDamage.fork(parent: Fall, volume: number): Fall
	if parent.state ~= "falling" then
		local fresh = RubbleDamage.newFall(parent.cause)
		fresh.family = parent.family
		return fresh
	end
	local fall = table.clone(parent)
	fall.hit = table.clone(parent.hit)
	fall.volume = volume
	return fall
end

-- For one of the pieces a chunk breaks into as it lands. They finish its landing together: with its size and
-- speed from before the break, and one hit per player between them. The same players stay safe from them until
-- they have come to rest. The cause stays.
function RubbleDamage.shard(parent: Fall): Fall
	if parent.state == "resting" or parent.state == "pushed" then
		return RubbleDamage.fork(parent, 0)
	end
	local family = parent.family or {}
	parent.family = family
	for who in parent.hit do
		family[who] = true
	end
	if parent.state == "falling" then
		parent.state = "landing"
		parent.landingFor = 0
	end
	return table.clone(parent) -- `hit` and `family` stay shared on purpose
end

-- The piece touches `who`. Returns the damage to apply now. Each fall counts as one hit per player, worth its
-- hardest contact: a tilted slab often brushes a player just before it lands on them, and only what is missing
-- is added then, or all of it if that kills. The height counts as it was at the first contact.
function RubbleDamage.strike(
	fall: Fall,
	who: any,
	dx: number,
	dy: number,
	dz: number,
	rules: Rules,
	team: any?
): number
	if not RubbleDamage.mayHurt(fall.cause, who, team) then
		return 0
	end
	local before = fall.hit[who]
	local family = fall.family
	if family and family[who] and not before then
		return 0
	end
	local fallen = if before then before.fallen else fall.fallen
	local done = if before then before.share else 0
	local share = RubbleDamage.damage({
		volume = fall.volume,
		fallen = fallen,
		speed = RubbleDamage.approach(fall.vx, fall.vy, fall.vz, dx, dy, dz),
		state = fall.state,
	}, rules)
	if share <= done then
		return 0
	end
	if family then
		family[who] = true
	end
	if share >= rules.killShare then
		fall.hit[who] = { share = 1, fallen = fallen }
		return 1
	end
	fall.hit[who] = { share = share, fallen = fallen }
	return share - done
end

-- Which pieces press on a player from above, given what each covers of the column over them: `low` and `high`,
-- lowest first. A piece whose bottom is within `gap` of the pile so far joins it, so a storey landing on the
-- slab that already lies on somebody crushes them too, while an air pocket over their head protects them.
function RubbleDamage.pressing(
	head: number,
	spans: { { low: number, high: number } },
	gap: number
): { number }
	local pile = {}
	local top = head
	for i, span in spans do
		if span.low > top + gap then
			break
		end
		top = math.max(top, span.high)
		table.insert(pile, i)
	end
	return pile
end

-- Whether the piece could still hurt `who`, `gap` studs below it. If so they are not pushed out of its way.
-- Pieces that cannot hurt them still push.
function RubbleDamage.threatens(fall: Fall, gap: number, rules: Rules, who: any?, team: any?): boolean
	if who ~= nil and not RubbleDamage.mayHurt(fall.cause, who, team) then
		return false
	end
	return RubbleDamage.damage({
		volume = fall.volume,
		fallen = fall.fallen + math.max(gap, 0),
		speed = rules.fullSpeed,
		state = fall.state,
	}, rules) > 0
end

return RubbleDamage
