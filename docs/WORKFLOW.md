# Working in parallel

Four people and many Claude sessions share this repo. Worktrees keep tasks apart on disk, lanes keep them apart in the code, and small PRs keep `main` moving.

## Worktrees

Each task gets its own folder in `.worktrees/`, with its own branch, place file, Studio window and sync port. Nothing is shared except git history, so you can run several tasks at once.

- Start: `lune run worktree <lane> <short-name>`
- Finish, after merging: `lune run worktree done <lane> <short-name>`. Run it from the main clone. It refuses if you have uncommitted work.
- Keep the main clone on `main` and use it only for `git pull`.

## Lanes

Claim a lane by putting your GitHub name in the table, in a PR. Anyone can work anywhere after checking with the lane's owner.

| Lane | Covers | Owner |
|---|---|---|
| `movement` | Running, jumping, jetpack, camera and input feel | unclaimed |
| `portals` | Placing, travelling through and seeing through portals | unclaimed |
| `combat` | Weapons, hits, health, networking and lag testing | unclaimed |
| `world` | Maps, models, UI, audio, game modes | unclaimed |
| `infra` | Tooling, CI, docs | everyone |

## Shared files

These affect every lane, so they cause most conflicts:

`default.project.json` · `rokit.toml` · `src/shared/**` (except your lane's own config file) · the simulation entry module · `CLAUDE.md` · `docs/**`

1. Say what you're changing in the team chat.
2. Put it in its own small PR and merge that first.
3. Everyone gets the latest `main`, then builds on it.

When two lanes need each other, agree on the function names and types first and merge those alone. Then both sides can work at once.

Give each lane its own config file (`src/shared/Config/Movement.luau`) and each weapon or map its own file. Fewer shared files means fewer conflicts.

## Pull requests

- Aim for under a day of work. Unfinished features can merge if they're switched off.
- Bring in the latest `origin/main` before opening the PR (rebase, or merge if already pushed).
- The automatic check (CI) must pass. No approval is needed, in any lane. Agents turn on `gh pr merge --squash --auto` themselves as soon as they open a PR, and it merges once the check passes. The branch is then deleted.
- To hold a PR back, make it a draft or comment that it should wait.
- If `main` breaks, fixing or reverting it comes before anything else.

## Binary files

`.rbxm`, `.blend` and textures can't be merged. Announce which asset you're editing, and keep one asset per file.
