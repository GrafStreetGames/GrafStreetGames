--!strict
-- All signs of the map on this client: animates the near ones within a fixed budget per frame and plays the
-- death of a sign when the server cuts its power. Pieces are found by tag, wherever they are: pieces that fell
-- off, streamed in late or came back with a rebuilt wall all follow the state of their sign.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glow = require("./Glow")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Signs"))
local Names = require(Shared:WaitForChild("Signs"):WaitForChild("Names"))
local Patterns = require(Shared:WaitForChild("Signs"):WaitForChild("Patterns"))

type Sign = {
	seed: number,
	circuit: Instance?, -- nil until its folder arrives
	pattern: string,
	strokes: number,
	centre: Vector3,
	glows: { [Instance]: Glow.Glow },
	byStroke: { [number]: { [Instance]: Glow.Glow } },
	paged: { [Instance]: Glow.Glow }, -- the screens that change their picture
	shown: { [number]: number }, -- light level of each stroke; full if nil
	page: number,
	near: boolean,
	dead: boolean,
	dying: number?, -- when its death show started, on this client's clock
	relights: number,
}

local MEAN_STEPS = 4 -- the light of a whole sign changes in quarters, so it is not written every frame

local signs: { [string]: Sign } = {}
local order: { Sign } = {}
local nearby: { Sign } = {} -- the only ones a frame animates
local shows: { Sign } = {}
local look, turn = 0, 0
local eyeNow = Vector3.zero

local Board = {}

local function signOf(id: string): Sign
	local known = signs[id]
	if known then
		return known
	end
	local sign: Sign = {
		seed = Patterns.seed(id),
		pattern = "steady",
		strokes = 1,
		centre = Vector3.zero,
		glows = {},
		byStroke = {},
		paged = {},
		shown = {},
		page = 1,
		near = false,
		dead = false,
		relights = 0,
	}
	signs[id] = sign
	table.insert(order, sign)
	return sign
end

local function setStroke(sign: Sign, stroke: number, level: number): number
	if (sign.shown[stroke] or 1) == level then
		return 0
	end
	sign.shown[stroke] = level
	local writes = 0
	for _, glow in sign.byStroke[stroke] or {} do
		writes += Glow.level(glow, level)
	end
	return writes
end

local function setAll(sign: Sign, level: number): number
	local writes = 0
	for stroke = 0, sign.strokes do
		writes += setStroke(sign, stroke, level)
	end
	return writes
end

local function endShow(sign: Sign)
	sign.dying = nil
	local index = table.find(shows, sign)
	if index then
		table.remove(shows, index)
	end
end

local function kill(sign: Sign)
	endShow(sign)
	sign.dead = true
	for _, glow in sign.glows do
		Glow.kill(glow)
	end
end

local function revive(sign: Sign)
	endShow(sign)
	sign.dead = false
	table.clear(sign.shown)
	for _, glow in sign.glows do
		Glow.restore(glow)
	end
end

-- Reads the server's word on this sign. Returns the place of the hit if its death should be played.
-- `now` is server time, `clock` this client's clock. `news` is false for a state that was there before us.
function Board.refresh(circuit: Instance, now: number, clock: number, calm: boolean, news: boolean): Vector3?
	local sign = signs[circuit:GetAttribute(Names.id) :: string]
	if not sign or sign.circuit ~= circuit then
		return nil
	end
	local since = circuit:GetAttribute(Names.deadSince) :: number?
	if not since then
		if sign.dead or sign.dying then
			revive(sign)
		end
		return nil
	end
	if sign.dead or sign.dying then
		return nil
	end
	local fresh = news and now - since < Config.death.fresh
	local near = (sign.centre - eyeNow).Magnitude < Config.death.distance
	if not (fresh and near) or #shows >= Config.death.shows then
		kill(sign)
		return nil
	end
	sign.dying = clock
	sign.relights = if calm then 0 else Patterns.relights(sign.pattern, now, sign.seed)
	table.insert(shows, sign)
	setAll(sign, 0)
	return (circuit:GetAttribute(Names.deadAt) :: Vector3?) or sign.centre
end

function Board.addCircuit(circuit: Instance, now: number, clock: number)
	local id = circuit:GetAttribute(Names.id)
	if type(id) ~= "string" then
		return
	end
	local sign = signOf(id)
	sign.circuit = circuit
	sign.pattern = (circuit:GetAttribute(Names.pattern) :: string?) or "steady"
	sign.strokes = (circuit:GetAttribute(Names.strokes) :: number?) or 1
	sign.centre = (circuit:GetAttribute(Names.centre) :: Vector3?) or Vector3.zero
	Board.refresh(circuit, now, clock, true, false)
end

-- Pieces that outlive their sign's folder have fallen off: no light may stay on them.
function Board.removeCircuit(circuit: Instance)
	for _, sign in order do
		if sign.circuit == circuit then
			sign.circuit = nil
			kill(sign)
		end
	end
end

function Board.addGlow(item: Instance)
	local id = item:GetAttribute(Names.id)
	if type(id) ~= "string" then
		return
	end
	local sign = signOf(id)
	if sign.glows[item] then
		return
	end
	local glow = Glow.new(item)
	sign.glows[item] = glow
	local stroke = sign.byStroke[glow.stroke] or {}
	stroke[item] = glow
	sign.byStroke[glow.stroke] = stroke
	if glow.pages > 1 then
		sign.paged[item] = glow
	end
	if sign.dead then
		Glow.kill(glow)
	else
		local level = sign.shown[glow.stroke] or 1
		if level < 1 then
			Glow.level(glow, level)
		end
		if glow.pages > 1 then
			Glow.show(glow, sign.page)
		end
	end
end

function Board.removeGlow(item: Instance)
	local sign = signs[(item:GetAttribute(Names.id) :: string?) or ""]
	local glow = sign and sign.glows[item]
	if glow then
		-- It may stream in again as the same instance: leave it as it was baked.
		Glow.restore(glow)
		sign.glows[item] = nil
		sign.paged[item] = nil
		sign.byStroke[glow.stroke][item] = nil
	end
end

local function animate(sign: Sign, now: number): number
	local writes, sum = 0, 0
	for stroke = 1, sign.strokes do
		local level = Patterns.level(sign.pattern, stroke, sign.strokes, now, sign.seed)
		sum += level
		writes += setStroke(sign, stroke, level)
	end
	local mean = math.ceil(sum / sign.strokes * MEAN_STEPS - 0.5) / MEAN_STEPS
	writes += setStroke(sign, 0, mean)
	local _, screen = next(sign.paged)
	if screen then
		local page = Patterns.page(screen.pages, now, sign.seed)
		if page ~= sign.page then
			sign.page = page
			for _, glow in sign.paged do
				writes += Glow.show(glow, page)
			end
		end
	end
	return writes
end

-- One frame. Returns the number of strokes it looked at and of properties it changed.
function Board.step(now: number, clock: number, eye: Vector3, calm: boolean): (number, number)
	eyeNow = eye
	local checks, writes = 0, 0
	for index = #shows, 1, -1 do
		local sign = shows[index]
		local level = Patterns.dying(clock - (sign.dying :: number), sign.relights)
		if level then
			writes += setAll(sign, level)
		else
			kill(sign)
		end
	end

	for _ = 1, math.min(Config.distanceChecks, #order) do
		look = look % #order + 1
		local sign = order[look]
		local far = (sign.centre - eye).Magnitude
		local limit = Config.near + (if sign.near then Config.nearSlack else 0)
		local near = far < limit and not calm and sign.circuit ~= nil
		if sign.near and not near and not sign.dead and not sign.dying then
			writes += setAll(sign, 1)
		end
		if near ~= sign.near then
			sign.near = near
			if near then
				table.insert(nearby, sign)
			else
				table.remove(nearby, table.find(nearby, sign) :: number)
			end
		end
	end

	for _ = 1, #nearby do
		if checks >= Config.strokeChecks or writes >= Config.writes then
			break
		end
		turn = turn % #nearby + 1
		local sign = nearby[turn]
		local moves = sign.pattern ~= "steady" or next(sign.paged) ~= nil
		if moves and not sign.dead and not sign.dying then
			checks += sign.strokes
			writes += animate(sign, now)
		end
	end
	return checks, writes
end

return Board
