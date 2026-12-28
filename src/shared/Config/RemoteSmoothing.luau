--!strict
-- How other players' bodies are drawn between the positions that arrive. Times in seconds, distances in studs.
-- The server is told the drawn moment (src/client/Combat/ViewClock), so hits are tested where bodies are shown.
return {
	Enabled = false,
	-- How far behind the newest state others are drawn. A new position arrives about every 2 steps (33 ms), at
	-- times 3, so this covers the longest usual gap.
	Delay = 0.05,
	Correct = 4, -- per second: how fast the playback clock is pulled back toward its target
	Reset = 0.25, -- a playback clock this far off starts again at its target
	Still = 0.07, -- no new position for this long means they stood still, not that one is late
	Jump = 8, -- a move longer than this between two positions is a teleport: shown at once
	Samples = 16, -- positions kept per player
}
