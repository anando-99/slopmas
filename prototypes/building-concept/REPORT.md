# Concept Prototype Report: Larpmas — building toys that come alive

> **Date**: 2026-12-18
> **Prototype Path**: Engine (Godot 4.7.2)
> **Concept File**: design/gdd/game-concept.md

## Hypothesis

Imperfectly built wind-up trains come alive in ways that are funny AND understandable: a first-time
player builds and runs 3 trains in 10 minutes, at least 2 runs get an out-loud reaction, and the player
can say why a bad run went wrong in at least 2 of 3.

## Riskiest Assumption Tested

That jointed toys stay stable under Jolt while still misbehaving in readable ways. This held: see Result.

## Approach

**Path chosen:** Engine, because the question is about physics behaviour.

**Shortcuts taken:** hardcoded values, boxes and cylinders for art, no audio, one toy type.

## Result

Three sessions by the developer, read from the logs:

1. 2026-12-17, about 2 min: no train finished. A bug made every held wheel and chimney spin at 47 rad/s.
2. 2026-12-18, about 4 min, after the fix: 4 wheels and the cab went on; never wound up.
3. 2026-12-18, about 5 min: 2 kits built, 9 wind-ups, 6 runs finished (0.0, 1.1, 2.0, 2.3 and 14.3 m among
   them), with straight, crooked (27 degrees) and glued wheels. Comment: "its fine".

Scripted builds fail in different, readable ways: all straight drives 14.6 m and stops upright; one crooked
wheel veers about 30 degrees and tips off the bench; zigzag wheels go nowhere; three wheels go 6 m.

**Not observed:** out-loud reactions, and whether the player could say why a run went wrong. Nobody but
the developer has played it.

## Metrics

| Metric | Value |
|--------|-------|
| Path used | Engine |
| Iterations to playable | 3 |
| Playtesters | 1 internal / 0 external |
| Feel assessment | Held parts are steady; wheels line themselves up; 88 s to attach 4 wheels in session 3 |
| Hypothesis verdict | PARTIALLY CONFIRMED (the physics half; the laughing half is unmeasured) |

## Recommendation: PROCEED (provisional)

The technical risk is gone and bad builds read clearly. Whether it is *funny* is still open. By the
developer's choice, that is judged at the first milestone build, together with wrapping and HR memos,
instead of piece by piece. If the trains don't get a laugh there, this verdict is reopened.

## If Proceeding

- **Core tuning values:** motor torque 0.6, top spin 15 rad/s, wind time 6 s, axle drag 1.5, snap distance
  0.2 m, wheel snap tolerance 30 degrees, wheel self-align 150 deg/s from 0.6 m.
- **Assumptions confirmed:** crookedness kept at snap time gives varied, learnable failures.
- **Assumptions disproved:** players do not line wheels up by hand; parts must help, then punish haste.
- **Emergent mechanic:** "wait a beat = straight, rush = crooked" ties mistakes to time pressure. That fits
  the conveyor and quota directly.
- **Rules from the developer:** highlight the looked-at object; no crosshair.

**Open issues for the real version:**
- The same crooked train drove 2.3 m, then 14.3 m when wound again. Find out why before relying on
  "learnable" (Pillar 3).
- Players press E several times in a row: winding needs clear feedback.
- A finished toy needs an obvious cue that it can be wound (session 2 missed it).

## Lessons Learned

- Torque springs on light parts are unstable; steer the angular velocity instead.
- Log what players do, not only what works: the logs found both the bug and the missed wind-up.
- Test the thing in the player's hands: 8 of 8 self-tests passed while wheels could not be held.

> *This code is throwaway. Never refactor into production.*
