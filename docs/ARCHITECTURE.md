# Architecture

Folders sync into Studio through Rojo (`default.project.json`; `old-city.project.json` holds the same folders with the old map):

| Folder | In Studio | Rule |
|---|---|---|
| `src/simulation` | `ReplicatedStorage.Simulation` | All gameplay. Predicted on the client, decided by the server |
| `src/shared` | `ReplicatedStorage.Shared` | Config, types, pure functions |
| `src/client` | `ReplicatedStorage.Client` | Cosmetic only |
| `src/server` | `ServerScriptService.Server` | Matches, teams, data |
| `assets` | `ReplicatedStorage.Assets` | Models, no scripts |

`emitLegacyScripts` is off, so `*.client.luau` and `*.server.luau` become Scripts with the matching RunContext and run from any of these folders.

## Standing choices

Taken from Roblox's best practices (December 2026). Change one through a PR that says why.

| Need | Use | Not |
|---|---|---|
| Networking | Server Authority (`Workspace.AuthorityMode = Server`) | Client-owned characters plus custom anti-cheat |
| Input | Input Action System | `ContextActionService`, `UserInputService` for gameplay |
| Movement base | Character Controller Library, to be evaluated by the movement lane | Tweaking `Humanoid.WalkSpeed` and states |
| Audio | `AudioPlayer`, `AudioEmitter`, `Wire` | `Sound` |
| Joints | `AnimationConstraint` | `Motor6D` |

**Wall runs over relief.** The run reads non-solid wall relief through the `WallProbe` collision group on client and server alike; limits for what may stick out of a run face are in `docs/MAP.md` ("Relief on walls"). Hiding pieces at the camera is client-only and never touches anything solid.

**Drawing other players.** Their root reaches the client in steps (about every other frame) and Luau reads it as it arrived, so `src/client/RemoteBody` draws each between those positions, a little in the past (`Shared/RemoteMotion`, `Config/RemoteSmoothing`). `ViewClock` reports that same moment, so the server judges hits where bodies were shown. Keep the two on one clock.

## Portal sheets

Every part tagged `PortalWall` shows a sheet, drawn only on the client (`src/client/Effects/PortalSheets`, numbers in `Config/PortalSurface.luau`). It follows a part that moves and works on any face, down included. It has no collision or queries.

- **Texture:** one `EditableImage` of liquid bands redrawn a quarter a frame, shared by every sheet, plus one on a faster clock for the sheet aimed at. Every pixel takes its colour from a smooth ramp (`Liquid.luau`), so the shapes have no steps.
- **Relief:** far sheets of one size share a few moving `EditableMesh`es; the nearest few, the one aimed at and those with portals get their own.
- **A portal opens in the sheet** (`Grid.flow`): a wave from the hit, the points parted to the oval, the bands bent round the rim, and a second see-through mesh with a colour per point that takes on the portal's blue or orange. The portal's own outline and fill are in `src/client/Portals/PortalEnergy.luau`.
- **A published game needs "Allow Mesh / Image APIs"** (Game Settings, Security). Without it, or when memory runs out, the wall is painted pink with drifting bands.
## Strength classes

A breakable piece has a `Strength` attribute. The numbers are in `Config/Strength`, the pure rules in `Destruction/Strength`.

| Class | For | Takes | Wear forgotten |
|---|---|---|---|
| `weak` | shop fronts, thin panels | 120 a bite (glass and signs 30), hole radius 3 | 30 s |
| `normal` | walls, plain floors | 300 a bite, hole radius 2 | 60 s |
| `reinforced` | pillar, core panel 20,000; reinforced floor bay 15,000 | one pool per piece, never voxel-cut; `Toughness` overrides it | until reset |
| `unbreakable` | ground, deck, foundations | nothing | |

- Without `Strength`: `foundation` or `Unbreakable` is unbreakable, roles `pier`, `core` and `ring` are reinforced, everything else is normal. Glass and sign parts are always weak.
- A reinforced piece drops two `Cladding` blocks at 67 %, all of them at 33 %, and falls at 0. A floor tile with `SagsWith = <PieceId>` drops half a stud when that support goes.
- Supports are `pier` and `core` pieces. A storey, and all above, falls when under 40 % of its supports stand. The `ring` girder is a dark frame resting on the core and pillars of its storey; it holds the supports above, takes no damage and only falls with its storey. So a support above falls only in a storey fall, and a local fall stays local. Outer walls rest on the frame below them.
- Whole storeys fall only from 3:00 of a round, 120 s apart, one `tower` and two `building` structures a match. A hit that would bring a storey down too early, or over the quota, leaves the support at a tenth of its pool instead (over the quota the structure also gets `Held`, which changes nothing else). `CanFall = false` never falls. `workspace.DestructionNoFallLimits` turns the timing and quota off (test places).
- A Burst grenade cuts a radius 5 hole in weak parts, puts 150 wear on normal ones (two on a spot open them) and takes 600 from one reinforced piece in line of sight. It only touches `MapStructure` pieces.
- `DestructionService.HitSupport` and `OnSupportLost` are the way in for anything else that hurts or watches supports.
- A map opts into the layout rules of `tools/destruction/check.luau` with `Reinforced = true` on the structure. It asserts that taking supports above costs 120,000 points or more, that nothing is left hanging after any two supports, and that every storey can be got into (open air only, climbing not checked). Control rooms are tagged `ControlRoom` and `RoomEntry` with a shared `RoomId`.

**Reading strength.** Reinforced: dark steel corners the full height, a 2-high steel foot and head, dark block faces; all flush. Normal: pale flat blocks. Weak: the palest panels and glass. The frame is the dark stone of the ground: nothing to shoot. Map layouts follow this.

## Strength classes

A breakable piece has a `Strength` attribute. The numbers are in `Config/Strength`, the pure rules in `Destruction/Strength`.

| Class | For | Takes | Wear forgotten |
|---|---|---|---|
| `weak` | shop fronts, thin panels | 120 a bite (glass and signs 30), hole radius 3 | 30 s |
| `normal` | walls, plain floors | 300 a bite, hole radius 2 | 60 s |
| `reinforced` | pillar, core panel 20,000; reinforced floor bay 15,000 | one pool per piece, never voxel-cut; `Toughness` overrides it | until reset |
| `unbreakable` | ground, deck, foundations | nothing | |

- Without `Strength`: `foundation` or `Unbreakable` is unbreakable, roles `pier`, `core` and `ring` are reinforced, everything else is normal. Glass and sign parts are always weak.
- A reinforced piece drops two `Cladding` blocks at 67 %, all of them at 33 %, and falls at 0. A floor tile with `SagsWith = <PieceId>` drops half a stud when that support goes.
- Supports are `pier` and `core` pieces. A storey, and all above, falls when under 40 % of its supports stand. The `ring` girder is a dark frame resting on the core and pillars of its storey; it holds the supports above, takes no damage and only falls with its storey. So a support above falls only in a storey fall, and a local fall stays local. Outer walls rest on the frame below them.
- Whole storeys fall only from 3:00 of a round, 120 s apart, one `tower` and two `building` structures a match. A hit that would bring a storey down too early, or over the quota, leaves the support at a tenth of its pool instead and marks the piece `Held` (dark chequer plate; hits glance off with pale sparks, as they do on the frame). Over the quota the structure gets `Held` too. `CanFall = false` never falls. `workspace.DestructionNoFallLimits` turns the timing and quota off (test places).
- A Burst grenade cuts a radius 5 hole in weak parts, puts 150 wear on normal ones (two on a spot open them) and takes 600 from one reinforced piece in line of sight. It only touches `MapStructure` pieces.
- An RPG makes one breach: in the nearest normal wall its blast can see, else a weak one. Its direct hit adds no wear to a wall. Aimed low (up to 7 over the wall's foot) on a flat wall at least 4 wide and 6 high, it clears a 4 x 6 doorway down to the foot (`Destruction/Breach`, numbers in `Config/Strength.rocket`). The wall piece's lowest block must therefore start at the floor.
- A blast also throws part of what it took out as rubble that stays lying until the round resets (`DestructionRubble`, pure rules in `Destruction/Debris`, numbers in `Config/Destruction.debris`): one or two big pieces that break once where they land, then medium and small ones. No physics: the server plans the landing, clients draw the arc. Small pieces have no collision; a solid one lies only where the wall stands behind it, never before an opening. Past the per-place and server limits the small and old ones fade first. These pieces are too small to hurt.
- **Jagged walls** (`Config/Destruction.jagged`; so far only the structure `R1/2`, the ground to third floor of one ring street front). A blast on a wall of a structure named in `walls` is planned in `Destruction/Jagged` and cut by `server/DestructionJagged`, over the whole stretch of wall struck, not piece by piece: a low hit (up to 8 over the foot) leaves a clear passage 5 wide and 7 high with teeth over it and columns of stumps beside it; the wall round the hole splits into slabs, blocks and cubes pushed out of line and shaded. A grenade that does not open the wall yet cracks it (blocks sink in and darken) instead of the painted patch. Broken faces and rubble keep the wall's own colour; slivers under `least` go. Its rubble is more, mixed, spread wider, lies until reset (up to 100 such pieces) and keeps the way through the passage clear. All of it is real parts made on the server, so every client and late joiner gets the same. An empty `walls` table switches it off. To use it elsewhere, add `StructureId`s: walls need `Role = wall`, a shared plane and `Storey`.
- A grenade on a wall leaves cracks; the second one on a normal wall opens a doorway from the floor, like a rocket.
- A player's cut is answered for by that player: what it brings down falls as theirs, and is settled before another player's cut is applied. A pane's breaker answers for the rubble it wakes.
- A structure may set `ContactSupport = true`: support is then followed block by block from the unbreakable pieces (`Destruction/Attach`), inside a piece and on into pieces that name it in `RestsOn`. Every breakable piece in it must name what carries it. `CutUnit` sets the step its holes are cut in (default 1; 2 on a big map). A `Stage` above `Config/Destruction.cityStage` leaves it whole, its `Mat = glass` parts breaking as panes. The curved city is at stage 1 (`cityStage = 1`): parts of its walls, two end rooms' floors and the foot bridge railings break, plaza-facing walls do not (`docs/MAP_SWEEP.md`).
- A reset replaces only the structures that were touched.
- `DestructionService.HitSupport` and `OnSupportLost` are the way in for anything else that hurts or watches supports.
- A map opts into the layout rules of `tools/destruction/check.luau` with `Reinforced = true` on the structure. It asserts that taking supports above costs 120,000 points or more, that nothing is left hanging after any two supports, that no two supports take a stair or a reinforced floor, and that every storey can be got into (open air only, climbing not checked). Rest those on the frame: the test block has a landing and two beams in its ring girder for this. Stairs that are a way up are `reinforced`. Control rooms are tagged `ControlRoom` and `RoomEntry` with a shared `RoomId`.

**Reading strength.** Reinforced: mid teal steel corners the full height, a 2-high steel foot and head, darker teal block faces; all flush. Normal: pale flat blocks. Weak: the palest panels and glass. The frame is the dark stone of the ground: nothing to shoot. Map layouts follow this.

A destroyed pillar leaves a bent bar of its core, so the corner does not seem to float; it goes when its storey falls. When a whole storey falls, the crushed storey breaks at once and no other section rests whole.

## A tower coming down (test place only, off in the match)

`lune run tower-place` builds `build/tower-city.rbxl`: TESSUM cut into 8 bands with jagged edges and 251 stepped chunks (the rest goes to rubble), G drops it, R rebuilds it (the lobby uprights can also be shot). The server writes `FallAt` and `TowerState` (Standing, Falling, Fallen) on the tower model; every machine poses the bands from the clock (`Destruction/TowerFall`), and the break into shards is a recording made once on a playtest server (`tests/tower/record/Recorder`, output `Destruction/TowerRecording`). The recorder drops each chunk as its welded solid parts, keeps a way through (`Config.lane`) and a ramp over (`Config.ramp`) clear, and the server's heap collision is those same parts. Record again after any change to the cut or the timings. `City.rbxm` is not changed, and nothing starts `TowerCollapse` in the match.

Not yet done: it moves 1512 parts and the heap is far too high and chunky; no holes in the uprights, no roof riding, no under-layer breach, no shake or sound; the killer's team rule is untested; no two-player test.

## Biggest risks: prototype these first

1. **Seeing through portals.** Roblox has no confirmed way to render a second camera view straight onto a surface. The usual approach is a `ViewportFrame` holding copies of the map, which has limited lighting and costs performance. Find out what looks good at a steady frame rate before designing maps around it. Fallback: a stylised, opaque portal surface.
2. **Portals and prediction.** Teleporting a predicted player at speed can cause visible corrections. Test it with simulated lag early.
3. **Shooting through portals.** Shots, sounds and hit direction must all use one shared piece of portal maths in `src/shared`.
4. **Fair hits under lag.** Other players appear slightly in the past, so the server judges a shot against player bodies where the shooter saw them (`Combat/Rewind.luau`, numbers in `Config/HitRewind.luau`). Walls and everything else are judged as they are now. See [game design](GAME_DESIGN.md#hits-under-lag-working-assumption).
