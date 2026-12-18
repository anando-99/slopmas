<!-- PROTOTYPE - NOT FOR PRODUCTION -->
<!-- Question: Are two independent springy physics hands funny AND controllable? -->
<!-- Date: 2026-12-17 -->

# Hands Concept Prototype

**Status:** concluded — PIVOT (2026-12-17)

## Hypothesis

Two independent springy physics hands are funny *and* controllable. We know it's true if a
first-time player finishes **3 train assemblies within 5 minutes**, reacts out loud **3+ times**,
and **doesn't give up**.

## How to run

From the workspace root:

```
godot --path games/larpmas/prototypes/hands-concept
```

Or open the folder's `project.godot` in the Godot 4.7.2 editor and press Play (F5).

## Controls

| Input | Action |
|---|---|
| WASD + mouse | Walk and look |
| Hold left mouse | Left hand grabs what the crosshair points at |
| Hold right mouse | Right hand grabs what the crosshair points at |
| Release | That hand lets go |
| G | Glue: fuse a held part to whatever part it's touching (the bodge path) |
| F1 | Live tuning panel (spring stiffness, damping, hand reach, weight) |
| Esc | Free the mouse (click to recapture) |

Build a train: hold the **blue cab** and the **yellow chimney** near the ghost outlines on the
**red chassis**, roughly upright, and they click in ("by the book"). Or glue them on any way you
like ("technically compliant"). A finished train launches away and a new set spawns.

## What to record while playing

- Trains finished at the 5-minute mark (the game prints `[proto] TIME UP stats=...` to the
  output/console, with grabs, drops, lost grips, glue uses and snaps)
- How many times you (or a tester) laughed or reacted out loud
- Whether anyone wanted to quit, and when
- Which tuning values felt best (each change is printed as `[proto] knob ...`)

## Findings

**Verdict: PIVOT (design decision; the build was not played).**

- The build works: a headless self-test passed 6/6 (snap, tilt rejection, glue, bodged train,
  respawn) under Jolt.
- Building it showed that a bad grab-range vs grip-break mismatch instantly drops parts. Any
  spring-grab design needs `GRAB_RANGE` below `BREAK_DIST + min reach`.
- The user's call: physically grabbing with two independent hands is not where the fun should be.
  Controls become simple and reliable; the two hands stay visible **for the goofy look only** (they
  hold nothing physically); the design focus moves to **building and object physics**, where
  finished toys "come alive" (real joints, motors and springs).
- Carry-forward: `PIVOT-NOTE.md`.
