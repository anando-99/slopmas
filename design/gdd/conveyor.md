# Conveyor

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

A belt along the back wall delivers loose parts, speeds up through the shift, and feeds whatever you ignore to the Grinder.

## Detailed Rules

1. Parts drop from a hatch one at a time and ride the belt to the **Grinder** at the far end.
2. Parts come from a shuffled bag: the full part list of one toy plus one piece of junk. When the bag is empty, the next toy's bag starts. So every toy can always be completed if you catch everything.
3. Toy order: train, jack-in-the-box, then alternating at random but never three of the same in a row.
4. The Grinder eats parts (and toys, and presents). It chews, burps, and adds to "parts wasted" in the review.
5. Anything that falls on the floor stays there until you pick it up.
6. The belt speeds up with the shift, from sleepy to rude.
7. A memo can request an extra part (a duck): it is put at the front of the bag, and one more is added to each later bag.

## Formulas

`p` = shift progress, 0 to 1.
- Belt speed: `lerp(0.5, 1.0, p)` m/s. The 10 m belt takes 20 s at first and 10 s at the end.
- Time between parts: `lerp(4.0, 2.2, p)` s. A train bag (8 parts) takes about 32 s at first.
- Cap: 45 loose parts. Above it the hatch waits.

## Edge Cases

- The belt is blocked by a part you hold: parts bump into it and pile up; nothing breaks.
- The cap is reached: the hatch light turns red and it coughs until there is room.
- A held part touches the Grinder: the Grinder wins.

## Dependencies

Depends on: Toy Data, Shift and Quota (progress only). Used by: HR Memos (requests a duck). Presentation: Comedy Effects, Funny Sound.

## Acceptance Criteria

- Over any full bag, every part of that toy appears exactly once (wheels 4 times).
- With nobody touching anything, the part count stays under the cap for a whole shift.
- At p = 1 parts arrive 1.8 times as often as at p = 0.
