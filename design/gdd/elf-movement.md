# Elf Movement

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

The player is a short elf who walks around one workshop in first person. Movement is plain and reliable: the comedy comes from objects and rules, not from fighting the controls.

## Detailed Rules

1. WASD or left stick walks; mouse or right stick looks. No jump, no crouch, no sprint in First Shift.
2. Eye height is 1.3 m. Tables are 0.8 m, so a table top is always readable but the world feels too big for you.
3. The elf collides with the room and furniture, never with parts, toys or paper: loose junk can't trap you.
4. Two goofy arms are always visible. They wiggle at rest, reach up while magic is in use, and hold nothing.

## Formulas

`velocity = input_direction x walk_speed`. `walk_speed` 3.5 m/s (safe 2.5 to 5): crosses the 12 m room in about 3.5 s, so fetching parts costs time without being a chore.

## Edge Cases

- Window loses focus or Esc: the mouse is freed and movement input stops.
- The player cannot leave the room; walls are solid and the chute and hatch openings are too small for an elf.

## Dependencies

None upstream. Used by: Elf-Magic Handling (view direction). Presentation: Comedy Effects (arms), Funny Sound (footsteps with bells).

## Acceptance Criteria

- Walking from one wall to the other takes 3 to 4 s.
- Walking into a pile of 20 loose parts never stops or pushes the player.
