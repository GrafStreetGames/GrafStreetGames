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
| Setting and art direction | A futuristic voxel megacity on a rainy night. See [art direction](ART_DIRECTION.md) | 2026-12-27 |
| Kind of map | A large map with objectives, Battlefield-like | 2026-12-27 |
| Ground and buildings | Smooth rolling ground with blocky voxel buildings | 2026-12-27 |
| Where can portals go? | Only on designed spots | 2026-12-27 |
| What happens to broken pieces? | They stay solid, pile up as cover and stay for the whole match | 2026-12-27 |
| Does movement include wall running? | Yes. Its numbers belong to the movement lane | 2026-12-27 |
| Does falling rubble hurt players? | Yes, and it can kill. Damage grows with the size of the piece and how far it fell. No warning before a fall. No team damage. The player who caused the fall gets the kill and can be hurt by it | 2026-12-27 |
| Map setting | A large round, sunken corporate plaza ringed by colossal towers, at night in rain. Original design | 2026-12-27 |
| Moving shuttles | Shuttles move on fixed routes, with portal spots on the underside | 2026-12-27 |
| Neon signs | Animated. Breaking any part of a sign switches the whole sign off | 2026-12-27 |
| Do buildings have interiors? | Buildings that players can reach do | 2026-12-27 |
| Loadouts | Players have loadouts, modelled on the structure of Voxel Wars (its structure only: our own names, models, sounds and UI) | 2026-12-27 |

These are decisions, not working features. `main` has an [example scene](CITY_EXAMPLE.md) that shows the style. It is not the game's map, which doesn't exist yet.

### Proposed interfaces from the map work

Neither is final or built.

- **For the portals lane:** a portal spot is a flat part tagged `PortalSurface`, with attributes for size, front and clear depth. Spots with `Moving = true` move on a server timetable, so a placed portal has to follow them.
- **For the movement lane:** `WallRun` is the proposed tag for wall-run faces.

## Working assumptions: loadouts

Nobody has confirmed these. They are what the code does until the team decides; the numbers are in `src/shared/Config/Loadout.luau`.

- A kit is one primary (Relay, Zip, Breaker, Vesper or Cadence) and one sidearm (Beacon). Portals and jetpack are not part of it: everyone has them.
- New players spawn with Relay, Beacon and Burst, with no forced menu. B (D-pad down on a gamepad) opens the loadout menu.
- A change applies at the next spawn. It also applies at once within 15 seconds of spawning, within 40 studs of the spawn, before the player has shot, used a gadget, been hurt or used a portal.
- No unlocks, shop, attachments or streaks: everything is open.
- Reserve ammo never runs out, because two weapons and no pickups would run dry.
- The choice lasts until the player leaves. Nothing is saved.
- One gadget of two, on C (D-pad up): Burst, a bouncing grenade (does not travel through portals, never hurts its thrower), or Barrier, low cover that stands for 12 s, one per player. The 15 s free swap only starts counting once the player has walked 6 studs from the spawn. The sidearm has one choice, so it is shown and cannot be opened.

## Undecided

Agree on these as a team and record the answer here. Claude sessions must ask rather than assume.

| Question | Decision |
|---|---|
| Game name | |
| Team size and players per server | |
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
