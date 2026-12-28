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
| Levels of the city | Two. Above, a bright promenade in daylight, with no civilians (2026-12-27: removed at the owner's order). Below it, a dark, wet, neon under layer | 2026-12-27 |
| What do portal spots look like? | One recognisable gate structure, used for every spot and placed by a system players can learn | 2026-12-27 |
| How is cover made? | By the architecture (corners, levels, columns, arcades), not by loose obstacles | 2026-12-27 |
| Moving shuttles | Shuttles move on fixed routes, with portal spots on the underside | 2026-12-27 |
| Neon signs | Animated. Breaking any part of a sign switches the whole sign off | 2026-12-27 |
| Do buildings have interiors? | Buildings that players can reach do | 2026-12-27 |
| Loadouts | Players have loadouts, modelled on the structure of Voxel Wars (its structure only: our own names, models, sounds and UI) | 2026-12-27 |
| Are enemies outlined? | By default, enemies you can see have a thin outline. Never through walls, floors or rubble dust. Switch: `EnemyOutline` in `src/shared/Config/Match.luau` | 2026-12-27 |
| Do portals close when their owner dies? | By default, yes, and when the owner leaves. A pair someone is passing through waits for them, at most 1 s. Switch: `CloseOnOwnerDeath` in `src/shared/Config/Portals.luau` | 2026-12-27 |
| How does a team score? | By holding the open objectives. The first to 600 wins | 2026-12-27 |
| How many objectives are open at once on the curved city? | Three of its five (15 v 15: five spread people too thin) | 2026-12-27 |
| Is there spawn protection? | Yes, short, and it ends when you shoot | 2026-12-27 |
| Which city is the map? | The curved city ([MAP_SWEEP](MAP_SWEEP.md)) is the default. The old city stays in `old-city.project.json` | 2026-12-27 |
| What happens when the warm-up ends? | Everyone goes back to their base and portals close (`ReloadAtLive` in `src/shared/Config/Match.luau`) | 2026-12-27 |

These are decisions, not working features. `main` has an [example scene](CITY_EXAMPLE.md) that shows the style. It is not the game's map. The map exists only as a [greybox](MAP_SWEEP.md).

### Working assumptions of the map

The [greybox map](MAP.md) uses these. **Nobody has decided them.**

- Objectives A and C are on the upper level and B is below.
- There are 12 gate pairs.
- The glass roof over the middle starts closed. The greybox still has 12 of its 60 panes open.

### The match (working assumption)

`src/server/Match` runs a conquest-style match so the map can be played. Apart from what [Decided](#decided) lists (A, B and C, 600 points, short spawn protection, the enemy outline), **nobody has decided any of this**, and every number is in `src/shared/Config/Match.luau`.

- Two teams, North and South, up to 15 each, assigned automatically. No team damage.
- **Which three, and when (assumption; only the number is decided):** the sets are {A, B, C} and {D, B, E}, so that the twin points open together and B, in the middle, is always open. A match starts with {A, B, C} and changes set every 5 minutes of play, announced 30 s before. A point that closes loses its owner and progress and gives no score; B keeps both. Sets, interval and warning are `Rotation` in `src/shared/Config/Maps/SweepMatch.luau`. The old city has no rotation: A, B and C stay open.
- Stand in an open objective to capture it. Both teams inside: contested, nothing moves. More players capture faster, up to four (10 s alone, 5 s with four). An enemy objective goes neutral first.
- One point per held objective every 2 s, up to 600, with a 15 minute limit. Kills give no points. If both teams pass 600 at once, more points win (both show 600). Draws are possible: equal points when time runs out or at 600.
- 30 s warm-up, 15 s end screen, then a clean reset: scores, objectives, numbers, portals and characters.
- Respawn after 5 s at your own base. Protection for 3 s, ending at your first shot, gadget use, portal trip or 70 studs from the spawn.
- A team two players ahead for 10 s gives up its next player to die.
- A death within 8 s of being hit counts for that attacker.

Interface for the death-screen menu: the match owns death, respawn time and a small card (`MatchDeathCard`, `DisplayOrder` 5, 420 x 72 at the bottom centre). The menu may read the player's `RespawnAt` (server time, 0 while alive) and `ReplicatedStorage.MatchState`'s `Phase`. The top centre of the screen belongs to the match bar. On touch the menu's button takes the top right corner; on a screen too narrow for both, the bar starts 80 down (`TopBar.touchY`). The loadout menu fits itself above the card (on a short screen without its large preview), and the desktop loadout button moves up over it.

**Server size:** 15 v 15 needs a maximum of 30 players in the published place's settings. It is not set yet (a local place reports 12), and only a person with access to the experience can change it.

Open questions, with the default in use:

| Question | Default |
|---|---|
| First mode and length | Conquest, 15 min |
| Points for kills | None |
| Respawn time, and spawning at held objectives | 5 s; not built |
| Team names and colours | North blue, South orange, the same for everyone |
| Teammate markers through walls | Yes |
| Moving players to balance; choosing a team or staying with a party | Moved; not built |
| Overtime on a draw | None |
| May enemies enter your base? | Yes |

### Hits under lag (working assumption)

The server favours the shooter: a hit is judged against where the other player was on the shooter's screen. **Nobody has decided any of this**; the numbers are in `src/shared/Config/HitRewind.luau`.

| Question | Default |
|---|---|
| Favour the shooter, and for how long at most | Yes, 0.37 s (0.30, plus the 0.07 s later that others are now drawn; about 0.23 s at no ping, estimated). Someone can be hit that long after reaching cover: 10 studs at a walk, 15 at a sprint |
| Lead a moving player for bullet flight | Yes. Bullets still take time to arrive |
| Hit someone who has just gone through a portal | No |
| A barrier or wall that stands now stops a shot aimed before it stood | Yes |
| Rewind for Burst grenades | No |

### Proposed interfaces from the map work

Neither is final. The map carries both tags. The map's own server rules (`src/server/MapRules.server.luau`) read `PortalSurface` to open the wall behind each gate panel. The portal code reads a tag of its own, `PortalWall`, and only parts with it take portals; gate panels carry it.

- **For the portals lane:** a portal spot is a flat part tagged `PortalSurface`, with attributes for size, front and clear depth. Spots with `Moving = true` move on a server timetable, so a placed portal has to follow them (not built).
- **For the movement lane:** `WallRun` is the proposed tag for wall-run faces. The movement now on `main` runs on any upright surface and does not read it.

### Portal assumptions

The code uses these. **Nobody has decided them.** Each is open.

- Shots pass through everybody's portals (`ShotsThrough` in `src/shared/Config/Portals.luau`).
- A taken gate stays taken: the first portal keeps its place.
- Building interiors other than bases may have portal spots, where the map tags one.
- Gates 7 and 8 stay where they are, though shots through them reach the base doorways.

## Working assumptions: how hard buildings are to take down

The owner asked for reinforced parts so that buildings are hard to take down. The numbers and these defaults are **not confirmed** (see [Architecture](ARCHITECTURE.md#strength-classes)); none of it is in the city yet, only in the destruction test place (`lune run destruction-place`).

- A full team takes a building down in about three minutes; one player needs over half an hour.
- At most one tower and two smaller buildings fall per match.
- A building that holds an objective never falls whole.
- Players cannot reinforce walls themselves.

## Working assumptions: loadouts

Nobody has confirmed these. They are what the code does until the team decides; the numbers are in `src/shared/Config/Loadout.luau`.

- A kit is one primary (Relay, Zip, Breaker, Vesper or Cadence) one sidearm (Beacon) and one gadget. Portals and jetpack are not part of it: everyone has them.
- New players spawn with Relay, Beacon and Burst, with no forced menu. B (D-pad down on a gamepad) opens the loadout menu.
- A change applies at the next spawn. It also applies at once within 15 seconds of spawning, within 40 studs of the spawn, before the player has shot, used a gadget, been hurt or used a portal. The 15 s only start counting once the player has walked 6 studs from the spawn.
- No unlocks, shop, attachments or streaks: everything is open.
- Reserve ammo never runs out, because two weapons and no pickups would run dry.
- The choice lasts until the player leaves. Nothing is saved.
- A menu left open while dead closes when the new life starts.
- One gadget of two, on C (D-pad up): Burst, a bouncing grenade (does not travel through portals, never hurts its thrower), or Barrier, low cover that stands for 12 s, one per player. The sidearm has one choice, so it is shown and cannot be opened.

## Undecided

Agree on these as a team and record the answer here. Claude sessions must ask rather than assume.

| Question | Decision |
|---|---|
| Game name | |
| First game mode | Not decided. A conquest-style [working assumption](#the-match-working-assumption) is in use |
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
