# Toy Assembly

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Parts snap onto see-through outlines on a toy's base, or get glued on anywhere. How carelessly you attach them decides how the toy behaves later.

## Detailed Rules

1. A base shows a ghost outline for each free socket, visible through the toy.
2. A floating part near a matching socket turns itself towards the right way round. It clicks on as soon as it is close and within 30 degrees. **Wait a beat and it goes on straight; rush and it goes on crooked.**
3. Parts marked as keeping their tilt (wheels, clown head) keep whatever angle they had. Others straighten on the click.
4. **Glue (G)**: the floating part sticks to whatever it touches, exactly as it is. The toy counts as bodged. Glued wheels don't spin.
5. Wheels sit on real axles; everything else becomes one solid body.
6. A toy knows its facts: which parts it has, how many are glued, its worst tilt, its wheel count.
7. Attached parts can't be taken off in First Shift. You live with your choices.

## Formulas

- Snap distance 0.2 m (safe 0.12 to 0.3). Snap tolerance 30 degrees.
- Self-turn 150 degrees/s starting 0.6 m out: a flat wheel (90 degrees off) needs 0.6 s to be straight, 0.4 s to be snappable. Within 15 degrees it locks on, so looking around does not knock a straight part crooked.
- `worst_tilt` = largest angle between a tilt-keeping part and its socket, 0 to 30 degrees, or 45 for a tilt-keeping part that was glued on.

## Edge Cases

- Two bases glued together: one toy; the toy type is the type of the base that was held.
- Gluing a finished toy to a finished toy: allowed, one toy with both sets of parts.
- A part in reach of two sockets takes the nearer one.
- Glue with nothing touching: a message and a sad squirt, no change.

## Dependencies

Depends on: Toy Data, Elf-Magic Handling. Used by: Wind-Up Behaviour, Wrap and Ship, Inspection. Presentation: Comedy Effects, Funny Sound.

## Acceptance Criteria

- Waiting outside the snap zone gives a tilt under 8 degrees; pushing straight in gives 8 to 30.
- A glued toy reports itself as bodged.
- Parts attached never exceed the sockets plus glued parts.
