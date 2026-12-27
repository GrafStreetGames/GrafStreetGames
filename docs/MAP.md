# The city map (greybox)

`Workspace.City` is a **greybox** of the two-level map: the layout is approved, the look is not made. A prettier bake with the same layout is meant to replace the model. Teams are 15 v 15 ([decided](GAME_DESIGN.md)). The [match](GAME_DESIGN.md#the-match-working-assumption) runs on this map; its mode is a working assumption.

## Layout

North is -z. The south half is the north half turned by 180 degrees. Distances are in studs.

| Height (y) | What is there |
|---|---|
| 58 to 80 | Shuttles (58 on the round loop, 74 on the two crossing routes) |
| 40 | Raised terraces and the two high walks |
| 36 | Inner ring around the glass roof. Gate pair 1 and 2 on the column |
| 28 | Upper level, in daylight: the promenade, streets, courts A and C, both bases |
| 0 | Under layer: the old streets, lit by work lamps |
| -8 | Gallery around the sunken plaza |
| -24 | Plaza floor, objective B, the service tunnel |
| -90 | Kill height. Anyone who falls into the rifts dies here |

- **Objectives:** B is on the plaza floor in the middle, A (west) and C (east) are on the upper courts at x = ±384, open to the street below. The match captures them: the zones are in `src/shared/Config/Maps/CityMatch.luau`, and the painted ring (parts named `A`, `B`, `C` in a folder called `Objectives`) fills with the capturing team's colour.
- **Working assumptions, not decided:** A and C above with B below, 12 gate pairs, and a glass roof that starts closed (the greybox still has 12 of 60 panes open).
- **Bases:** north and south ends (z = ±450), two storeys, four spawns each. The match switches the map's four neutral spawns per base off and makes 15 team pads per base, all facing the plaza.
- **Ways between levels:** stairs in wells, stairs to the gallery and plaza, two long flights through the open gap, the tunnel ramps, the court openings, open panes in the glass roof and the rifts.
- **Towers:** four, standing on the plaza's edge, named in the model.

## Contracts for other lanes

`lune run map-check` tests these on the baked file.

**Portals today.** The merged portal code does not require the tag yet (`RequireMarkedWalls` in `src/shared/Config/Portals.luau` is false), so portals can be placed on any upright wall, although the design says designed spots only. That switch belongs to the portals lane. Gate panels work for placing and walking through: the server puts the wall behind each panel into the portals' collision group. Floor and ceiling surfaces take no portals, so **the shuttle undersides cannot take one yet**. The portal code's note on streaming maps (arrival areas must be loaded) is not handled: portals were only tried solo (including from one side of the map to the other), which says nothing about two players.

| Tag | On | Attributes |
|---|---|---|
| `PortalSurface` | One flat part per gate panel (12 gates on two levels) and under each of 4 shuttles. Gate panels also carry `PortalWall`, the tag the portal code reads | `Front` (unit vector out of the face), `Width`, `Height`, `ClearDepth` (free studs in front, measured at bake, at most 60), `Pair`, `Moving` |
| `WallRun` | One flat, invisible marker flush on each run face, 12 high, from 1 above its floor. It does not collide and cannot be queried | `Front` (unit vector out of the wall), `Level` (`under` or `upper`) |

- `Pair`: 1 to 12 are the gate numbers; a gate's upper and under panel share one, and the sign over it shows the way to the other. 13 and 14 are the two shuttle routes. What a pair *means* is for the portals lane: nothing here assumes it limits where portals go.
- `Moving = true` is set under the shuttles. **The shuttles do not move yet**: there is no timetable or server code, and the lines in the air only show the planned routes.
- Gate panels collide. Shuttle panels do not collide but can be queried: bullets hit them, rays that respect collision (the portal code's) pass through.
- `WallRun` markers and the two yellow strips on each run are only markers: the building behind is what stops bodies, shots and portals. Probe for that face.

## Shots and players

| Part of the map | Stops players | Stops shots |
|---|---|---|
| Walls, floors, parapets, stair flanks, gate frames, planters, columns | yes | yes |
| Glass roof panes and floor grates (`Breakable` marks the panes for later) | yes | yes |
| Visible stair steps (players and shots meet the smooth slope just above) | the slope | the slope |
| Lamps, neon, signs, shop glass, people, trees, hedges, the hologram, markers (wall-run markers too) | no | no |
| Invisible map walls (made by the server, `src/server/MapRules.server.luau`) | yes | yes |

The map walls run through the outermost buildings. A shot only meets one high above them, on its way out of the map.

The movement setup turns the Humanoid state machine off, so the engine's own respawn does not run. On this map the match brings players back (`src/server/Match`); other places use `src/server/Respawn.server.luau`.

The bounds and the kill height are in `src/shared/Config/Maps/City.luau`, outside the model, so a new bake keeps them.

## Rebuild and test

```
lune run city-scaffold    # rebakes assets/maps/City.rbxm from tools/city/scaffold_plan.json
lune run map-check        # inventory, portal surfaces, wall runs, spawns, falls; part of "lune run check"
lune run map-movement     # calculation: how the movement numbers fit
lune run place            # builds build/<worktree>.rbxl, open it in Studio and press Play
lune run place example.project.json   # the example scene and its practice targets instead
```

Never edit the model in Studio: the next bake overwrites it. A new bake that comes from other code must keep the model name `City`, the two tags and their attributes, the SpawnLocations and no solid floor below the kill height, and must pass `map-check` with its own model file as the argument.

The test range of the combat lane only appears in a place with no parts, so it stays out of this map. The [example scene](CITY_EXAMPLE.md) is a different place.

## Movement fit (calculation, not a playtest)

`lune run map-movement` applies `src/shared/Config/MovementConfig.luau` and Roblox's default gravity to the baked parts.

These are nominal values from the configured speeds on straight, level paths, not limits.

- A jump is 6.4 high and clears about 21 studs at a sprint, short of the 22-stud gap around the inner ring and the 26-stud rifts. A slide jump, at about 53 studs/s, covers about 27 by the same formula. The jetpack also crosses them (2 s of thrust, about 38 up by calculation; in Studio a full tank took a character from the street at y 3 to a peak of 48 and onto the promenade, tried at the court opening at (384, 0)).
- All stairs and ramps are 19 to 33 degrees, under the 48 limit. A slide down any of them reaches the 64 speed limit within about a second, so **stairs launch sliding players**.
- A wall jump carries about 11.7 studs before falling back to its start height, not counting speed kept from the run or air steering. The wall-run faces have no facing wall within 20 studs, and some none within 40, so **chaining wall runs between two walls probably needs the jetpack or a layout change**. Not tried in play.
- One wall run covers about 66 studs at the configured run speed. A run entered faster than 44 keeps its speed and goes further. The runs of 82 to 148 are longer than 66.

**Wall running and the tags.** The merged movement code does not read `WallRun`: it runs on any solid upright surface, so on these routes it runs on the building behind the marker. The tag marks the routes the map intends. The invisible map walls are solid too, so they can be run on from the roofs at the edge of the map.

## Known issues

- **Shuttle undersides take no portal.** The portal code accepts only faces within 15 degrees of upright (`MaxWallTilt`). Tried on all four shuttle panels: refused. Portals lane.
- **A portal does not ride a moving wall.** Tried with a test part: the portal stayed where it was placed after the wall moved 30 studs, and walking into the empty spot still teleported. Shuttle portals need the portals lane to attach a portal to the part it is on, and to remove it when that part goes.
- **Portals can go on any upright wall**, not only on gates, until `RequireMarkedWalls` is true. That includes the buildings behind the wall runs and **the invisible map walls, where a portal hangs in mid-air**. There is no clean way for the map to refuse those: a wall that stops players is one the portal code's rays hit.
- **A portal on an ordinary wall opens only the parts its rays hit.** Every wall-run face is backed by a single part at least 3 studs thick, so walking in should work there (tried on one face, on the west row). Where another solid part lies just behind the one that was hit, the body stops against it.
- **What `RequireMarkedWalls = true` solves:** only parts tagged `PortalWall` (the 24 gate panels) take portals, so the two points above go away. It changes nothing for wall running or shots. All 24 gate panels accept a portal with that rule on (checked by calling the placement code with it), so the map is ready. Portals lane.
- **Gates 7 and 8 look into the base doorways.** From gate 7 both doors of the north base are in clear sight 68 studs away, and from gate 8 both south doors at 49 (rays against collidable parts). The spawn pads stay hidden behind the lobby wall. Left for the layout work.
- The south reaches B about 1.5 s sooner than the north, the open ground around the terraces is exposed, and under-layer sight lines are long (earlier review, not re-measured here).
- Enemies can walk or portal into a base. Spawns only have short protection and a pad choice away from them.

## Still placeholder

- Every surface, building, tower, tree, sign and person is greybox. People are static (`person_greybox`) and do not flee.
- Shuttles, hologram, traffic and lifts do not move. No destruction, no interiors, no living signs.
- The match HUD and markers are a first version.
