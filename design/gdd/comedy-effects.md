# Comedy Effects

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Every action gets an exaggerated visible reaction. If something happens and nothing on screen is silly, that's a bug.

## Detailed Rules

1. **Squash and stretch**: parts squash when they click on, when glued, and when they land hard; toys wobble when wound.
2. **Googly eyes** appear on a toy that comes alive. The pupils roll with real motion and go wide when it falls.
3. **Verdict stamps** slam onto the screen at an angle with a small shake.
4. **Confetti** from the chute for accepted presents; a limp puff of grey dust for rejected ones.
5. **Grinder** shudders and burps out a smoke ring after eating.
6. **Arms** wiggle, reach when magic is used, and throw themselves up when something is rejected.
7. **Memos** flutter down and slap the view.
8. Colours: toys are saturated; the office is beige. Anything that moves should be brighter than anything that doesn't.
9. **Reduced motion** setting turns off shake and view-covering movement and keeps the rest.

## Formulas

- Squash: scale `(1 + a, 1 - a, 1 + a)`, with `a` starting at 0.35 and settling over 0.35 s with one overshoot (safe 0.2 to 0.5; more hides what the part is).
- Pupil position follows the eye's acceleration through a spring, limited to 60% of the eye radius.
- Screen shake: 0.15 s, at most 1.5 degrees.

## Edge Cases

- Effects never change physics: squash is on the visible mesh, not the collision shape.
- More than 6 effects at once: the oldest stops.

## Dependencies

Listens to: Elf Movement, Elf-Magic Handling, Toy Assembly, Wind-Up Behaviour, Conveyor, Wrap and Ship, Inspection, Performance Review. Changes nothing in them.

## Acceptance Criteria

- Each of these has a visible reaction: lift, throw, click, glue, wind, pop, fall, tape, stamp, accept, reject, grind, memo.
- With reduced motion on, the camera never shakes.

## Added 2026-12-20

- Flat cartoon shading and ink outlines on everything (`src/fx/toon.gd`). The office is now festive wallpaper and candy stripes; the bureaucracy lives in the posters, the cabinets and Gretchen.
- Gretchen gets sunglasses for accepted presents and a red screen for rejected ones, and appears next to her subtitles.
