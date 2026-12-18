# Wrap and Ship

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Put the toy on the wrapping table, pull a sheet of floppy paper over it, tape it down, stamp it and throw it down the chute.

## Detailed Rules

1. Put a toy on the wrapping table and click the **paper roll**: a sheet drops over the toy nearest the middle of the table. The toy stays put while covered.
2. Grab any bit of paper (a yellow dot shows which) and pull it. **G** tapes that bit to the toy if it's close enough.
3. **F** stamps the present once at least 1 piece of tape holds. Stamping seals it: paper and toy become one solid present you can carry and throw.
4. **Wrapped %** is how much of the toy's box has paper near it when stamped.
5. Throw the present into the **chute** to ship it. The chute accepts anything: naked toys, loose parts, ducks.
6. A toy that was wound before stamping is **still alive inside**: the present hops around every 0.7 s until shipped.
7. Clicking the roll again with a sheet already out replaces the sheet. The old one is crumpled away.

## Formulas

- Sheet: 2.4 x 2.0 m, 20 x 20 points, mass 0.4 kg (from the wrapping spike: about 0.3 ms per frame).
- Tape reach 0.25 m from the toy's box.
- `wrapped = covered sample points / 75`: 15 points on the top and each of 4 sides; a point is covered when paper is within 0.15 m.
- Paper collides with a plain box around the toy: the exact shape pokes through.
- Hop: `mass x 1.6 m/s` up and 0.8 m/s forward.

## Edge Cases

- No toy on the table: the roll says so and gives nothing.
- Stamp without tape: refused, with a reason.
- The table's toy is an unfinished mess: it can still be wrapped. That's the point.
- The sheet slides off: grab it, or click the roll for a new one.
- Two toys on the table: the one nearest the middle gets the sheet.

## Dependencies

Depends on: Elf-Magic Handling, Toy Assembly, Wind-Up Behaviour. Used by: Inspection. Presentation: Comedy Effects, Funny Sound.

## Acceptance Criteria

- A sheet dropped on a finished train and stamped with 1 piece of tape reports at least 60% wrapped.
- After stamping, paper stays on the present when it is thrown.
- Anything entering the chute produces exactly one inspection.
