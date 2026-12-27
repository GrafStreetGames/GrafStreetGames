# src/simulation: predicted gameplay

This code runs on the client **and** the server, and the client re-runs it after a misprediction. Load the Studio MCP skill `rbx-server-authority` before writing any of it, and start from its templates.

- One entry module makes the only `RunService:BindToSimulation()` call. Each lane owns its own group module (`Movement`, `Portals`, `Combat`), so lanes don't collide.
- State that changes during play lives in **attributes** on the HumanoidRootPart (or the object itself), never in Luau variables or on the Player. Prefix names with the mechanic: `DashReadyAt`.
- Input comes only from `InputAction:GetState()`. Validate it: clients control it.
- Use `time()`. Never `os.clock`, `tick`, unseeded `Random`, `task.wait`, `WaitForChild` or `task.delay`.
- Never fire remotes, destroy instances, write `Humanoid.Health`, or play sounds and effects here. Write an attribute and let `src/client` or a server `PostSimulation` handler react.
- Skip instances whose `GetPredictionStatus` is `None`.
- Kills, deaths and scores are decided on the server only.

Test with 2+ players and simulated lag (`rbx-network-simulator` skill), not just solo.
