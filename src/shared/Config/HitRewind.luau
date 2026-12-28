--!strict
-- How far back the server looks when it judges a hit. Times in seconds, distances in studs.
return {
	Enabled = true,
	-- Favour-the-shooter cap: nobody is hit more than this long after being there (plus one step).
	MaxSeconds = 0.37, -- 0.30, plus how much later others are drawn (RemoteSmoothing.Delay)
	-- The client's view time is only believed between ping + PingFloor and ping + PingCeiling.
	PingFloor = 0.08,
	PingCeiling = 0.22,
	Fallback = 0.14, -- ping + this when the client sent no usable view time
	RenderFrames = 1.5, -- the engine draws other players about this many frames behind their newest state
	Smoothing = 0.1, -- share of each new frame taken into the client's averages
	Steps = 28, -- poses kept per living player, one per step: must span MaxSeconds plus one step
	BodyRadius = 5, -- nothing of a body is farther than this from its root
	Jump = 8, -- a root that moves farther than this in one step starts a new history
}
