# Art direction

The style guide for everything you can see: maps, models, props, weapons, characters, effects and UI. Read it before making any of them. Numbers here are starting values; change them through a PR once we've seen them in game.

Our main reference is the voxel city of **Cloudpunk**. It is for mood and technique only. We ship original work: never copy its (or any game's) names, buildings, signs, vehicles, characters, logos or UI, and don't commit reference images.

The city map is still being built on the branch `world/terrain` and is not on `main` yet. This page describes what we're aiming for, not what works today.

## The world

A rainy vertical voxel megacity at night.

- **Permanent night and rain.** A deep blue sky with visible cloud, dark wet surfaces, thick blue-teal haze between the towers.
- **Vertical.** Giant towers rise past the play area on all sides. Beyond the edges the city falls away into lit fog, so the map feels like decks high above it.
- **Voxel buildings.** Big dark masses built up in fine blocky detail. Clusters of detail with calm wall in between.
- **Readable first.** Night and rain never hide players. You always see who you're fighting.

## Light and colour

- The base is dark and cool: blue, teal, slate. Warm and bright colours are the accents.
- Neighbouring buildings differ in height, width and colour: slate, dusty pink, brown, grey.
- Lamps throw warm pools of light on the street.
- **Glowing violet belongs to portals.** Use it for nothing else.

## Windows

Windows carry the picture.

- Hundreds of small warm yellow-orange windows, in clusters, on dark walls.
- About a third are lit. A few are cyan or pink.

## Signs

Few but strong.

- Three scales: door, blade and billboard.
- Cyan, pink, red, mint, yellow and white.
- Abstract pixel patterns. No words.
- Every sign colours the wall and ground near it.
- Lattice gantries carry signs over the streets.

## Facades

Walls have depth: recessed balconies, railings, cooling units with fans, shutters, awnings, ducts, ledges and roof clutter. A flat box with a texture is not a building.

## Decks and street life

Stairs, bridges, lifts, shop fronts, stalls with coloured goods, benches, crates, barrel fires, lamps and puddles. A street should look used.

## Movement

The city is never still: hover traffic in lanes above and below, a maglev, flickering signs, spinning fans, blinking beacons, steam, rain and ripples.

This is scenery. Whether players get vehicles is undecided (see [game design](GAME_DESIGN.md)).

## Ground

The ground is **smooth and rolling**, on purpose the one thing that isn't blocky: dark wet soil, planted terraces and small parks, not bright grass hills. Blocky buildings sit on it.

## Portal spots

Portals go only on designed spots, so each spot should look built for it.

- **A liquid energy wave** rolls across the whole sheet, edge to edge. Nothing centred: no swirl, vortex, radial pulse or centre glow, including while opening and closing.
- **Not flat.** A bay steps inward in thin layers with trims, bolts and an inset light line. The energy has layers with parallax and real wave relief.
- **No chunky frames.**
- Violet light spills on the steps and floor.

## Effects and fidelity

The blocks are simple; the rendering isn't. Use shadows, PBR materials (colour, normal and roughness maps), particles and haze. Surfaces should look wet where rain reaches.

## Making something new? Check this

- [ ] Original: nothing copied from Cloudpunk or any other game.
- [ ] Looks right at night, in rain and haze, next to warm windows and coloured signs.
- [ ] No glowing violet, unless it's a portal.
- [ ] Emissive colour is used in a few clear places, not all over.
- [ ] **Models and buildings:** depth and layers, not flat boxes. Detail in clusters with calm areas between.
- [ ] **Props:** belong on a used, wet street, and have PBR materials.
- [ ] **Weapons and characters:** stand out from a dark background without using violet. Whether they're voxel is undecided, so ask.
- [ ] **Effects:** particles and light that don't hide players. Nothing that looks like a portal unless it is one.
- [ ] **UI:** our own design, readable over both dark streets and bright signs.
- [ ] Seen in game, not only in the modelling tool.

Budgets and import steps are in [the art pipeline](ART_PIPELINE.md).
