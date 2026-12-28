--!strict
-- Which pieces of one structure can no longer stand. Pure.

export type Piece = {
	id: string,
	role: string,
	storey: number,
	intact: number, -- volume when undamaged
	remaining: number,
	restsOn: { string },
	unbreakable: boolean?,
	dead: boolean?, -- already fallen
}

export type Rules = {
	volumeLimit: { [string]: number },
	supportNeeded: { [string]: number },
	storeyPierShare: number,
}

local Support = {}

-- Returns the ids that fail now (not the already dead ones), lowest storey first, and the lowest storey that
-- collapsed as a whole, if any. Loops and unknown ids in restsOn are safe: the failed set only grows.
function Support.evaluate(pieces: { Piece }, rules: Rules): ({ string }, number?)
	local byId: { [string]: Piece } = {}
	for _, p in pieces do
		byId[p.id] = p
	end
	local failed: { [string]: boolean } = {}
	for _, p in pieces do
		if p.dead then
			failed[p.id] = true
		end
	end
	local collapsed: number? = nil
	local changed = true

	local function fail(p: Piece)
		if not failed[p.id] and not p.unbreakable then
			failed[p.id] = true
			changed = true
		end
	end

	while changed do
		changed = false
		for _, p in pieces do
			if failed[p.id] then
				continue
			end
			if p.intact > 0 and p.remaining / p.intact < (rules.volumeLimit[p.role] or 0.25) then
				fail(p)
				continue
			end
			local known, alive = 0, 0
			for _, id in p.restsOn do
				if byId[id] then
					known += 1
					if not failed[id] then
						alive += 1
					end
				end
			end
			if known > 0 and (alive == 0 or alive / known < (rules.supportNeeded[p.role] or 0.5)) then
				fail(p)
			end
		end

		-- A ring of pieces that only hold each other up is not standing: grow outwards from the ground.
		local grounded: { [string]: boolean } = {}
		local grew = true
		while grew do
			grew = false
			for _, p in pieces do
				if grounded[p.id] or failed[p.id] then
					continue
				end
				local known, held = 0, false
				for _, id in p.restsOn do
					if byId[id] then
						known += 1
						held = held or grounded[id] == true
					end
				end
				if held or known == 0 or p.unbreakable then
					grounded[p.id] = true
					grew = true
				end
			end
		end
		for _, p in pieces do
			if not grounded[p.id] then
				fail(p)
			end
		end

		-- Storey collapse: too few supports left. Piers and core panels count as one; unbreakable ones count as
		-- standing.
		local total: { [number]: number }, standing: { [number]: number } = {}, {}
		for _, p in pieces do
			if p.role == "pier" or p.role == "core" then
				total[p.storey] = (total[p.storey] or 0) + 1
				if not failed[p.id] then
					standing[p.storey] = (standing[p.storey] or 0) + 1
				end
			end
		end
		for storey, count in total do
			if (standing[storey] or 0) / count < rules.storeyPierShare then
				if collapsed == nil or storey < collapsed then
					collapsed = storey
				end
				for _, p in pieces do
					if p.storey >= storey then
						fail(p)
					end
				end
			end
		end
	end

	local out: { Piece } = {}
	for _, p in pieces do
		if failed[p.id] and not p.dead then
			table.insert(out, p)
		end
	end
	table.sort(out, function(a: Piece, b: Piece)
		return if a.storey == b.storey then a.id < b.id else a.storey < b.storey
	end)
	local ids = {}
	for _, p in out do
		table.insert(ids, p.id)
	end
	return ids, collapsed
end

-- Would losing this piece bring a whole storey down, or any support on a storey above it?
function Support.fells(pieces: { Piece }, lost: string, rules: Rules): boolean
	local copy, gone = {}, {}
	local level = 0
	for _, piece in pieces do
		local one = table.clone(piece)
		if one.id == lost then
			level = one.storey
			one.remaining = 0
		end
		table.insert(copy, one)
	end
	local already, down = Support.evaluate(pieces, rules)
	for _, id in already do
		gone[id] = true
	end
	local failed, storey = Support.evaluate(copy, rules)
	if storey ~= nil and storey ~= down then
		return true
	end
	local byId: { [string]: Piece } = {}
	for _, piece in copy do
		byId[piece.id] = piece
	end
	for _, id in failed do
		local piece = byId[id]
		local support = piece.role == "pier" or piece.role == "core" or piece.role == "ring"
		if support and piece.storey > level and not gone[id] then
			return true
		end
	end
	return false
end

return Support
