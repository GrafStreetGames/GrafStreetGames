# Art direction

> **The city now has two levels (2026-12-27).** The night rules in this guide (always night, rain, the 70 / 20 / 10 light balance) apply to the **under layer**. The upper level is in late afternoon: see the next section. See [GAME_DESIGN](GAME_DESIGN.md) and [MAP](MAP.md).

The one style guide for everything you can see: maps, models, props, weapons, characters, effects and UI. Read it before making any of them. If another document disagrees about the look, this one wins. Change it through a PR.

**How sure are the numbers?** Unless a line says *rule* or *measured*, a number is a **starting value**: nobody has approved it in game yet. Units are studs. A player is about 5 studs tall. Colours are RGB, 0 to 255.

**Reference.** The voxel city of **Cloudpunk**, for mood and technique only. We ship original work: never copy its (or any game's) names, buildings, layouts, signs, vehicles, characters, logos or UI, and don't commit reference images.

**Example.** [CITY_EXAMPLE](CITY_EXAMPLE.md) shows many of these ideas in one small scene. It is not the final map and its look is not approved. Where the example and this guide differ, follow this guide.

## Upper level: late afternoon

One fixed sun for both levels, due west and 21 degrees high (`ClockTime` 16.6, `GeographicLatitude` 23.5), so it is side-on for both teams. It never moves. The numbers of both looks are in `src/shared/Config/CityLight.luau`; `old-city.project.json` holds the day one, and the project files of the curved city the same with a brighter fill.

- Streets and near roofs mostly in cool dark shade, warm sun on edges and top faces, long shadows.
- A pale gold sky near the sun, teal away from it; teal-blue haze that lifts the blacks far away and separates the towers in layers. It is an `Atmosphere`: `Decay` stays bluer than `Color`, and too much `Haze` with `Glare` burns out the view into the sun.
- Filmic contrast, muted colours with few strong ones. Signs and windows still glow, because the shade is dark enough.
- Values: walls, bands, cornices and fascias are dark (brightness about 100 of 255), paving is lighter than any wall (about 140 to 160), and only rims, copings, parapets and gate frames stay pale. `tools/city/units/Upper/Tone.luau` sets this for the upper level.
- Skyline beyond the map: a dark near row against pale far rows, clustered heights, and a gap due west (and due east) for the sun.
- At most four trees; roofs carry machines, tanks, dishes, pipes and masts.
- In play the client blends to the under layer's night by the camera's height (y 16 to 31): low `Brightness`, a blue `Atmosphere` and blue `Clouds` turn the same sky into night. Rain, ripples, drips and haze puffs are below; dust in the sun is above.
- Lamps throw shadows only near the camera, as many as the graphics setting carries.
- The under streets are smooth and wet (`SmoothPlastic`, `Reflectance` 0.1): the engine reflects lamps and signs in them. Rough dry patches break them up.
- Shop rooms, and lit windows and signs below, throw real light: a small pool of soft lights near the camera (`src/client/CityLight/Spill.luau`).

## Cyberpunk buildings, by day

A plaster box with a grid of windows does not read as cyberpunk, however many signs it gets. It has to be cyberpunk by shape, material and scale in daylight. The curved city does this with two kits: `tools/sweep/parts/towers` above y 70 and `tools/sweep/street` below it, joined by `tools/sweep/cyber.luau`. Company colours and each lot's tower type are in `tools/sweep/look.luau`.

- **Cut and stack.** A tower is several masses, not one extrusion: a dark recessed waist above the street zone, then masses that hang out, split round a slot, step down or stack as shifted boxes. Neighbours differ.
- **Dark, matte, cool walls** with one second material as whole blocks. Sunlit walls lean teal in the source, because the low sun turns neutral colours brown. No plaster orange, no brick weave, no pale concrete.
- **Slots, not holes.** Long bands of dark glass or tall bays, with blank zones between. Each tower keeps its own rhythm. A lit slot has a real room behind it.
- **One huge name upright and one mark** per tower, in pairs of tubes (a single thin tube vanishes across the plaza).
- **Close the sky.** Closed bridges between towers and over streets, at different heights. They are not playable.
- **The street storey is another building:** flush up to run height in a cool tone lighter than the tower, with large joints, shutters, recessed shops and doors; canopies, blades and tube pictures on dark boxes above it. Company marks are thin tubes, never flat lit plates.
- **Pads stay clear:** no mass, sign or canopy in front of a portal pad.

## The look in short

A rainy vertical voxel megacity, always at night. Simple blocks, sophisticated light.

1. The base is dark and cold. Small, strong, mostly warm lights carry the picture.
2. Haze separates near from far. Black areas are lifted by haze, never by raising the ambient light.
3. Solid things are voxel. Light, air and water are smooth.
4. Detail comes in clusters, with calm wall between them.
5. You can always see who you're fighting. This beats every other point.

## The upper level

*Rule:* greenery is rare: a few single plants in technical planters, no hedges, lawns or green roofs.

## Light balance: 70 / 20 / 10

*Rule:* about 70% of a picture is dark, 20% softly lit and at most 10% intensely bright.

Brightness here is `0.2126 R + 0.7152 G + 0.0722 B` of the finished picture, 0 to 255.

| Share | Brightness | Accepted range |
|---|---|---|
| Dark | below 64 | 60 to 80% |
| Soft | 64 to 130 | 15 to 35% |
| Bright | above 130 | 3 to 10% |

Dark is not black: keep pixels below 12 under about 3%.

Measure a screenshot without UI, from a fixed camera (needs `numpy` and `Pillow`):

```
python3 tools/look/measure.py show capture.png             # the last line is the light rule
python3 tools/look/measure.py compare plaza capture.png    # against our target numbers for that camera
```

- **Do** spend brightness on signs, windows, traffic lanes and places players should go.
- **Don't** fix a dark picture with ambient light or exposure. Add a light pool, or haze behind the dark shape.
- **Don't** trust the numbers alone. A picture can pass and still look wrong, so look at it too.

## Lighting and post settings

The example's settings are in `example.project.json` (`default.project.json` holds the playable map's daylight). "Now" is what the example uses. "Try next" has not been compared in game yet: test it side by side, one row at a time.

| Setting | Now | Try next |
|---|---|---|
| `LightingStyle` | Realistic | keep |
| `PrioritizeLightingQuality` | on | keep, then check on weak devices |
| `ClockTime` | 18.3 | 0.5 |
| `Brightness` | 1.5 | keep |
| `ExposureCompensation` | 0 | -0.35 to 0 |
| `Ambient` | 84, 68, 68 | darker and cooler, about 50, 54, 70 |
| `OutdoorAmbient` | 104, 90, 94 | darker and cooler, about 64, 72, 96 |
| `EnvironmentSpecularScale` | 0.5 | up to 1, for wet ground and metal |
| Distance haze | `FogStart` 0, `FogEnd` 1100, colour 56, 66, 94 | an `Atmosphere`: density 0.32 to 0.38, haze 1.8 to 2.5 |
| Bloom intensity / size / threshold | 0.35 / 20 / 1.2 | 0.4 to 0.65 / 24 to 32 / 1.2 |
| Contrast / saturation | 0 / 0.1 | 0.1 to 0.18 / -0.08 to 0.1 |

- Use `Atmosphere` or the old fog settings, not both: Studio hides the fog settings once an `Atmosphere` exists.
- `Technology` is deprecated. Use `LightingStyle` and `PrioritizeLightingQuality`.
- **Do** tune in this order: ambient with all lamps off, haze, local lights, bloom, contrast.
- **Do** aim for light pools 2.5 to 4 times brighter than the gaps between them.
- **Don't** let bloom wash out a sign. The halo is about as wide as one stroke of the sign.

## Warm light, cold air

Most local light is warm. The air, the sky and the shadows are cold. That contrast is the mood.

| Light | Colour | Range | Brightness |
|---|---|---|---|
| Street lamp, stall | 255, 192, 134 | 26 to 40 | 0.65 to 1.3 |
| Orange accent, fire | 255, 110, 50 | 22 to 36 | 0.5 to 1.8 |
| Cyan or blue sign | 70, 220, 230 / 70, 120, 255 | 22 to 52 | 0.6 to 1 |
| White work light | 220, 230, 255 | 22 to 30 | 0.5 to 0.6 |

- **Do** aim for roughly two warm lights for each cold one at street level.
- **Do** give each strong light something to land on: a wall, ledge or wet floor within about 6 studs.
- **Don't** put a real light behind every window. Most glow is a painted surface, and only a few real lights cast shadows.

## Palette

The shared list is `tools/look/palette.luau`. Add a colour there instead of typing a new one into a model.

**Walls and ground** are dark, because haze and lamps lift them.

| Name | Colour |
|---|---|
| `wallSlate` | 50, 52, 64 |
| `wallBlue` | 40, 46, 66 |
| `wallWarm` | 64, 54, 52 |
| `wallBrown` | 72, 54, 46 |
| `wallRust` | 78, 46, 42 |
| `wallGrey` | 66, 64, 68 |
| `trim`, `steel` | 34, 30, 34 / 46, 42, 46 |
| `ground` | 54, 48, 53 |

**Lit surfaces**, as they should look on screen:

| Name | Colour | Main use |
|---|---|---|
| `amber`, `amberPale` | 253, 181, 61 / 255, 214, 130 | Most windows |
| `orange`, `coral` | 255, 118, 48 / 255, 128, 112 | Windows, shops |
| `cream`, `white` | 255, 240, 205 / 236, 240, 244 | Crowns, light rails |
| `cyan`, `mint` | 70, 226, 232 / 84, 236, 200 | Offices, signs |
| `blue`, `pink`, `red`, `lime` | 48, 120, 255 / 255, 66, 140 / 236, 62, 44 / 206, 232, 70 | Accents and signs |

- **Neon parts look brighter than their `Part.Color`** and shift in hue. Use the calibrated `neon` colours in the palette, not the list above.
- **Do** give a building one wall hue plus trim, and its neighbour another.
- **Do** let two light colours lead a district, about 70 to 30, with a third in a few spots.
- **Don't** use pure black or mid grey for walls.
- ***Rule:* pink belongs to portal pads, and the flowing azure and amber outlines to portals.** No other light, sign, cloud or glow has a hue from 245 to 330 degrees. Watch for pink light mixing with blue haze.

## Voxel or smooth?

*Rule:* solid things are voxel. Light and air are not.

| Voxel | Smooth and soft |
|---|---|
| Buildings, props, vehicles, sign frames, trees | Light, glow, bloom, light cones |
| Pictures and patterns on signs | Haze, clouds, steam |
| Rubble and broken pieces | Rain, ripples, trails |
| | Reflections, and the shape of the ground |

| Thing | Block size |
|---|---|
| Building structure, and anything meant to break | 1 |
| Vehicles, foliage, large sign patterns | 0.5 |
| Fine relief and small props | 0.25, or off the grid |
| Far towers | 2 to 4 |

These sizes are for scenery. The game's voxel size, and whether weapons and characters are voxel, are still [undecided](GAME_DESIGN.md): ask.

- **Do** merge blocks of one colour into bigger boxes.
- **Don't** pixelate fog, light or rain to match the blocks.

## Facades and storeys

A flat box with windows on it is not a building. Depth below is measured from the wall: plus is towards the street.

| Layer | Depth |
|---|---|
| Glass | -1 |
| Wall | 0 |
| Window frame, sill, hood | +0.15 to +1 |
| Pipes, cooling units | +0.7 to +1.5 |
| Ledges, balconies | +1.3 to +2.6 |
| Signs | +3 or more, so ledges fit behind them |

- A storey is 7 to 10 high. The ground floor is different: shop window, shutter or recessed door.
- **Do** show at least four depths in every 24 studs of facade, with a shadow line at each storey.
- **Do** leave two calm bays for each busy one.
- **Do** break the outline: setbacks, one lopsided mass, roof clutter in two clusters, thin aerials. Neighbours differ in height by 20 or more.
- **Do** try the grey test: one grey material, all lights off. If the facade looks flat, add depth before light.
- **Don't** spread detail evenly, or repeat one facade next door.

## Walls stay flush where players move

This wins over the depths above. It is the standard for every new building. In the present city, which is being
replaced, only the walls listed in `tools/city/smooth.luau` follow it.

Build with the kit, in the wall's own frame, so that a building may stand at any angle:

- `Smooth.frame(k, x, z, outX, outZ)` is the frame of one straight stretch: u along it, y up, d out into the street.
- `Smooth.put(k, frame)` builds boxes in that frame.
- `parts/Frontage(k, frame, spec)` builds a whole flush front: `half`, `dado`, `body`, `shops`, `floor`, `turns`.
- Where stretches meet at an angle, give `turns` (or use `Smooth.joint`): the outer faces then end on one line.

- **Run height** is 18 studs above any floor a player uses: jumping, wall running and one wall jump stay under it.
- **Do** keep a wall one plane up to run height. Courses and bands change colour, not depth.
- **Do** put depth inward: recessed windows, doors and signs. Glaze a wide shop window level with the wall, so that a wall run crosses it.
- **Do** put what must stick out above run height, or make it big enough to stand on (4 studs deep or more).
- **Do** level floors with each other or join them by a ramp.
- **Don't** add lips, sills, ledges, pipes, awnings or thin bands below run height, even ones that players pass through: the camera still runs into them.

## Windows

Hundreds of small, flat, sharp windows carry the picture.

| Building | Lit | Colour |
|---|---|---|
| Ordinary | 20 to 40% | Mostly amber or orange |
| Quiet | 8 to 20% | One colour |
| Office | 30 to 50% | Cyan or mint, in long strips |
| Landmark, one per district | 60 to 90% | Pale amber, in a full grid |

- Overall about a third are lit. Panes are about 1 to 2 wide and 2 to 4 tall; on far towers they are larger.
- **Do** light them in runs and patches, and leave whole dark areas. One colour and one pattern per building.
- **Do** vary the brightness and put blinds, bars or dark shapes in some panes.
- **Don't** scatter lit panes like noise, light them all, or blur them. A window is a crisp rectangle.
- In the generator, `bright = 1` shows the exact colour without bloom, and 1.6 to 2.5 blooms.

## Neon

The city is rich in neon. It is drawn with thin glowing blocks, and each one has a job: a sign, a real edge, a door, a route, an objective, a landmark. `tools/city/glow.luau` gives every Neon part its class when the city is baked, and `lune run test-city` holds these rules (it limits thickness and colour, not the amount).

| Class | What it is | Rule |
|---|---|---|
| Tube | Signs, edges, routes, door marks | About 0.15 square (0.22 high up or very long, up to 1 on a tower above y 60). A sign's tube has a pale colour: white core, coloured rim, narrow halo. A line on an edge or route keeps its own strong colour |
| Print | Panels, screens, billboards, pictures | Greyed and dim (brightest channel 72). Never blooms |
| Window | Lit rooms | Warm, at most 130. On towers about one pane in five; the rest is dark glass |
| Lens | Lamps | Warm, at most 190, with a real light where it matters |
| Objective, wall run, exit | Gameplay marks | Thin; wall-run strips without a halo |
| Fill | Goods in shops | At most 120: colour, not light |

- Thinner, never fewer or duller. A tube colour is never fully pure. **Pink and violet (hue 245 to 330) belong to portals.**
- Lines on floors, columns and kerbs follow a route or an edge.
- Each tower shows its name in tall tubes, a blade with our diamond mark and a few lit floors (glazed bays with furniture, never a glowing plate) towards the plaza.
- Bloom is small: size 12, strength 0.6 below and 0.4 above.
- Mood comes from real light on walls and floor, not from more tubes. A sign's board carries the tag `GlowSource` and its colour, and `src/client/CityLight/Spill.luau` puts a soft light in front of it.

## Signs

Few kinds: shop sign, blade, billboard, and hung signs on a lattice gantry over a street.

| Kind | Size (wide x high) | Lowest edge above ground |
|---|---|---|
| Shop sign | 6 to 10 x 2 to 3 | 9 |
| Blade | 3 to 4 x 12 to 18 | 12 |
| Billboard | 16 x 12 and up | 18 |

- A dark board with a **line picture in thin tubes** just in front of it, a rim and visible brackets. Never a whole glowing plate.
- Signs are few and large rather than many and small: a picture or a word that reads at 60 studs, at most two colours.
- No painted reflections and no dark patches on the road (both were tried and read as paint and as holes). The sign's own light colours the floor under it, and goes out with it.
- Shop doorways carry one thin frame in the trade's colour (`tools/city/parts/NeonFrame`). Each tower has a large picture sign over its lobby, towards the plaza.
- A letter or picture is drawn in joined strokes, never a row of short dashes.
- One warm lit front per long street view (a canopy with lamps), so that the eye has somewhere to go.
- A flat lit pane at street height is a closed shutter until a real room stands behind it.
- Original abstract patterns and simple pictures of our own. No real words, brands or known symbols. Sector letters for finding your way are allowed.
- Signs move: strokes light up in sequence, light runs round, a tube buzzes, a screen changes its picture. A few stay calm. *Rule:* never a strobe: under three flashes a second, and reduced motion is respected.
- *Rule:* when any part of a sign is broken, the **whole sign** goes dark, tubes, light on the wall and real light together, and stays dead until the round resets.

## Streets, lamps and light rails

A street should look used: stalls with coloured goods, crates, benches, planters, cables, vents, worn paint.

- **Lamps:** about 12 to 14 high, one every 40 or so, on alternating sides. Each makes a warm pool with a darker gap after it.
- **Light rails:** long unbroken pale yellow lines along roads and decks, with soft bloom. They lead the eye and show edges you can fall from.
- **Overhead:** cables, a bridge or a gantry in front of the sky.
- **Clutter:** clusters of 3 to 6 against walls. Keep a clear lane at least 10 wide.
- **Don't** let clutter create cover or block a sightline that the map layout didn't plan.

## Atmosphere and depth

Thick blue-teal haze swallows distant towers until only their windows show.

| Distance | Look |
|---|---|
| 0 to 120, fighting range | Clear. Only thin mist near the ground |
| 120 to 300 | Contrast drops and colours turn to blue |
| Beyond 300 | Dark blue outlines with lit windows |

- **Do** build three rows: near with full relief, middle with outline and ledges, far with outline and windows.
- **Do** put local haze where light is: under lamps, around signs, in canyons. Soft, slow puffs.
- **Do** put thin dark things in front: poles, rails, cables.
- **Do** let the city fall away below the decks into lit haze. No visible bottom, no visible edge of the world.
- **Do** keep real lumpy cloud in the sky, in at least two tones.
- **Rain** is fine and slanted, faint when close, and never falls under a roof.
- **Don't** let the far distance turn black, or let haze or rain cover a player in fighting range.

## Wet ground

The ground is **smooth**, on purpose: rolling dark soil, small parks, and wet streets. Buildings sit on it as blocks.

- *Rule:* only reflections that the engine really renders. **No mirrored copies** of lights, signs or buildings under the floor.
- **Do** make wet patches smoother and darker than the dry stone around them, uneven, and close to lights so that highlights land on them.
- **Do** add soft ripples where rain falls.
- **Don't** promise mirror images. How close the engine gets to a wet neon street is still being tested, and the result will be recorded here.
- For PBR maps (roughness, metalness, emission) use `SurfaceAppearance` on a `MeshPart`.

## Vehicles

Our own hover vehicles, in 0.5 blocks: a dark body with a broken outline, a coloured glow underneath, pale lights in front and red ones behind.

- Trails are thin, soft and smooth. They fade out.
- Far traffic can be a few boxes with a trail.
- **Do** use several lanes at different heights, above and below the player.
- **Don't** fly through fighting space or shine into it like a muzzle flash.
- This is scenery. Whether players can drive is [undecided](GAME_DESIGN.md).

## Portal spots

A portal spot is a **place on a wall where a player may put a portal**. Every spot shows a living pink pad (hue 310 to 325), used or not, so it can be found at a glance and from 150 studs.

- A pad is a piece of architecture, not a poster: a wall bay, an end wall, a bent front, a pillar's side, a ceiling. Usual size 24 to 48 wide and 16 to 28 high, landmarks up to 80, at the least a clear wall about 14 wide and 12 high (bent pads: see docs/MAP.md). Place fewer large ones, on purpose. Leave a clear flat wall, about 14 wide and 12 high, and 12 studs of free ground in front. No pipes, ledges, signs or cables.
- **Flat on the wall**, like a large panel mounted flush: a few tenths of a stud proud at most, one thin pale line round it, small corner marks, its number on the wall above. No recess, no stepped frame, no pillars or lintel, no white tubes. A wall run carries straight over its edge.
- **Liquid:** round, flowing bands of light rolling across the whole pad, with relief from the waves, never from depth of a frame. No square cells that can be seen, no swirl to a middle. Calm when unused, faster and brighter when aimed at with a portal ready, dim where no portal fits.
- **A portal opens in the pad**, never on it. A wave runs from the hit to the pad's edges (half a second), the liquid parts to the oval, and while it stands the pad's waves bend round the rim and take on the portal's colour within 2 to 3 studs. Two portals on one pad blend between them. On closing the liquid runs back.
- **The outline** is a smooth band of liquid light, 0.2 to 0.7 studs thick, with a pale thin core, two layers at different speeds and a few licks that die in the pad. Slot A is azure blue (hue about 200), slot B amber orange (hue about 33), both more saturated than the team colours. A portal is never tinted by team; shot and light follow the slot.
- **Inside:** without a partner, the same rolling liquid in the slot's colour; linked, the view through, with a slight shimmer at the rim.

## Interiors

- Warm and brighter than the street, so a doorway reads as a destination from outside.
- One main light per room, plus small accents. No rain, less haze.
- Same rules for players: the wall behind a fighter is lit, or the fighter has a light rim.
- Doors and ceilings leave room to jump and fight. Furniture sits against walls.
- **Don't** make a flat glowing window look like an opening you can shoot through.

## Seeing enemies: pass or fail

*Rule:* a scene that fails this test is not finished, however good it looks.

Put a standing player in **dark clothes** at **20, 60 and 120 studs**, with rain on. Check each of these places, standing still and moving:

- [ ] on the street, between two lamps
- [ ] on a deck
- [ ] in an alley or the darkest gap
- [ ] against the haze

It passes when someone who doesn't know where to look finds the player right away, in every place and at every distance. As a check on that, the player and the area directly behind should differ by about 35 in brightness:

```
python3 tools/look/measure.py patch capture.png x y w h    # once on the player, once on the background
```

Test at low, middle and high graphics quality too, because light and haze change with it.

- **Do** fix a failure with a light pool, bright wet ground or haze **behind** the player, a rim light, or a subtle outline.
- **Don't** fix it with ambient light until the picture turns grey.
- An outline must not show players through walls. Whether we use one is a design decision: ask.

The example scene has **not** been through this test.

## Budgets

Starting limits for a scene the size of the example (about 220 x 220 studs plus skyline). The generator stops if a scene is over the first three.

| Item | Limit |
|---|---|
| Parts | 20,000 |
| Real lights | 60 |
| Lights with shadows | 8 |

- No frame rate has been measured yet, on any device. A full map needs its own budget.
- Merge boxes, and turn off shadows and collision on fine relief.
- Triangle budgets are in [the art pipeline](ART_PIPELINE.md).

## Building rules

- *Rule:* **no two visible faces in one plane.** They flicker. Put an overlay at least 0.15 above the surface, or cut the surface away below it.
- *Rule:* **map parts are `Locked` and `Anchored`**, so nobody drags them by accident.
- Decoration has no collision, touch or query. Players and shots never catch on it.
- Structure sits on the 1-stud grid, in pieces that can later break into solid chunks.
- Tuning numbers for moving things go in `src/shared/Config`.

## Weapons, characters, effects and UI

- **Weapons and characters** stand out from a dark background without violet. Whether they're voxel is undecided, so ask.
- **Effects** never hide a player, and nothing looks like a portal unless it is one.
- **UI** is our own design, readable over both dark streets and bright signs.

## Checklist for reviewers

Ask for screenshots from fixed cameras, without UI. The reviewer isn't the person who built it.

- [ ] **Players:** passes the test above. This one is never waived.
- [ ] **Original:** nothing copied from Cloudpunk or any other game, layouts included. No real words or brands.
- [ ] **Light:** `measure.py` output is in the PR, with a reason for anything outside the range.
- [ ] **Colour:** warm lights, cold air, quiet walls. No violet; pink only on portal pads.
- [ ] **Depth:** four depths per facade, broken outlines, three rows in the distance.
- [ ] **Windows and signs:** crisp, in runs, no two neighbours alike. Nothing strobes.
- [ ] **Smooth things are smooth:** haze, rain, clouds, trails, glow.
- [ ] **Ground:** no mirrored copies below it.
- [ ] **Portal spots:** flush on a clear wall, the pink liquid pad, one pale line. The only pink in the city.
- [ ] **Build:** no flickering faces, parts locked, decoration without collision, within budget.
- [ ] **Honest:** seen in game, not only in the tool. The PR says what wasn't tested, and placeholders are labelled.

Import steps are in [the art pipeline](ART_PIPELINE.md).
