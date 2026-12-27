# Art pipeline

Goal: original models that look like they belong to one game.

## Before modelling

Agree on a one-page style guide: palette, materials, shape language, and reference images we have the right to use. Until then, make greyboxes only.

## Steps

1. **Greybox** the asset at the right size and test it in game. Name it `Thing_greybox`.
2. **Model** it. Blender for characters and organic shapes; Sculta suits hard-edged props, weapons and buildings, and its text files review well in git.
3. **Save the source** in `art/<category>/`.
4. **Export** GLB (or FBX with textures embedded), with transforms applied.
5. **Import** with Studio's 3D Importer, or the MCP skill `rbx-import-asset`. Upload to the **team's Roblox group** so everyone can use it. Uploads are permanent, so check first.
6. **Check in Studio:** scale (1 stud ≈ 0.28 m; GLB files often arrive too small), rotation, colours, collision, anchoring.
7. **Save** as `assets/<category>/<Name>.rbxm` and open a PR with a screenshot.

## Budgets

Roblox's hard limit is 20,000 triangles per mesh. The rest are starting targets; adjust them once we've profiled on real devices.

| Asset | Triangles |
|---|---|
| First-person weapon | up to 15,000 |
| Weapon held by others | up to 4,000 |
| Hero prop | up to 5,000 |
| Small prop | up to 1,000 |

- Reuse materials and modular map pieces.
- Use simple collision shapes. Players and shots should never catch on decoration.

## Ready to merge

- Matches the style guide and reads clearly at fighting distance
- No holes, flipped faces or stretched textures
- Original, or listed in `assets/CREDITS.md` with its licence
- Seen in game under the map's lighting, not just in Blender
