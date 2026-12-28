# City example

A small rainy night scene that shows the style from [ART_DIRECTION](ART_DIRECTION.md): a plaza, decks, a highway, eight detailed buildings and a skyline, about 220 x 220 studs plus the distance.

**It is an example, not the final map.** Its layout is not a decision about gameplay, and nobody has approved the look yet. Use it to see how things are built, not as a finished standard.

## Open it

The game's place now holds the [game map](MAP.md) instead, so the scene has its own project file:

```
rojo build example.project.json -o build/example.rbxl    # open that in Studio
rojo serve example.project.json                          # optional live sync while editing
lune run place example.project.json                      # or: build/<worktree>-example.rbxl
lune run serve example.project.json                      # and live sync it on this worktree's port
```

Portals do not work here: they go only on walls tagged `PortalWall`, and this scene has none.

The scene is `Workspace.CityLook`. In Edit mode everything stands still. Press Play for traffic, the train, falling rain, ripples and flicker.

Fixed cameras are listed in `tools/look/plan.luau`. To stand in one, paste this into Studio's command bar (here: `plaza`):

```lua
local c = workspace.CurrentCamera; c.CameraType = Enum.CameraType.Scriptable; c.CFrame = CFrame.lookAt(Vector3.new(6, 5.5, 44), Vector3.new(-5, 36, -36)); c.FieldOfView = 74
```

Set `CameraType` back to `Fixed` to fly around again.

## Rebake it

```
lune run look
```

This rewrites `assets/maps/CityLook.rbxm` and prints parts and lights. It takes a few seconds, and the same code always gives the same file. If `rojo serve example.project.json` is running, Studio picks up the change.

- Never edit `CityLook.rbxm` or the parts in Studio: the next bake overwrites them.
- Commit the code and the baked file together. The file can't be merged, so after a conflict, merge the code and bake again.
- The bake stops above 20,000 parts, 60 lights or 8 lights with shadows. The scene now has 18,057 parts, 48 lights and 6 with shadows, so there is little room left.

## How it works

Code places boxes and lit rectangles in a **kit**. The bake turns the kits into Roblox parts, locked and anchored.

| File in `tools/look` | Does |
|---|---|
| `plan.luau` | Positions: buildings, roads, lamps, cameras |
| `palette.luau` | Every shared colour |
| `kit.luau` | The building blocks: `box`, `glow`, `voxels`, `panel`, `windows`, `light`, `haze`, `beam`, `rain`, `cable`, `railing` |
| `units/Towers.luau` | Buildings (details in `units/towerparts/`) |
| `units/Street.luau` | Ground, roads, shops, props (details in `units/StreetParts/`) |
| `units/Signs.luau` | Signs, their glow, and parked vehicles |
| `units/Air.luau` | Clouds, haze, rain, traffic, train, cables |
| `bake.luau` | Writes the model file |
| `blockout.luau` | Placeholder shapes, used only while a unit isn't finished |
| `measure.py` | Measures light and colour in a screenshot |

What moves in play is in `src/client/Ambient`, with its numbers in `src/shared/Config/Ambient.luau`. It finds things by folder name, such as `Vehicle 3` or `Beacons`, so keep those names.

North is -z, the plaza floor is y = 0, and a box is given by its lowest corner and its size.

## Add something

**A far building**

1. Add a `block(...)` line to `Plan.far`: name, position, size, base, top, wall colour, light colour, share of lit windows.
2. Add the same name to `LOOKS` in `units/towerparts/far.luau`, with a shape and a window pattern.

**A detailed building**

1. Add a `block(...)` line to `Plan.near`.
2. Write a function with exactly that name in `units/towerparts/near.luau`. Start from a similar one, but change its massing: neighbours shouldn't look alike.

**A sign**

1. Write a function in `units/Signs.luau`. Start with `kit:group("MySign")` so that everything in it shares one folder.
2. Get the wall with `wall(kit, "Corner", "+z")`. Then use `Parts.board` for the dark back, `Parts.sheet` or `Parts.tube` for the light, and `Parts.lamp` for the light it throws.
3. Call your function in `build` at the bottom.

**A prop**

1. Write a function in `units/StreetParts/Props.luau` with `kit:box`, `kit:glow` or `kit:voxels`.
2. Call it in the function at the bottom of the file, after a `kit:group(...)`.

Then bake, look at it in Studio, and check it against the guide. Don't use the `mirror` option: it is being removed.

## Known to be wrong

- **The puddles are fake.** They show mirrored copies of lights below the plaza. Our rule is real engine reflections only, so they are being replaced.
- **The look is not approved.** The plaza is too bright: in the latest captures 50% of the picture is dark, and the guide asks for at least 60%. The deck (66%) and aerial (67%) views are in range.
- **Players in the dark are untested.** The visibility test in the guide hasn't been done.
- **The sky and some haze drift towards violet**, which no light or sign may use (pink is for portal pads).
- **The plaza needs its own arrangement.** Its composition leans too much on one reference picture. Change that before any of it goes into a real map.
- **Signs can't be broken yet**, and most only flicker.
- **There are no portal spots, no interiors and no destruction** in this scene.
- **Speed is unmeasured.** There are about 34,000 lit rectangles on surfaces, and no frame rate has been taken on any device.
