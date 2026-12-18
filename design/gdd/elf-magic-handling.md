# Elf-Magic Handling

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

The one way to touch anything. What you look at is highlighted; click and it floats in front of you, still fully physical.

## Detailed Rules

1. **Highlight**: the object you're looking at gets a yellow outline and glow. There is no crosshair. Near misses within 8 degrees still count.
2. **Click** lifts the highlighted object; click again drops it. What is lit is always exactly what is used.
3. **Scroll** moves it nearer or farther. **Hold R + mouse** turns it. **Right click** throws it.
4. A floating object hangs on a soft spring: it swings, bumps things and has weight, but its angle is held firmly so it never spins.
5. Looking at any part of a built toy selects the whole toy.
6. The same click works on paper (grab the nearest bit of the sheet) and on machines (paper roll, clock-in button).
7. Priority when several are near the middle: direct hit first, then paper bits, then the closest near miss.

## Formulas

- Pull: `force = (offset x stiffness - velocity x damping) x mass / 1.5`, stiffness 150, damping 12, limited to 300 N.
- Turn: angular velocity moves 30% per tick towards `angle_error x 20`. Steering the velocity is stable on light parts; a torque spring was not (parts spun at 47 rad/s in the prototype).
- Drop distance 2.5 m: further behind than that and the magic slips.
- Throw speed 7 m/s (safe 4 to 10): reaches across the room, rarely over the wall.

## Edge Cases

- The held object is removed (ground up, shipped): the magic ends with no error.
- The held object is stuck behind furniture: it slips at 2.5 m with a message and a sound.
- Holding something and looking at something else: nothing else is highlighted until you let go.

## Dependencies

Depends on: Elf Movement, Toy Data. Used by: Toy Assembly, Wrap and Ship, Shift HUD (prompts). Presentation: Comedy Effects (arms, sparkles), Funny Sound.

## Acceptance Criteria

- A held wheel turns less than 2 rad/s while the player stands still.
- Click always lifts the highlighted object, also on near misses.
- With nothing within 8 degrees, nothing is highlighted and a click does nothing.
