--!strict
-- Shared shapes for the look scene. Units are studs. Boxes are given by their lowest corner and their size.

export type Rgb = { number }
export type Face = "+x" | "-x" | "+z" | "-z" | "+y"

export type BoxOptions = {
	-- Fine relief: no collision, no touch, not found by raycasts.
	detail: boolean?,
	-- Not used any more: there are no mirrored copies under the floor. Units may still pass it.
	mirror: boolean?,
	material: string?,
	transparency: number?,
	reflectance: number?,
	shadow: boolean?,
	-- false lets raycasts (shots, cameras) through a part that still stops players.
	query: boolean?,
	-- Name of the baked part ("Solid" if left out). test-connected checks that both ends of a "Rail" or "Cable" are held.
	name: string?,
	-- Turned around its middle, in radians: yaw around y, then pitch around its own x. For thin metal, see Rails.bar.
	turn: { yaw: number, pitch: number }?,
}

export type Box = {
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	colour: Rgb,
	glow: boolean,
	group: string,
	options: BoxOptions,
}

-- A lit rectangle on a panel. u runs right and v runs up, seen from outside, from the panel's lower left.
-- On a floor panel ("+y") u runs east (+x) and v runs north (-z), from the south-west corner.
-- With `ring` it is drawn as a thin circle instead (rain ripples).
export type Pane = {
	u: number,
	v: number,
	w: number,
	h: number,
	colour: Rgb,
	alpha: number?,
	ring: boolean?,
}

export type Panel = {
	face: Face,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	back: Rgb?,
	bright: number,
	-- Pixels per stud of the canvas. More makes tiny marks (ripples, fine text-like patterns) crisp.
	pixels: number?,
	panes: { Pane },
	mirror: boolean,
	group: string,
}

export type Light = {
	x: number,
	y: number,
	z: number,
	colour: Rgb,
	range: number,
	brightness: number,
	shadows: boolean,
	-- nil is a point light; a number is a spot light with that angle, aimed at `face`.
	angle: number?,
	face: string?,
	group: string,
}

export type Haze = {
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	colour: Rgb,
	puff: number,
	count: number,
	alpha: number,
	group: string,
}

export type Cloud = {
	x: number,
	y: number,
	z: number,
	size: number,
	turn: number,
	colour: Rgb,
	bright: number,
	alpha: number,
	group: string,
}

-- A soft cone of light in the air, always turned to the camera. alpha is its transparency at the source.
export type Beam = {
	from: { number },
	to: { number },
	w0: number,
	w1: number,
	colour: Rgb,
	alpha: number,
	group: string,
}

export type Rain = {
	x: number,
	y: number,
	z: number,
	sx: number,
	sz: number,
	rate: number,
	group: string,
}

export type WindowRule = {
	face: Face,
	-- Lowest corner of the wall the windows sit on, on the wall's outer plane.
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	cellW: number,
	cellH: number,
	paneW: number,
	paneH: number,
	-- Share of panes that is lit, 0 to 1.
	lit: number,
	-- Chance that a pane copies its left neighbour: high gives runs, 0 gives scatter.
	run: number?,
	-- Main colour first; the others get about one lit pane in eight.
	colours: { Rgb },
	-- 1 is the exact colour without glow. 1.6 to 2.5 blooms and drifts towards white.
	bright: number?,
	-- Colour behind the panes. Nil leaves the wall visible.
	back: Rgb?,
	unlit: Rgb?,
	mirror: boolean?,
	seed: number,
}

return {}
