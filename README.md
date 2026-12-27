# GrafStreetGames

A fast arena shooter with portals, built in Roblox by a team of four. Early setup stage: no gameplay yet.

**New here?** Follow [docs/SETUP.md](docs/SETUP.md), then read [docs/WORKFLOW.md](docs/WORKFLOW.md).

| Doc | What it covers |
|---|---|
| [SETUP](docs/SETUP.md) | Getting a machine ready |
| [WORKFLOW](docs/WORKFLOW.md) | Worktrees, lanes, pull requests, shared files |
| [GAME_DESIGN](docs/GAME_DESIGN.md) | What we're making, and what's still undecided |
| [ARCHITECTURE](docs/ARCHITECTURE.md) | Where code goes and the networking model |
| [ART_DIRECTION](docs/ART_DIRECTION.md) | The style guide: read before any visual work |
| [MAP](docs/MAP.md) | The game map (greybox): layout, tags, how to rebuild and test it |
| [CITY_EXAMPLE](docs/CITY_EXAMPLE.md) | An example scene in that style: open it, change it, rebake it |
| [ART_PIPELINE](docs/ART_PIPELINE.md) | Custom models: style, budgets, import steps |
| [CLAUDE.md](CLAUDE.md) | Rules for Claude Code sessions |

```
src/simulation   gameplay that runs on client and server (movement, portals, combat)
src/shared       config, types and pure helpers used everywhere
src/client       UI, camera, effects, audio
src/server       matches, teams, data
assets/          Roblox models (.rbxm), one file per asset
art/             source files (Blender, Sculta, textures)
lune/            project commands
tools/look/      generator for the example city
tools/city/      plan and checks of the game map
```
