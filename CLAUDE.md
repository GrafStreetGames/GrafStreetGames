# GrafStreetGames

Fast voxel-based arena shooter with portals, in Roblox. Four developers work at once, each often with several Claude sessions. The quality bar is high: custom models, crisp feel, no placeholder work presented as finished.

Design around voxels: worlds, models and any destruction (the ground is smooth).

For any visual work (maps, models, props, weapons, characters, effects, UI), read `docs/ART_DIRECTION.md` first. It is the only style guide. `docs/CITY_EXAMPLE.md` explains the example scene built in that style (not the final map).

## Always work in a worktree

Never edit or commit in the main clone. One task = one worktree = one branch = one PR.

```
lune run worktree <lane> <short-name>        # lanes: movement portals combat world infra
cd .worktrees/<lane>-<short-name>
lune run worktree done <lane> <short-name>   # after the PR merges, from the main clone
```

- Before the first edit, run `git branch --show-current`. If it says `main`, stop and make a worktree.
- Only touch files in your own worktree. Never clean up, stash, reset or remove someone else's.
- Never force-push a shared branch, and never push to `main`. Open a PR.
- Stay in your lane's files. For shared files, follow `docs/WORKFLOW.md`.
- Get the latest `main` before starting a task, before opening a PR, and whenever you need something a teammate just merged. Commit your work, then `git fetch origin` and `git rebase origin/main` (if the branch is already pushed, `git merge origin/main`, so no force-push is needed). Re-read `CLAUDE.md` and any docs that changed.
- In the main clone, the command is `git pull --ff-only`.

## Commands

| Command | Does |
|---|---|
| `lune run check` | Everything CI checks. Run it before every push |
| `lune run place [project]` | Builds `build/<worktree>.rbxl` to open in Studio, or `build/<worktree>-<project>.rbxl` |
| `lune run serve [project] [port]` | Live-syncs this worktree into Studio on its own port |
| `lune run look` | Rebakes the example city into `assets/maps/CityLook.rbxm` |

## Files are the truth, Studio is a preview

- Edit scripts as files in `src/`. Don't use Studio's `multi_edit` on synced scripts: Rojo overwrites it and git never sees it.
- Models made in Studio only count once saved as `.rbxm` in `assets/`.
- Several Studio windows may be open. Call `list_roblox_studios` first and use the one **named after your worktree**. If none matches, ask. Never guess.
- Don't publish places, upload assets or change experience settings unless the user asked for it in this session. Uploads are permanent.

## Writing Roblox code

Roblox changes faster than model training. Before writing engine code, call the Studio MCP's `list_roblox_skills` and `get_best_practices`, and load what fits. Our standing choices are in `docs/ARCHITECTURE.md`.

- `--!strict` in every file. Tabs, formatted by StyLua.
- Tuning numbers go in `src/shared/Config`, not inside logic.
- Gameplay only runs in `src/simulation`. Read its `CLAUDE.md` first.

## Honest reporting

- Say what was tested and how. A solo playtest does not test networking.
- Label placeholders as placeholders, in the PR and in the file name (`_greybox`).
- Don't invent design decisions. `docs/GAME_DESIGN.md` lists what's undecided: ask.

## This repo is public

No secrets, keys, cookies or personal details, ever. We're inspired by Splitgate 2 and, for the look, Cloudpunk, but ship original work: never copy their (or any game's) names, maps, models, sounds, logos or UI.
