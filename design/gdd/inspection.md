# Inspection

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Every object that goes down the chute is reduced to facts, scored, checked against the active memo, and given one of three verdicts.

## Detailed Rules

1. **Facts**: toy type, missing parts, glued parts, worst tilt, wheel count, duck count, has chimney, tape pieces, wrapped %, running, upside down.
2. **Verdicts**:
   - **BY THE BOOK**: score 85 or more
   - **TECHNICALLY COMPLIANT**: score 30 to 84
   - **REJECTED**: under 30, breaks the active memo, or isn't a toy (no base part)
3. Both passing verdicts count towards the quota. Bodging is a valid career.
4. The stamp lands on screen at once, with the single biggest reason and one dry line from HR.
5. The checks are plain functions from facts to pass or fail. Memos pick one by name.

## Formulas

`score = 100 - 15 x missing - 10 x glued - worst_tilt - 0.5 x max(0, 80 - wrapped%)`, kept within 0 to 100.
- Perfect, 90% wrapped: 100, by the book.
- One missing wheel, 12 degrees, 70% wrapped: 100 - 15 - 12 - 5 = 68, compliant.
- Perfect but unwrapped: 100 - 40 = 60, compliant ("naked").
- 3 missing, 2 glued, 45 degrees: -10, so 0: rejected.
The tilt counts 1 point per degree because it is the mistake players make by rushing.

## Edge Cases

- A loose part, a duck or a fish: REJECTED, reason "this is a [part]".
- Memo and base rules clash (a memo bans chimneys): parts banned by the active memo don't count as missing.
- A memo arrives while a present is in the air: the grace period in HR Memos applies.

## Dependencies

Depends on: Toy Assembly, Wrap and Ship, HR Memos (active check). Used by: Shift and Quota, Performance Review. Presentation: Comedy Effects (stamp), Funny Sound.

## Acceptance Criteria

- The four worked examples above give exactly those verdicts (automated test).
- Every memo check has one passing and one failing example (automated test).
