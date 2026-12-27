# Game design

## The idea

A voxel-based game: a fast first-person arena shooter where players place linked portals to flank, escape and carry momentum. Inspired by Splitgate 2, with our own name, world, art, weapons and maps.

## Pillars

Use these to settle arguments. If a feature doesn't serve one, cut it.

1. **Portals are the skill.** Good portal play beats good aim alone.
2. **Movement feels great** before any gun is fired.
3. **Fights are readable.** You always know what hit you and from where, even through a portal.
4. **It looks made, not assembled.** Custom models and one consistent style.

## Decided

| Question | Decision | Date |
|---|---|---|
| Is this a voxel game? | Yes: this is a voxel-based game | 2026-12-27 |
| Setting and art direction | A futuristic voxel megacity on two levels: daylight above, a rainy neon night below. See [art direction](ART_DIRECTION.md) | 2026-12-27 |
| Kind of map | A large map with objectives, Battlefield-like | 2026-12-27 |
| Team size | 15 v 15 | 2026-12-27 |
| Ground and buildings | Smooth rolling ground with blocky voxel buildings | 2026-12-27 |
| Where can portals go? | Only on designed spots | 2026-12-27 |
| What happens to broken pieces? | They stay solid, pile up as cover and stay for the whole match | 2026-12-27 |
| Does movement include wall running? | Yes. Its numbers belong to the movement lane | 2026-12-27 |
| Does falling rubble hurt players? | Yes, and it can kill. Damage grows with the size of the piece and how far it fell. No warning before a fall. No team damage. The player who caused the fall gets the kill and can be hurt by it | 2026-12-27 |
| Map setting | A large round, sunken corporate plaza ringed by colossal towers. Original design | 2026-12-27 |
| Levels of the city | Two. Above, a bright promenade in daylight with people. Below it, a dark, wet, neon under layer | 2026-12-27 |
| What do portal spots look like? | One recognisable gate structure, used for every spot and placed by a system players can learn | 2026-12-27 |
| How is cover made? | By the architecture (corners, levels, columns, arcades), not by loose obstacles | 2026-12-27 |
| Moving shuttles | Shuttles move on fixed routes, with portal spots on the underside | 2026-12-27 |
| Neon signs | Animated. Breaking any part of a sign switches the whole sign off | 2026-12-27 |
| Do buildings have interiors? | Buildings that players can reach do | 2026-12-27 |

These are decisions, not working features. `main` has an [example scene](CITY_EXAMPLE.md) that shows the style. It is not the game's map. The map exists only as a [greybox](MAP.md).

### Working assumptions of the map

The [greybox map](MAP.md) uses these. **Nobody has decided them.**

- Objectives A and C are on the upper level and B is below.
- There are 12 gate pairs.
- The glass roof over the middle starts closed. The greybox still has 12 of its 60 panes open.

### Proposed interfaces from the map work

Neither is final. The map carries both tags. The map's own server rules (`src/server/MapRules.server.luau`) read `PortalSurface` to open the wall behind each gate panel. The portal code reads a tag of its own, `PortalWall`, and only parts with it take portals; gate panels carry it.

- **For the portals lane:** a portal spot is a flat part tagged `PortalSurface`, with attributes for size, front and clear depth. Spots with `Moving = true` move on a server timetable, so a placed portal has to follow them (not built).
- **For the movement lane:** `WallRun` is the proposed tag for wall-run faces. The movement now on `main` runs on any upright surface and does not read it.

### Portal assumptions

The code uses these. **Nobody has decided them.** Each is open.

- Shots pass through everybody's portals (`ShotsThrough` in `src/shared/Config/Portals.luau`).
- A taken gate stays taken: the first portal keeps its place.
- Portals stay after their owner dies.
- Building interiors other than bases may have portal spots, where the map tags one.
- Gates 7 and 8 stay where they are, though shots through them reach the base doorways.

## Undecided

Agree on these as a team and record the answer here. Claude sessions must ask rather than assume.

| Question | Decision |
|---|---|
| Game name | |
| First game mode | |
| Map size and name | |
| Vehicles | |
| Time to kill | |
| Movement kit: slide, jetpack, sprint? | |
| Can you see and shoot through enemy portals? | |
| Classes and abilities, or equal starts with map pickups? | |
| Devices at launch: PC, console, mobile? | |
| Voxel size | |
| Are weapons voxel? | |
| Are characters voxel? | |
