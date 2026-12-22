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

## Added 2026-12-20

- Toys have `day`, the first weekday they appear (0 is Monday). Parts can have `head` (aims the toy), `slippery`, and `land` (the sound it makes when it lands). Any part marked `junk` can arrive on the belt.
- New junk: banana, metal pipe, rubber chicken, tiny toilet.

## Added 2026-12-20: models, four toys

- Every part has a glb in `assets/models/gifts/<part id>.glb` (made by `tools/models/gifts.py`; built in Godot's axes, front +Z, inside the part's collision size). `PartFactory.looks()` loads it once, caches the meshes and puts them under one node as direct children, each with a toon material of the model's colour (alpha kept). Parts without a glb fall back to the JSON meshes. Socket outlines keep using the JSON body mesh.
- A model may have a second named mesh with its pivot at a joint (the nutcracker's `jaw`).
- Each toy part knows its socket (`socket` meta) and collision shape (`part` meta), so `Part.eject(id)` can take it out again and reopen the socket.
- New toys (day, behaviour): **vacuum** (1, vacuum): body, lidar, bin, 2 brushes. **Monkey** (2, clap): body, head, 2 arms, 2 cymbals. **Drone** (3, hover): hull, dome, 3 legs, battery. **Nutcracker** (4, march): body, head, hat, 2 arms, walnut. Each has `eyes`, a `PART_` name and HR reactions (`GIFTG_*` pools).
