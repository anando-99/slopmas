# HR Memos

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Mid-shift, a memo changes what counts as a good present. It is unfair, it says so, and it is always possible.

## Detailed Rules

1. At 35% of the shift one memo drops from a tube with a siren. Its text covers part of the view for 6 s and then stays on the HUD in short form.
2. A memo holds one check that presents must pass. Breaking it means REJECTED, whatever the score.
3. **Grace**: presents shipped in the first 12 s after the memo arrives are judged without it.
4. Memos come from a shuffled set, so none repeats until all have been seen.
5. First Shift memos:

| Memo | Rule |
|---|---|
| Wheel Budget | no more than 3 wheels |
| Signs of Life | must still be running when shipped |
| Tape Austerity | no more than 1 piece of tape |
| Glue Surplus | must contain glue |
| Smoke-Free Workplace | no chimney |
| Inverted Delivery | must go down the chute upside down |
| Duck Initiative | must include a duck |
| Approachable Imperfection | must be at least 8 degrees crooked or glued |

6. Duck Initiative also asks the conveyor for ducks.
7. Tone: calm corporate language about an insane request. The joke is the policy, never the player's identity.

## Formulas

Arrival `0.35 x 420 = 147 s`: late enough to have a routine, early enough that at least one whole present must obey. Grace 12 s covers a present already in the air or on its way.

## Edge Cases

- The quota is already met when the memo arrives: the memo still applies (the quota may be raised).
- A memo rule can't apply to a toy (a jack has no chimney or wheels): it passes.
- A duck is needed but the part cap is reached: the duck ignores the cap.

## Dependencies

Depends on: Shift and Quota (timing), Conveyor (ducks). Used by: Inspection, Shift HUD. Presentation: Funny Sound (siren, Gretchen's voice).

## Acceptance Criteria

- Over 8 shifts each memo appears once.
- A present shipped 5 s after the memo is judged by the old rules; one shipped 13 s after by the new.
- For each memo there is a toy that satisfies it and still scores as accepted (automated test).

## Added 2026-12-20

Four more memos: at least 6 pieces of tape, and a fish, a pipe or a banana in every present. The belt supplies the requested part.
