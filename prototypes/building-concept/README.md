<!-- PROTOTYPE - NOT FOR PRODUCTION -->
<!-- Question: Do imperfectly built wind-up toys come alive in ways that are funny AND understandable? -->
<!-- Date: 2026-12-17 -->

# Building Concept Prototype

**Status:** in-progress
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

| Input | Action |
|---|---|
| WASD + mouse | Walk and look |
| Left click | Lift the part under the crosshair with elf magic / drop it |
| Scroll | Floated part nearer / farther |
| Hold R + move mouse | Rotate the floated part |
| Right click | Throw it |
| G | Glue the floated part to whatever it's touching (that joint won't move) |
| E | Wind up the toy under the crosshair, then watch |
| T | New parts kit |
| F1 | Tuning panel |
| F2 | Switch arms between **wiggle** and **flail** |
| Esc | Free the mouse (click to recapture) |

**The train:** red chassis + blue cab + yellow chimney + 4 black wheels. Hold a part near its white
ghost outline, the right way round, and it clicks on. Wheels must be turned on their side (R + mouse)
to match the outline. **A wheel keeps whatever tilt it had when it clicked on**, so a crooked wheel
makes a crooked train. Glued wheels don't spin. You can wind up a half-built train too.

## What to record

- Each wind-up prints `[proto] WIND ...` (wheel count, axle tilts) and `[proto] RUN RESULT ...`
  (distance, veer, flipped, fell off the bench)
- Out-loud reactions, and for each bad run: could the player say *why* it went wrong?
- Which arm style was funnier (F2), and which tuning values felt best (`[proto] knob ...` lines)

## Findings

*Not yet: fill in after the playtest debrief.*
