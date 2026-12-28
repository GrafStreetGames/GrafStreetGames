# Arena movement specification

> **Surface handling.** A wall run aims for 0.42 studs of clearance beyond the root half-width. A missed side probe needs matching support 0.55 studs ahead and behind to bridge a seam. A forward obstruction must continue out from the wall to qualify as a corner. Otherwise the runner loses the incoming velocity component and drops. All obstacles retain their normal physics.
>
> Holding Ctrl while accelerating into sprint can queue a slide up to 0.15 seconds early. A continuing slide tolerates small upward bumps with walkable ground within 0.36 studs of the soles. On exit, continuing straight blends back to running speed over 0.16 seconds. Releasing movement or reversing still brakes normally.

> **Wall-run feel and firm movement, 2026-12-27.** This supersedes the wall numbers below. Values live in `MovementConfig` and `WallRunEffects`. Practice lane: `lune run wallrun_greybox` builds `build/wallrun-feel.rbxl` with `WallRunLane_greybox` beside the firing range.
>
> - A first run ramps from the speed it was entered with to 48 studs/s over 0.6 s, lifts at up to 12, then sags under 14 to 30 studs/s² (more the longer it lasts), capped at 14 down. It lasts 1.5 s. A fresh run needs the feet 2 studs off the floor. Holding slide refuses or drops a run.
> - The kick turns toward the look, from 26 out up to 75 degrees from the wall. It redirects speed; the only speed it adds is the push out from the wall, and a kick never leaves faster than a full chain can (about 58.1) or than it arrived, so close walls cannot pump speed. Looking into the wall, or without a look, gives 26 out and 44 up. It stays available 0.22 s after the wall ends, and that stretch falls at half weight (not after a strafe-off or slide). A look turned past sideways before the kick goes out at the full 75 degrees with the run's speed.
> - Each kick since landing adds 3 to the next run (cap 52). A run of 0.25 s earns another kick past the limit of two. From the third kick on, lift fades by 15% a kick down to none, so two close walls cannot be climbed forever (offline: peak about 55 studs, about 80 with a full jetpack; the cap is provisional until the map needs one). The same face is still refused. Mid run, holding forward while turning the view up to about 75 degrees off the wall keeps the run, so the kick can be aimed. Strafing away still drops it.
> - A held jetpack with fuel is never taken over by a run. An inner corner carries 85% of the speed onto the new face, before contact and with forward still held, and keeps the old deadline. A run takes its direction from the keys, never from a bounce. A new run needs 4 studs of wall ahead, so posts do not grab. A first catch (no kick yet) is refused while steering more than about 3 degrees off the wall or drifting off it, and keeps 95% of its speed when it arrives within about 45 degrees of parallel, easing to 75% at about 65 degrees. It also needs the view at least 0.3 along the run (about 72 degrees), so backing or strafing past a wall does not catch.
> - Holding slide at touchdown, or pressing it up to 0.15 s before, with at least 28 studs/s starts a slide one step after landing, without the ground braking in between. Such a slide only tops speed up to 53 (a sprint slide), so hops cannot pump to the 64 cap, and the 0.35 s slide cooldown still applies. A tap already let go still slides for 0.35 s. This replaces the older rule that a landing waits for the next press. Only a kick, a landing or jet fuel buys a new run timer: another face without one gets the time left. Character parts have no friction, so a wall does not drag.
> - Ordinary airtime (a plain jump or a ledge) accelerates and brakes at 220 studs/s², so nothing drifts. Momentum from a wall run, wall kick, slide, jetpack, portal exit or any speed above 42 keeps its speed with no braking and can be turned (125 studs/s² sideways, no speed added). `MovePlain` on the Humanoid records which, beside `MoveWallChain` (the root has no attribute budget left).
> - One opening jetpack boost per airtime, and each relight burns 0.05 s of extra fuel, so tapping cannot out-climb holding (about 43 studs held on a full tank). Not changed: a tank that just clears one 30 stud level would be about 60 to 65 fuel (1.2 to 1.3 s of thrust), which reads as one hop up a floor with nothing left for a save.
> - Feedback: 7 degree bank and 7 to 10 extra FOV (less while aiming), a 0.25 stud contact dip, the free hand on a wall to the left, chips and sparks (higher and further ahead for a wall on the right, where the weapon also knocks it once), and sound slots for the loop, contact, step (one per 9 studs) and kick with no audio yet. The extra FOV holds between the walls of a chain until landing. The local attribute `CameraMotion` (0 to 1) scales the camera moves. No settings menu exposes it.
> - Ground acceleration and braking are 400 and 450 (were 225 and 255), so a sprint stops in about a tenth of a second.
> - The movement force now walks the body on the ground as well; the GroundController only holds it up, so no old direction lingers (the controller took over half a second to forget one). For 0.2 s after the wished direction jumps by more than 20 degrees, the velocity turns at 660 degrees/s and keeps its speed: a 90 degree change takes 0.15 s. Otherwise the velocity moves straight to the wished one at 400 or 450 studs/s², so a wall takes its share of a push. Sharper than 135 degrees brakes through zero. This replaces "Use GroundController for ordinary walking" in the physics contract below.

> **First-person motion playtest.** In `city-motion-v2.rbxl`, first-person arms and weapons follow stride, wall side, slide, flight, mantle and landing. Aiming removes gait offsets. Slide from sprint at 41 studs/s to enter at 53 with 12 studs/s of added speed. On flat ground the ideal speed after half a second is 43. The slide lasts up to 1.05 s and has a 0.35 s cooldown. A speed-dependent field of view adds up to 8 degrees.

> **City movement tuning.** The combined playtest in `build/city-velocity.rbxl` uses 27 walk, 41 sprint and 44 wall-run speed. Ground acceleration and braking are 225 and 255, air acceleration is 56, and mantle speed is 27. Wall bank reverses with the contact side. Holding Space after a jump engages the jet after 0.14 s. The first 0.12 s targets 28 studs/s upward at 270 studs/s², then sustained flight targets 19 at 180. Fuel capacity, drain and ground recovery are unchanged. These settings supersede the earlier playtest values below.

> **Wall-running revision.** Start in the orange lane in `build/movement-wallrun.rbxl`. Jump beside either wall and keep moving along it. At 8 studs/s of parallel motion the run engages automatically. It accelerates toward 38 studs/s, eases the fall, and lasts up to 1.5 s per face without jet fuel. Release movement or steer away to detach. A fresh Space press jumps off, preserving forward momentum and targeting 26 outward and 44 upward. The jump stays available for 0.10 s after contact ends. Keep the two-jump limit and same-face rejection. MoveRunNormal, MoveRunUntil and MoveWallSeenUntil track the run for replay. The mantle steps are now left of spawn.

> **M4 playtest revision.** Jump and coyote time take priority. A fresh airborne Space press while moving into a clear ledge starts a mantle. Otherwise a nearby eligible wall gives a wall jump. Space without a traversal target controls the jetpack. Holding Space never grabs a new ledge or wall. Release and press again to fly after a traversal move.
>
> Mantles use a fixed landing target measured on entry, force-driven lift and forward movement, a 0.55 s timeout and 0.70 s cooldown. The top must be 0.65–6.5 studs above the feet with landing support and clearance. Neither traversal action spends fuel. Test with `lune run movement`, `lune run check`, then `lune run traversal_greybox`.

> **M3 playtest revision, 2026-12-27.** This supersedes the C/E bindings and discrete burst rules, tuning, and acceptance tests below and in the original plan. Either Ctrl key slides. Tap Space to jump or keep holding for thrust after 0.16 s. Pressing Space again in the air engages immediately after ground and coyote jump priority. Releasing Space cuts thrust. Keep normal air steering and landing jump buffering. Use Jump bit 1 and Slide bit 2 only.
>
> The Jetpack state uses continuous force toward 16 studs/s upward with 120 studs/s² net acceleration. A 100-unit tank drains at 50/s in powered flight, stays unchanged in free fall, and refills at 40/s on the ground. Use MoveFuel, MoveJetArmed and MoveJetReadyAt in place of the burst ledger. Holding Space across respawn must require release before ignition. The HUD reads predicted fuel. Verify two seconds of flight, partial final thrust, release and re-engagement, and 2.5 seconds to refill from empty.

**Status** — Design for review, 2026-12-27. Hybrid controller selected. All numbers, bindings and limits below are proposed playtest defaults. The four mechanics are the requested prototype scope. Team launch decisions remain in [Game design](GAME_DESIGN.md).

The player should cross a firing lane quickly on foot, slide down a ramp, jump off the lip at speed, arrest a fall with one burst and kick away from a wall without losing the ability to aim. An opponent should see one readable launch per input. Use Splitgate 2 as a pace reference only. Keep the mechanics, presentation and test course original.

## Approaches

| Approach | Benefit | Cost |
| --- | --- | --- |
| Standard Character Controller Library (CCL) abilities | Quick baseline for grounded movement | Stock jump and braking can conflict with slide exits and custom timing |
| Fully force-driven | One explicit acceleration model | Movement lane must solve upright balance, grounding and step traversal |
| **Chosen C. ControllerManager plus VectorForce** | Native support and balance, with explicit control of momentum | Must isolate the two sources of horizontal drive and verify prediction |

Evaluate CCL Classic in milestone 1 per [Architecture](ARCHITECTURE.md). Use its ControllerManager, GroundController and AirController where compatible. Disable competing default movement, jump and ability writers in the test setup. Keep exactly one manager and one movement simulation. If CCL cannot yield control under Server Authority, document the failing test and propose direct manager setup in a shared PR before proceeding. No BodyMovers, Humanoid speed/state hacks, per-frame CFrame movement or continuous velocity locking.

**Scope limits** — No weapons, stamina, continuous flight, wall running, crouch clearance, portal implementation or launch device decision. A slide lowers the camera only. The collision shape stays fixed. No voxel size or terrain material assumption.

**Note** — Wall running has since been decided for the game (see [Game design](GAME_DESIGN.md)). Its current rules are in the notes at the top.

## Input and ownership

Use Input Action System. Proposed Studio layout uses WASD for Move, held Left Shift for Sprint, held C for Slide, Space for Jump and E for Burst. Slide starts on press and ends on release. Jump and Burst use rising edges. Holding a key never buys another launch. Separate Burst lets a player save fuel while buffering a landing. Move is camera-yaw relative, normalized to a unit disk with analog magnitude retained. Use a validated planar world wish from the input context so the server never needs CurrentCamera.

| Location | Responsibility |
| --- | --- |
| `src/shared/Config/MovementConfig.luau` | Single frozen table of tuning values for both sides. This is the lane's one config, with the requested filename. |
| `src/simulation/Movement.luau` | Group module called from the shared entry's only BindToSimulation callback. Read InputAction:GetState(), sense contacts, resolve transitions, apply forces and update attributes. |
| `src/simulation/MovementRules.luau` | Pure decision step shared by prediction, server and rule tests. No retained tables between ticks. |
| `src/client/MovementCamera.client.luau` | Read local predicted attributes, ease slide height and sprint FOV relative to the camera baseline, restore both on correction or respawn. No gameplay writes. |

Use the repo's Server Authority setting. The local client predicts input and forces immediately. The server runs the same step from its own contacts, velocity, clock and resource ledger. Reject nonfinite vectors, clamp magnitude, treat absent or invalid buttons as released, and ignore invalid action edges. Never accept a reported state, impulse, normal, timestamp, cooldown or fuel. No movement remotes. Let engine reconciliation replay the step and replicate authoritative character physics and attributes to observers.

Store mutable history on HumanoidRootPart attributes. Prefix every name below with `Move`. Initialize once per spawn outside the simulation callback.

| Suffixes | Initial value and meaning |
| --- | --- |
| State, StateAt | Airborne, current simulation time. Update time only on entry. |
| PrevButtons, WasGrounded, JumpAvailable | Zero bit mask (Jump 1, Slide 2, Burst 4), false, false. Ground contact arms one jump. |
| CoyoteUntil, BufferUntil | −1 for absent, otherwise inclusive deadline in seconds |
| SlideReadyAt, BurstReadyAt, WallReadyAt, RegenAt | 0, available when now ≥ deadline |
| Fuel, WallCount, LastWallNormal | Full tank, 0 kicks since landing, zero vector |

Read `time()` and simulation dt. Skip prediction status None. Missing root, manager or input setup must leave no stale drive. Clear force when disabled. On death stop processing the old root. Reinitialize on a new root and latch held buttons before accepting edges. No waits, remotes, instance creation/destruction, camera writes or effects inside simulation. Recompute force from scratch on replay. Use state and entry time to deduplicate cosmetics and undo rejected changes.

## MovementConfig defaults

Distances in studs, time in seconds, velocity in studs/s and acceleration in studs/s². Impulse settings express desired velocity change. Multiply by assembly mass once for physical impulse. These are starting values to tune one row at a time.

| Keys | Values in order | Meaning |
| --- | --- | --- |
| WalkSpeed, SprintSpeed, MoveDeadzone | 24, 36, 0.10 | Full input in any direction, no diagonal bonus |
| GroundAccel, GroundDecel | 180, 220 | Gain speed or brake, including reversals |
| AirAccel, AirDecel | 44, 0 | Limited steering, coast on release |
| JumpSpeed, CoyoteTime, JumpBuffer | 50, 0.10, 0.12 | Vertical launch and forgiveness windows |
| GroundTolerance, MaxSlopeDeg, ProbeInset | 0.20, 48, 0.15 | Foot clearance, walkable limit and inset from footprint edge |
| SlideMinSpeed, SlideImpulse, SlideExitSpeed | 28, 8, 16 | Horizontal entry threshold, tangent kick, tangent exit threshold |
| SlideFriction, SlideSlopeBoost, SlideMaxSpeed | 24, 1.15, 64 | Constant drag, total downhill gravity multiplier, generated speed limit |
| SlideDuration, SlideCooldown | 0.90, 0.40 | Maximum duration, lock from any exit |
| FuelCapacity, BurstCost, FuelRegen, RegenDelay | 100, 35, 30, 0.85 | Fuel units, cost, units/s and wait after a successful burst |
| BurstImpulse, BurstForward, BurstMaxRise | 42, 10, 65 | Upward gain, horizontal gain along wish, limit on generated rise |
| BurstDuration, BurstCooldown | 0.12, 0.32 | Steering lock and interval from activation |
| WallReach, WallMaxUpDot, SameWallDot | 0.60, 0.20, 0.95 | Reach beyond hull, verticality tolerance, equivalent wall normal |
| WallJumpImpulse, WallJumpUp, WallCooldown | 38, 48, 0.25 | Outward and vertical launch targets, interval from kick |
| WallDuration, MaxWallJumps | 0.14, 2 | Steering lock and kicks per airtime |
| SprintFovDelta, SlideCameraDrop, CameraEase | 5°, 0.65, 0.12 | Local additive offsets and blend time |

## Physics contract

**One drive per axis.** Prepare a world-relative, center-of-mass VectorForce attached to the root. Use GroundController for support, balance and ordinary walking. Target wish × walk or sprint speed, using acceleration and braking times derived from speed / rate. Brake to zero before reversing. Measure acceleration in Studio. In Slide, suppress manager propulsion and braking, minimize contact drag and retain support. In flight use AirController for balance with horizontal drive disabled. Only VectorForce steers in air or adjusts slide speed. Clear it on every handoff. One-shot launches use root ApplyImpulse(mass × Δv) once on entry, with continuous drive zero for that step. Check simulation access in Studio before implementing. Never add the same kick through two actuators.

**Air steering.** With a wish direction d, add d × min(AirAccel × dt, max(0, WalkSpeed × magnitude − horizontalVelocity·d)). Limit newly generated horizontal speed to max(WalkSpeed, previous horizontal speed) by scaling the candidate vector down only if needed. With no wish, decay magnitude by AirDecel × dt toward zero. Convert the resulting Δv to force via mass × Δv / dt. Preserve vertical gravity. Sprint affects the next landing only.

**Floor.** Cast down from the center and four inset footprint points using the rig's actual root-to-sole distance plus GroundTolerance. Exclude self, noncollidable decoration and other avatars. Pick the nearest supporting walkable hit, breaking ties in fixed center, +X, −X, +Z, −Z order. Require normal·up ≥ cos(MaxSlopeDeg) and no separating velocity along that normal at takeoff. Use the same support for state and slope. No hit means loss of support immediately. Never average a vertical voxel face into a ramp. Test contiguous tiles, missing blocks and true inclined surfaces separately.

**Slide.** Start with measured velocity v projected into the contact plane, p = v − n(v·n). If speed is already at or below SlideExitSpeed, leave Slide before normalizing. On entry add SlideImpulse along unit p, limited to available room below SlideMaxSpeed. Reject degenerate p. Then each tick use the actual post-collision tangent velocity. Input and camera yaw cannot redirect the slide. Let g be world gravity, t the current unit tangent and a = g − n(g·n). Target along-track acceleration is −SlideFriction + SlideSlopeBoost × (a·t). Downhill adds speed, uphill costs it. Limit the next scalar speed to [0, max(current speed, SlideMaxSpeed)]. Apply only the difference between desired tangent acceleration and the passive tangent acceleration already provided by physics. For freely acting gravity subtract a once, including cross-slope drift. Verify the controller's passive response on a ramp before tuning. Never restore pre-impact speed after a collision.

A flat sprint enters at 44 and reaches 32 after 0.50 s in the ideal model. Jumping then keeps the full current XZ vector and targets Y = JumpSpeed. Walking off a lip carries the full measured velocity, including slope lift. Releasing on the ground hands speed back to ordinary braking without snapping to SprintSpeed. Portal exits use the portal lane's transformed velocity, forget the walls and ledges of the side that was left, and carry a Slide on without another kick. Fuel, cooldowns, the wall count and the run's time stay as they were. An open portal is no wall: nothing to run on, turn onto, kick off or climb, though a run on its wall carries on past it. `Wish.Y` says how far portals had turned the camera the keys were read from, so the simulation can turn the wish by what is missing (`Movement.luau`, `Travel.luau`). `tests/portals/MoveChecks.luau` takes every ability through a portal.

## Finite state machine

Exactly seven states — Idle, Walk, Sprint, Slide, Airborne, JetpackBurst and WallJump. Ground selection G means Idle at or below the deadzone, otherwise Sprint while held, otherwise Walk. A jump is an instantaneous launch into Airborne. Rising and falling use the same state. Unlisted transitions are forbidden. Remaining in a state never replays entry effects.

| From | Allowed next states and guards |
| --- | --- |
| Idle, Walk, Sprint | G on input change. Slide on a valid slide press with support and speed. Airborne on jump or lost support. |
| Slide | Airborne on jump or lost support. G on release, speed ≤ exit threshold, blocking impact that stops motion, or elapsed duration. Start cooldown on every exit. |
| Airborne | G on landing, or immediate Airborne launch on buffered landing jump. Coyote jump stays Airborne. WallJump on valid kick. JetpackBurst on valid burst. |
| JetpackBurst | Airborne on timeout. G on landing, with buffered jump allowed. No wall or burst cancel during the lock. |
| WallJump | Airborne on timeout. G on landing, with buffered jump allowed. No burst or second kick during the lock. |

**Tick order** — Sense support, update landing and ledge history, regenerate eligible fuel, latch input edges and expire elapsed locks. Resolve only one launch or slide entry per step. A landing beats an air action and ends either lock. A lost floor during Slide starts the slide cooldown before evaluating air actions. Treat newly landed characters as G for the rest of this step but defer new slides until the next press.

1. Ground or coyote jump wins, including a buffered jump on landing. Launch with unchanged XZ and Y = JumpSpeed. Consume jump availability, buffer and coyote window. Mark takeoff unsupported so the next sample cannot rearm from the same floor.
2. Otherwise a fresh Jump press near a valid wall beats Burst. Only a fresh edge can kick. No buffered wall kicks.
3. Otherwise a fresh Burst press while unsupported and unlocked may spend fuel. A successful air action clears coyote eligibility and buffered jump. Invalid bursts have no cost or queued retry.
4. Otherwise queue an unused Jump press through now + JumpBuffer, including during an air lock. Resolve grounded slide continuation, cancellation or entry, then G or the remaining air state. Discard losing Slide and Burst presses. Sample previous buttons even on rejected actions.

Walking off support sets CoyoteUntil to now + CoyoteTime only if the ground jump was unused. Expiry disarms it. Landing resets wall count and normal, arms one ground jump and clears coyote time. Elapsed locks end at duration, cooldowns persist across landings. Ground jump requires an edge or live buffer. A slide requires a fresh press, elapsed cooldown and horizontal speed ≥ SlideMinSpeed. Releasing sprint alone never cancels a slide.

**Burst** — Require Fuel ≥ BurstCost and now ≥ BurstReadyAt. Spend once, set both deadlines from now. Target Y = max(vY, min(BurstMaxRise, max(0, vY) + BurstImpulse)). Thus −60 becomes +42, +35 becomes +65, and faster upward portal travel survives. Add BurstForward × planar wish, zero at neutral. Gravity continues during the lock. Regenerate on ground or in air for only the portion of a step after RegenAt, clamped to capacity. Two rapid bursts leave 30, a third fails until 5 units return.

**Wall kick** — While unsupported, probe at root height outward along wish then four world cardinals, from hull to WallReach beyond it. Use floor exclusions. Pick nearest valid face in that order for ties. Require absolute normal·up ≤ WallMaxUpDot, cooldown ready and WallCount < MaxWallJumps. Reject normals with dot ≥ SameWallDot against LastWallNormal, even on an adjacent voxel. Use normalized horizontal outward normal h. Keep wall-parallel speed, set outward speed to max(v·h, WallJumpImpulse) and Y to max(vY, WallJumpUp). Store h, increment count and start cooldown. No fuel refill or ground jump reset. Landing clears the same-wall restriction.

## Sequential Studio playtests via agy

Each milestone ends with a playable build and a pause for feel feedback. Keep later abilities disabled. Use [Workflow](WORKFLOW.md) for a fresh movement worktree per task. Announce shared documents and the single simulation entry in team chat and land their respective small PRs before dependent changes. No existing gameplay entry or test map is assumed.

For each handoff, give agy the active worktree path and milestone number. From that folder run `lune run check` (expect “All checks passed”), then `lune run place`. Open only `build/<worktree>.rbxl`, run `lune run serve` and connect Rojo to the printed port. Confirm the matching Studio window, Server Authority settings, simulation access and current Studio skills before engine work. No agy CLI syntax is assumed. Use a local Movement_greybox course with spawn, measured flat lane, lip, ±20° ramps, tiled seams, opposing walls and a corner. Keep previews local.

For every stage, first test deterministic rules at 30, 60 and 120 steps/s, then play solo and with two Studio clients at baseline and 150 ms simulated round trip. Record build, dt, lag, entry/exit state, velocity, fuel and corrections on both sides. Compare at matching simulation times after reconciliation. Require one accepted launch per press, matching final state/resources and no repeated camera kick. Repeat earlier gates before moving on.

| Stage | Deliverable | Stop and playtest |
| --- | --- | --- |
| 1. Ground and jump | Input, support, prediction, G, Airborne, sprint camera and timing windows | Hold diagonal and straight. Settle within 1 stud/s of 24 or 36. Jump at 90 ms after a ledge succeeds, 110 ms fails. Press 110 ms before landing succeeds, 130 ms fails. Holding never repeats. Check spawn and voxel seams. |
| 2. Slide and momentum | Slide, slope response, camera drop and exit cooldown | Flat entry 44 ± 1, at 0.50 s 32 ± 2. Jump changes XZ by ≤ 1 at launch. Compare downhill > flat > uphill at 0.15 s from identical tangent entry speeds. Test lip, impact, release, held key and cooldown spam. |
| 3. Burst jetpack | Air burst, fuel and lock | Fall at −60 and launch at +42 before gravity. Burst twice 0.35 s apart, reject third at 30 fuel. Confirm no regen before 0.85 s and 60 fuel after another second. Test neutral input, ceiling, respawn and rejected prediction. |
| 4. Wall jump | Wall sensing, limits and full chain | Check 38 outward and 48 up from rest. Reject same-face seams, floor, ceiling and kicks before 0.25 s. Accept opposite wall after cooldown. Reject third before landing. Chain sprint → slide → jump → burst → kick and verify observer agreement. |

Timing boundary checks use injected step times in the rule tests. Use Studio to assess feel and record actual timestamps. These are acceptance targets, not measured results.

## Engine references

[Server Authority](https://create.roblox.com/docs/projects/server-authority) · [Character Controller Library](https://create.roblox.com/docs/characters/character-controller-library) · [ControllerManager](https://create.roblox.com/docs/reference/engine/classes/ControllerManager) · [VectorForce](https://create.roblox.com/docs/reference/engine/classes/VectorForce)
