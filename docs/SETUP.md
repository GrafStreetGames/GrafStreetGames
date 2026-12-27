# Setup

1. **Install** [Git](https://git-scm.com), [Git LFS](https://git-lfs.com), [Rokit](https://github.com/rojo-rbx/rokit) and [Roblox Studio](https://create.roblox.com). Blender is only needed for art.
2. **Clone and install the pinned tools:**
   ```
   git clone https://github.com/GrafStreetGames/GrafStreetGames.git
   cd GrafStreetGames
   rokit install
   lune run setup
   ```
   `setup` turns on Git LFS, installs Rojo's Studio plugin, and adds a hook that blocks commits on `main`.
3. **Check it works:** `lune run check` should end with "All checks passed."

## Claude Code

**Roblox Studio MCP.** In Studio: Assistant > … > Manage MCP Servers > **Enable Studio as MCP server**, then choose Claude Code under Quick connect. Or on Windows, from Command Prompt:

```
claude mcp add --scope user Roblox_Studio -- cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat
```

**Sculta** (3D modelling, formerly called Forma). Use the path to your clone; it can only touch files inside it, worktrees included.

```
# Windows
claude mcp add --scope user sculta -- cmd /c npx -y -p sculta-3d@0.5.1 sculta-mcp --root C:\path\to\GrafStreetGames
# macOS
claude mcp add --scope user sculta -- npx -y -p sculta-3d@0.5.1 sculta-mcp --root /path/to/GrafStreetGames
```

Restart Claude Code afterwards.

## Daily use

```
lune run worktree portals placement     # new worktree and branch from the latest main
cd .worktrees/portals-placement
lune run place                          # then open build/portals-placement.rbxl in Studio
lune run serve                          # then connect the Rojo plugin to the port it prints
claude
```
