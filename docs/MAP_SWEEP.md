# The curved city (map "sweep")

**The default map** (owner's decision): `default.project.json` builds it, and `sweep.project.json` is the same place
under its earlier name. The old city is [`old-city.project.json`](MAP.md). Today it is a **greybox**: nothing in it is
finished art.

| Command | Does |
|---|---|
| `lune run sweep [plaza\|avenue\|points]` | Bakes `assets/maps/sweep/*.rbxm`, one file per team |
| `lune run sweep-check` | Pads, run walls, spawns, falls, part budgets, zones. Part of `lune run check` |
| `lune run place` | Builds the place to play it |

- **Data:** `tools/sweep/layout.luau`, the north half; the south is the same turned by 180 degrees.
- **One frame:** origin = middle of a front at its foot, z into the building, +x to the left of someone facing it.
  Build turned things with `tools/sweep/frame.luau` only, never `kit.box`, `kit.stair`, `kit.cells` or `kit.look`.
- **Which map runs:** the `Map` attribute on Workspace, set in the project file and read by
  `src/shared/Config/Maps/Current.luau`. Without it, the old city.
- **Off on this map:** sky craft, drones, crossing shuttles, and the blue fish's dive under the plaza (the walkway is
  in its way; `lune run sweep-fish` checks both fish against the bake). Destruction: glass only.
- **Pads** come from `tools/sweep/parts/Pad.luau`: the pad format of `docs/MAP.md`, so portals take on them and the
  liquid sheet lies over them.

## Teams

| Team | Owns | Where | Parts |
|---|---|---|---|
| a (plaza) | `tools/sweep/plaza/`, `Plaza.rbxm` | within radius 264 and the under layer | 28,000 |
| b (avenue) | `tools/sweep/avenue/`, `Avenue.rbxm` | ground from 264 out, streets, its lots | 23,000 |
| c (points) | `tools/sweep/points/`, `Points.rbxm`, `SweepMatch.luau` | its lots from y 28 up, bases, skyline | 20,000 |

Each team's `init.luau` calls `parts/Greybox.luau` for what it has not built yet, and replaces those calls lot by lot.
The other files of `tools/sweep` are shared: ask before changing them. Team a writes its own reuse of today's centre
(`Greybox.plaza` has a plain version of it). The closing wall round the under layer stands at radius 310, outside the
under-street pads.

## Measuring

`lune run tools/sweep/measure/export`, then `python tools/sweep/measure/sight.py` (long views) and
`python tools/sweep/measure/sun.py 103 163` (sun on the promenade). Both need numpy. On the first greybox:

| | Measured | Goal |
|---|---|---|
| Promenade in the low sun | 29 % | 25 or more |
| Promenade views over 300 | 1.3 % | 1 or less |
| Ring floor at 42, views over 300 | 1.0 % | 1 or less |
| Streets, longest 1 % of views | over 278 | under 300 |

The plan's hole finder (unbuilt spots) is not ported. `lune run tools/sweep/measure/walk` instead walks the baked
map from the north spawn (no jumps, no wall runs), says which points and halls it reached and where one can walk off
into nothing.

## Streets

- **Long views.** Nothing on the promenade sees over 360, and at most a quarter of its spots see over 300 (`sweep-check`,
  exact, `tools/sweep/views.luau`). `lune run tools/sweep/measure/long` lists them; `measure/plan` and `plan.py` draw them.
  A head with `gap` in `layout.luau` carries the stepped block that closes a line through its gap.
- **Light.** This map has its own cool fill (`Config/CityLight`, the same values in the project files). Warm light is for
  shops and doors; `avenue/lamps.luau` puts slim cool lamps and company tubes just above run height.
- **Heights of the ground:** the avenue team's square grid lies at 27.95, side streets at 27.98, the ring street at 28, so
  that each round edge is drawn by the part on top.
- **Clip report:** `lune run clip-check sweep` checks the three files as one map and leaves out the proven false alarms.
- **Flicker:** kit parts may butt and overlap freely. The bake's last step (`tools/sweep/parts/Tidy.luau`) moves one of
  two faces that share a plane by 0.04. Pads, their backing, run walls, breakable glass and breakable buildings are left
  as built, so flicker between two of those still needs a fix in their builder.

## Portal pads

14 a half, 28 in all, mirrored (`padData` in `tools/sweep/layout.luau`). P1 to P8 are the plan's (design: street level,
one high on R2, one under). P9 to P14 are high on building sides, each on a flat stretch with nothing over it:

| Pad (twin adds "t") | Where | Foot above the street | Size | What it is for |
|---|---|---|---|---|
| P9 | R3 tower, plaza face, curved, 3 pieces | 64 | 75 x 24 | A long drop onto the open promenade |
| P10 | C's tower (twin: A), side towards the middle, beside the letter | 38 | 28 x 28 | From the street onto the point's roof ledge and hatch |
| P11 | D (twin: E), inner front, curved, 2 pieces | 18 | 49 x 30 | Come into the point's street from above, at gallery height |
| P12 | V1 tower, avenue face, curved, 2 pieces, over P3 | 46 | 67 x 36 | Fly out over the avenue with speed |
| P13 | N4, avenue face, tall, over the run wall | 18 | 34 x 40 | Up off the wall run, towards the high road |
| P14 | N2, outer face, curved, 2 pieces | 28 | 49 x 32 | A short cut across the inner street towards the round tower |

The front and tower kits (`parts/towers`, `street`) are not in the bake yet. Whoever wires them in keeps these
rectangles, and the air in front of them, free.

P9 to P14 have `field = true`: after each team is built, `parts/PadField.luau` cuts whatever the front put within 3
studs of the pad (windows, piers, bands) and sets a plain plate with a thin frame there, flush with the front. It works
on any front built by the three teams, so a new front needs nothing done. Mark a new high pad the same way.

## Lifts

`tools/sweep/parts/Lift.luau` places a working lift in a building turned by any angle. The six ring halls' cores, the four avenue halls (V1, S3)
and the point halls C (and its twin) call it.

```luau
Lift.put(k, frame, {
	name = "D",                       -- the model is "Lift D"
	stops = {                         -- lowest first; y is the height of the car's floor in the frame
		{ y = 28, name = "Street", doors = { "front" } },
		{ y = 42, name = "Gallery", doors = { "front", "back" } },
		{ y = 98, name = "Roof", doors = { "back" }, slim = true },
	},
	home = 1,                         -- the stop the car parks at (default 1)
	panel = 1,                        -- call panels on the frame's +x (default) or -x side of the doors
	accent = { 140, 205, 245 },       -- the company's colour (default this blue)
}): Model
```

- `frame` is the middle of the shaft's front at height 0, z into the shaft, upright. `front` is the side at z = 0,
  `back` the side at z = 11. Stops are at least 11 apart. Names take no commas.
- **The building keeps free** (nothing is cut for you): the 11 x 11 shaft, from 1 under the lowest stop to 12.2 over
  the highest, and a floor that reaches the shaft's face at each door. Beside each door on the `panel` side the call
  panel needs room to 8.4 from the shaft's middle (6.8 with `slim`, which also leaves off the board and sign above it,
  for a roof). Door jambs and panels stand up to 0.7 out of the shaft's face.
- **In the car:** "up" goes to the top stop and also opens briefly at the stops between home and the top; "down" goes
  home, and from there or below to the lowest stop. Every stop has a call button.
- Stops, names and home are attributes on the model (`Stops` in world heights, `Names`, `Home`); the four towers of the
  present map are listed in `src/shared/Config/Lifts.luau` instead.
- `lune run tests/LiftTurned.luau` rides a lift at 0, 30, 47, 90 and 180 degrees.

`Lift.stub` (closed doors and a floor) stays for buildings that have no lift.
## Street kit (fronts from y 28 to 70)

`tools/sweep/street/`: `Street.front(k, frame, spec)` for one flat face, `Street.head(k, lot, which)` for a slanted
end. It works from a frame or a lot alone. **Not joined into the map yet.** Try both kits with `lune run sweep-trial`
(its own place: the six ring buildings, sample closed fronts, all towers, bridges and dark figures; the rooms behind
the plan's openings are stand-ins there). When joining: give `keep` every door, window, bridge and pad of the plan (see
`lune/sweep-trial.luau`), and leave `mark` out of `Headquarters.lobby`, whose word sign sits where the canopy goes.

## Neon signs

Every sign of the kits is one electrical unit (`src/shared/Signs/Names.luau`): break any part and it goes dark, light
included. Draw a new sign inside `SignUnit.draw(k, kind, function() ... end)` (`tools/city/parts/SignUnit.luau`);
`lune run sweep` turns the marked parts into circuits after all cutting, and `lune run sweep-check` checks them (`lune run
sign-check`: every sign of every map has all its parts, so none stays dark after a round). Edge
tubes on buildings are not signs. A bullet or a rocket that
hits a sign darkens it; the splash of a grenade or a near rocket only reaches structures, so it should not.

## Cyberpunk fronts

`tools/sweep/cyber.luau` runs in the bake after each team's builder: it takes off their plain masses above y 70, stands
`parts/towers` there, replaces the ring buildings' street walls with the kit in `street/`, adds three bridges, lightens
the road and removes the plaza's two old name boards. The two low ring buildings (type `DECK`) get the street kit with
no canopy, blades or boxes, one warm block on each street, the company mark over the hall door and once more, and the open sign
frame on a roof that ends at the wall line. Not touched: the point halls with floors above y 70, the round
tower, and the street fronts of the avenue and points lots. `lune run sweep-trial` still bakes the trial scene.

## Breakable walls (stage 1, switched on)

`tools/sweep/breakable/` draws the fronts and end-room floors named in `plan.luau`; `Ring.luau` and the street kit
leave those faces out. One structure per flat piece (`R1/1`, `R1/2`, `R1/5` and twins): posts 4 deep and floor edges
that stand, fields 2 thick between, glass set back above y 46, one bay 4 deep on the third floor. The game is at
`Config/Destruction.cityStage = 1`, so everything in the tables below breaks; at 0 only the glass does.

| Breaks | Stays |
|---|---|
| R1 pieces 1 and 5: street side on all three floors, the floor bays at 42 and 56 | The whole plaza side (its glass breaks), posts, floor edges, stairs, end walls |
| R1 piece 2: street side, 4 studs clear of the pad | Piece 3 (the pad), piece 4, the hall and its front |

**The rest of the ring** (`tools/sweep/breakable/adopt.luau`): walls that are already built move into structures as
they look, cut at the frame behind them. Two sorts:

- The ring street faces of R2 and R3's end pieces (and their twins): the street kit's colours, windows, signs and marks
  stay. A sign goes with the stretch of wall it hangs on, and goes dark when that breaks. The door's head stays.
- The partitions between the end rooms and the hall on all six buildings, from 36 studs deep (nearer the plaza a hole
  opens a view of 420 along the ring street). Upstairs there is mostly no floor behind them: the hole looks into the
  dark gap beside the hall, down to its ground floor.

**Jagged walls:** the street face of `R1/2` breaks the jagged way instead (`docs/ARCHITECTURE.md`, destruction), as a trial before the rest of the city. Its twin `R1t/2` still breaks the way described below.

**After a blast** (`server/DestructionTidy`, `Config/Destruction`): a doorway is one width from the floor to the hit (never undercut); what it leaves narrower or lower than `leastBlock`
(3.5 studs) goes with it; posts and floor edges stay. A sign that is broken into, or that has less than `signHold` (80%)
of the wall behind it left, comes off as one piece, is dark, and once lying can be walked through; a reset puts it back.

**Point halls and avenue** (`breakable/halls.luau`, `avenue.luau`, `bridges.luau`; walls move as built, a frame
behind them). Each stretch was picked with the sight line check; the ones left out gave views of 380 to 520 along the
outer streets, or had a stair behind them.

| Breaks | Stays |
|---|---|
| A and C: stretches of the ground floor beside the doors, on the front and both sides | The doors and the walls over them with the letters, the run wall side, the capture floor, columns, gallery, lift, roof |
| D and E: the ground floor of pieces without a door (inner street: 3 and 5; outer: 4) | Door pieces, run wall ends, upper floors |
| S4, S3, V1, V2: stretches of the ground floor's street or end walls | Piers, floor bands, run walls, pads, stairs, the headquarters' lobby front |
| The two foot bridges' railings (not the last length of the high one at V2) | Decks and girders |

Closed lots, shut shops (`avenue/infill.luau`), bases, pad fields and anything that faces the plaza do not break here.

Not breakable on the ring: the hall's own walls, the ring street's middle pieces of R2 and R3, any plaza face of R2 and R3, and
the end-room floors of R2 and R3.

**Plaza-facing walls do not break, on any floor.** Whether they should is not decided. `Plan.plazaBreaks`
(`tools/sweep/breakable/plan.luau`) is `false`: R1's and R1t's plaza fields are baked as static parts that look the
same, and only their glass breaks. Set it to `true` and run `lune run sweep` to bring them back.

On the plaza side the blade on the corner post and the mark over the door are signs on parts that never break. From
y 46 up the upper windows sit 3.5 behind the face, and the third floor stands 1.5 back from the posts.

`lune run sweep-check` also checks the destruction contract on all three map files, that every piece is held by what
it names, that no static part stands in a field, 400 seeded holes, and the map's views with every field gone.
With the plaza walls closed, breaking everything opens no upstairs spot: 28 of 40 sample spots on floors 42 and 56
see over 360 studs, whole or broken (`sweep-check` fails if that grows). With `plazaBreaks` it is 40 of 40 broken,
against a target of at most 4 more than whole.
