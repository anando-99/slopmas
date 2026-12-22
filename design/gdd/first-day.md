# First Day

> **Status**: In Design (first version, robot-tested, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json` under `first_day`.

## Overview

On 2026-12-20 the developer played a whole Monday and shipped nothing: 73 parts went to the Grinder. The first morning now makes sure a new elf ships a present before anything gets in the way.

## Detailed Rules

1. The last Kevin left a train on the stand, finished except for the blue cab, which lies next to it.
2. An arrow hangs over the next useful thing: clock, part, its place on the toy, toy, table, paper, present, chute. It is worked out from the workshop itself, so it is right in any order. It stays until two presents are shipped.
3. Kevin, HR initiatives, villains, gifts and punishments wait until 4 seconds after the first accepted present, or 120 seconds.
4. The chute spits loose parts back, without penalty, until the first accepted present.
5. Snapping is 1.6 times as forgiving until then.
6. The belt brings the jack-in-the-box first: four parts instead of seven.

For every day, found by a robot that only followed the arrow:

7. A part passes through the toy that still needs it, so it can't sweep the toy off the bench, and is pulled the last 34 cm into its place.
8. A quick turn of the head no longer drops what you carry; only being stuck for 0.8 seconds does.
9. The wrapping table takes a toy anywhere on it and slides it to the middle. The paper roll hangs high on the far side, where no toy snags on it or hides it.
   Carried toys float at chest height while you walk and rise over table edges.
10. Parts on the belt can be lifted from across the bench (reach 4.2 m).

## Edge Cases

- Whoever ends Monday with nothing shipped gets the same help on the next day, until the first present is out.
- A career that has shipped something never sees this again, also not in later weeks.

## Dependencies

Toy Assembly, Elf-Magic Handling, Wrap and Ship, Conveyor, Work Week.

## Acceptance Criteria

- A robot following only the arrow ships a present in under 30 seconds (`tests/integration/first_day`).
