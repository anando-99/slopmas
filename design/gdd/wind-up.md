# Wind-Up Behaviour

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Press E and the toy comes alive: it grows googly eyes and does the one thing it was born to do. Building mistakes change how, in ways the player can learn.

## Detailed Rules

1. **E** winds the highlighted toy (or the one you hold). Winding takes 0.5 s with a ratchet sound; pressing again during that time does nothing, and pressing while it runs tops it up.
2. While running, a toy has **googly eyes** and makes its own noise.
3. **Train**: axles are driven, running down over 4 s.
   - crooked wheel: veers; several: wobbles or stalls
   - missing wheel: drags and turns towards the gap; glued wheel: skids
   - no spinning wheels: whirrs sadly and does nothing
4. **Jack-in-the-box**: ticks for 3 s, then **pops** and jumps in the direction the head points.
   - crooked head: jumps sideways; glued head: jumps twice as hard
   - no lid: pops at once, with no warning
   - no spring or no head: a small sad fart and no jump
5. A toy covered with paper **holds its breath**: its wind does not run down until it is uncovered or sealed.
6. Same build, same starting place: same result. No hidden randomness (Pillar 3).

## Formulas

- Wheel torque: `0.6 x wind_left / wind_time` N m per wheel, until the wheel reaches 9 rad/s. Wheel radius 0.16 m, so top speed is about 1.4 m/s and a straight train covers roughly 5 to 7 m: the length of the bench.
- Axle drag 1.5 per second, so it rolls to a stop instead of creeping.
- Pop impulse: `mass x 4.0 m/s` along the head's axis (about 0.8 m high), x2 when the head is glued.

## Edge Cases

- Wound while floating: wheels spin in the air; a jack still pops, and pulls itself out of the magic.
- Toy falls off the table while running: it keeps going on the floor and screams on the way down.
- Wound twice quickly: one wind-up, not two.
- A toy is shipped while running: allowed. Some memos demand it.

## Dependencies

Depends on: Toy Assembly. Used by: Wrap and Ship (breath holding, hopping presents), Inspection (running). Presentation: Comedy Effects (eyes), Funny Sound.

## Acceptance Criteria

- The same train wound 3 times from the same spot ends within 15% of the same distance.
- A straight train veers under 5 degrees; one with a single wheel 25 degrees off veers over 10.
- A jack with a straight head jumps up (sideways drift under 0.3 m); with a 25 degree head it drifts more.
