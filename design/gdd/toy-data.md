# Toy Data

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

One data file lists every part and every toy. All other systems ask it; none of them contain a part name in code paths that could be data.

## Detailed Rules

1. A **part** has an id, shape, size, colour and mass.
2. A **toy** has a base part and a list of **sockets**. A socket says which part it accepts, where it sits, and whether the part is fixed or spins (`wheel`).
3. First Shift toys:
   - **Train**: chassis (base), cab, chimney, 4 wheels.
   - **Jack-in-the-box**: box (base), spring, clown head, lid.
4. **Junk** parts belong to no toy and can only be glued on: rubber duck, sad fish.
5. A part that fits no free socket can still be glued anywhere.

## Formulas

Mass is relative to the chassis (1.5 kg). Light parts are 0.3 kg. Safe range 0.2 to 3 kg: below 0.2 kg parts jitter, above 3 kg the float spring looks sluggish.

## Edge Cases

- A toy id or part id missing from the data is a start-up error with the id in the message, not a silent skip.
- Two toys may share a part id; sockets decide where it fits.

## Dependencies

None upstream. Used by: Elf-Magic Handling, Toy Assembly, Conveyor, Inspection (through Toy Assembly).

## Acceptance Criteria

- Every part named by a socket exists in the part list (automated test).
- Adding a new fixed part to a toy needs a data change only.
