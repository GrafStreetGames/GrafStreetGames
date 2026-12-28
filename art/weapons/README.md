# Combat weapons

Edit the six named Sculta scenes here. The greybox files belong to the earlier prototype. Run `lune run art/weapons/forge` from the repository root with Sculta 0.5.1 on PATH or set `SCULTA` to the executable. The build emits GLBs under `build` and Roblox models under `assets/weapons`. Commit both the scene changes and rebuilt Roblox models.

## Geometry

The grip is at the origin. Sculta +X points down the barrel, +Y points left and +Z points up. Forty authoring units equal one stud. Keep the four pin comments for the muzzle, sight, support hand and magazine hand.

Use one named solid per line ending in a normalized RGB color. A name such as `B_Action_Metal_Pump_023` identifies the following properties.

- B includes the part in both fallback rigs. D adds first-person detail.
- Static, Action and Magazine group triangles for animation.
- Metal, SmoothPlastic and Neon select fallback materials.
- Grip and Neon geometry stays native. Use unrotated boxes for these. Cell1 through Cell5 display the remaining charge. Pump selects the shotgun action.
- Use a unique numeric suffix.

## Style budget

Build each silhouette from chamfered boxes and octagons. Cluster smaller details around functional parts and leave broad panels clear. Use up to four base colours (body, dark, bare metal for the bolt, one accent) plus the five orange charge cells.

- Each first-person model allows up to 48 shapes and 2,200 triangles, including the grip and five charge cells. Keep the `_Field` fallback at 13 parts or fewer.
- Use one bevel segment. `forge` lights the chamfers of shapes that have a `bevel`: strongly on `Metal`, faintly on `SmoothPlastic`.
- Nothing may show inside the sight window when aimed, including parts that run forward from the sight.
- Set `color(...)` as the source value: `Metal` is brightened by the build, `SmoothPlastic` is kept exactly.

`lune run tests/WeaponArt.luau` checks the budget, the attach points, the required part names, that no static shape floats, that the pump and bolts clear the magazine and that the Vesper muzzle stays low behind the scope lip.

## Runtime checks

The client reads the triangulated surfaces, preserves their normals and colors, then freezes each mesh before starting the next. Both local and remote instances share the same rendered geometry. The lower-detail parts remain available if mesh creation fails. Check that the published experience permits the mesh APIs before release.

In Studio Play, cycle slots 1 through 6 and inspect `CurrentCamera.CombatViewmodel`. Each weapon should have ScultaStatic, ScultaAction and ScultaMagazine MeshParts. Check the sight at full aim, observe the bolt or pump during fire, reload and confirm that the support hand and magazine move together. Check client logs for any "Keeping weapon proxy" warning.
