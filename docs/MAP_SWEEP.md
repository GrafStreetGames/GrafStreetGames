# The curved city (map "sweep")

A second map beside the live one. It is **not** what `default.project.json` builds; the owner plays it and says yes
first. Today it is a **greybox**: nothing in it is finished art.

| Command | Does |
|---|---|
| `lune run sweep [plaza\|avenue\|points]` | Bakes `assets/maps/sweep/*.rbxm`, one file per team |
| `lune run sweep-check` | Pads, run walls, spawns, falls, part budgets, zones. Part of `lune run check` |
| `lune run place sweep.project.json` | Builds the place to play it |

- **Data:** `tools/sweep/layout.luau`, the north half; the south is the same turned by 180 degrees.
- **One frame:** origin = middle of a front at its foot, z into the building, +x to the left of someone facing it.
  Build turned things with `tools/sweep/frame.luau` only, never `kit.box`, `kit.stair`, `kit.cells` or `kit.look`.
- **Which map runs:** the `Map` attribute on Workspace, read by `src/shared/Config/Maps/Current.luau`.
- **Off on this map:** holographic fish, sky craft, drones, crossing shuttles. No working lifts. Destruction: glass only.
- **Pads** come from `tools/sweep/parts/Pad.luau`. Until `portals/large-pads` merges they are pink faces **without** the
  `PortalWall` tag, so no portal takes on them.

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

The plan's hole finder (unbuilt spots) is not ported.

## Street kit (fronts from y 28 to 70)

`tools/sweep/street/`: `Street.front(k, frame, spec)` for one flat face, `Street.head(k, lot, which)` for a slanted
end. It works from a frame or a lot alone. **Not joined into the map yet.** Try it with `lune run street-trial`, then
`lune run place street-trial.project.json` (R1, R2, a sample closed front and dark figures; towers and the rooms behind
the plan's openings are greybox there). When joining: give `keep` every door, window, bridge and pad of the plan (see
`lune/street-trial.luau`), and leave `mark` out of `Headquarters.lobby`, whose word sign sits where the canopy goes.
