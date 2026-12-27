--!strict
-- What each unit may cost. A finished unit over its limit stops the bake; greybox pieces only get a warning.
-- Chosen, not measured: no frame rate has been taken on any device yet.
export type Limit = { parts: number, lights: number, shadows: number, moving: number, emitters: number }

return {
	Play = { parts = 2500, lights = 30, shadows = 0, moving = 0, emitters = 0 },
	Towers = { parts = 8000, lights = 24, shadows = 0, moving = 480, emitters = 8 },
	Centre = { parts = 3500, lights = 16, shadows = 2, moving = 420, emitters = 10 },
	Upper = { parts = 8000, lights = 20, shadows = 0, moving = 700, emitters = 12 },
	Under = { parts = 7000, lights = 120, shadows = 6, moving = 300, emitters = 40 },
	Motion = { parts = 1500, lights = 8, shadows = 0, moving = 700, emitters = 0 },
} :: { [string]: Limit }
