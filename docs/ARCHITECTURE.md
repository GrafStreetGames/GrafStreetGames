# Architecture

Folders sync into Studio through Rojo (`default.project.json`):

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

## Portal sheets

Every part tagged `PortalWall` shows a sheet, drawn only on the client (`src/client/Effects/PortalSheets`, numbers in `Config/PortalSurface.luau`). It follows a part that moves and works on any face, down included. It has no collision or queries.

- **Texture:** one `EditableImage` of liquid bands redrawn a quarter a frame, shared by every sheet, plus one on a faster clock for the sheet aimed at. `STYLE` picks `Smooth` (default: small cells, rounded bands) or `Blocks` (large voxels, not used).
- **Relief:** far sheets of one size share a few moving `EditableMesh`es; the nearest few, the one aimed at and those with portals get their own.
- **A portal opens in the sheet** (`Grid.flow`): a wave from the hit, the points parted to the oval, the bands bent round the rim, and a second see-through mesh with a colour per point that takes on the portal's blue or orange. The portal's own outline and fill are in `src/client/Portals/PortalEnergy.luau`.
- **A published game needs "Allow Mesh / Image APIs"** (Game Settings, Security). Without it, or when memory runs out, the wall is painted pink with drifting bands.

## A tower coming down (test place only, off in the match)

`lune run tower-place` builds `build/tower-city.rbxl`: TESSUM cut into 8 bands and 189 shards, G drops it, R rebuilds it (the lobby uprights can also be shot). The server writes `FallAt` and `TowerState` (Standing, Falling, Fallen) on the tower model; every machine poses the bands from the clock (`Destruction/TowerFall`), and the break into shards is a recording made once on a playtest server (`tests/tower/record/Recorder`, output `Destruction/TowerRecording`). Record again after any change to the cut or the timings. `City.rbxm` is not changed, and nothing starts `TowerCollapse` in the match.

Not yet done: it moves 1512 parts and the heap is far too high and chunky; no holes in the uprights, no roof riding, no under-layer breach, no shake or sound; the killer's team rule is untested; no two-player test.

## Biggest risks: prototype these first

1. **Seeing through portals.** Roblox has no confirmed way to render a second camera view straight onto a surface. The usual approach is a `ViewportFrame` holding copies of the map, which has limited lighting and costs performance. Find out what looks good at a steady frame rate before designing maps around it. Fallback: a stylised, opaque portal surface.
2. **Portals and prediction.** Teleporting a predicted player at speed can cause visible corrections. Test it with simulated lag early.
3. **Shooting through portals.** Shots, sounds and hit direction must all use one shared piece of portal maths in `src/shared`.
4. **Fair hits under lag.** Other players appear slightly in the past, so the server judges a shot against player bodies where the shooter saw them (`Combat/Rewind.luau`, numbers in `Config/HitRewind.luau`). Walls and everything else are judged as they are now. See [game design](GAME_DESIGN.md#hits-under-lag-working-assumption).
