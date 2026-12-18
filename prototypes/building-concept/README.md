<!-- PROTOTYPE - NOT FOR PRODUCTION -->
<!-- Question: Do imperfectly built wind-up toys come alive in ways that are funny AND understandable? -->
<!-- Date: 2026-12-17 -->

# Building Concept Prototype

**Status:** concluded, PROCEED (provisional): see `REPORT.md`
**Follows:** `../hands-concept/` (PIVOT, see its `PIVOT-NOTE.md`)

## Hypothesis

Imperfectly built wind-up trains come alive in ways that are **funny and understandable**. We know
it's true if a first-time player builds and runs **3 trains in 10 minutes**, at least **2 runs get
an out-loud reaction**, and the player can **say why a bad run went wrong in 2 of 3**.

## How to run

From the workspace root:

```
godot --path games/larpmas/prototypes/building-concept
```

Or open this folder's `project.godot` in Godot 4.7.2 and press F5.

## Controls

There is no crosshair: whatever you are looking at gets a yellow outline.

| Input | Action |
|---|---|
| WASD + mouse | Walk and look |
| Left click | Lift the highlighted part with elf magic / drop it |
| Scroll | Floated part nearer / farther |
| Hold R + move mouse | Rotate the floated part |
| Right click | Throw it |
| G | Glue the floated part to whatever it's touching (that joint won't move) |
| E | Wind up the highlighted toy, then watch |
| T | New parts kit (clears the old one) |
| F1 | Tuning panel |
| F2 | Switch arms between **wiggle** and **flail** |
| Esc | Free the mouse (click to recapture) |

**The train:** red chassis + blue cab + yellow chimney + 4 black wheels. Hold a part near its white
ghost outline, the right way round, and it clicks on. A wheel turns itself to match when it gets near
an outline: **wait a beat and it goes on straight, rush it and it goes on crooked** (R + mouse still
turns it by hand). It keeps whatever tilt it had when it clicked on, so a crooked wheel makes a
crooked train. Far-side outlines show through the chassis; you can also walk round the bench end. Glued wheels don't spin. You can wind up a half-built train too.

## What to record

- Each wind-up prints `[proto] WIND ...` (wheel count, axle tilts) and `[proto] RUN RESULT ...`
  (distance, veer, flipped, fell off the bench)
- Out-loud reactions, and for each bad run: could the player say *why* it went wrong?
- Which arm style was funnier (F2), and which tuning values felt best (`[proto] knob ...` lines)

## Findings

**Session 1 (2026-12-17, about 2 minutes, from the log): inconclusive.** One cab snapped, three glues,
no wheel attached, no run started, 60 kits spawned. Cause found 2026-12-18: any wheel or chimney you
picked up spun at the physics engine's speed cap (47 rad/s), because the torque spring holding its
angle was unstable on light parts. The loose cab also spawned in front of a wheel socket.

**Fixed 2026-12-18:** held parts keep still; wheels line themselves up; the chassis sits on a stand;
bigger snap zone; parts start behind the chassis; longer bench, so a straight train stops upright on
it; T clears the old kit.

**Session 2 (2026-12-18, about 4 minutes, from the log): handling works, hypothesis still untested.**
Four wheels (tilts 26, 0, 29 and 0 degrees) and the cab went on, but the toy was never wound up.
User's note: highlight objects, no crosshair (done the same day).

**Session 3 (2026-12-18, about 5 minutes, from the log):** 2 kits, 9 wind-ups, 6 finished runs. See `REPORT.md`.
