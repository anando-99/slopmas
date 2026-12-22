# Performance Review

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

At 17:00 Gretchen reads your numbers back to you with contempt, and gives you a grade that explains itself badly.

## Detailed Rules

1. Shows: presents accepted and quota, by-the-book count, rejected, glue used, parts fed to the Grinder, and toys dropped.
2. A grade from the table below, then 2 or 3 lines from Gretchen: one for the grade, one for the most embarrassing number.
3. The most embarrassing number is the one furthest above its "normal" level.
4. Text types out with her gibberish voice; a click skips to the end. Another click starts the next shift.
5. Lines are drawn from a pool; the same line never appears twice in a row.

## Formulas

`ratio = accepted / quota`

| Grade | When | Meaning on the form |
|---|---|---|
| S | ratio 1 or more and everything by the book | "Suspicious" |
| A | ratio 1 or more | "Adequate" |
| B | 0.66 or more | "Below" |
| C | 0.33 or more | "Concerning" |
| F | less | "Festive, in spirit" |

Embarrassment: `value / normal` with normal levels rejected 1, glue 2, wasted 25, dropped 4. The highest wins if it is above 1.

## Edge Cases

- Nothing shipped at all: grade F with its own line.
- All numbers are normal: the second line is about the weather.

## Dependencies

Depends on: Shift and Quota, Inspection. Presentation: Funny Sound (voice), Comedy Effects (stamp).

## Acceptance Criteria

- Each grade is reachable and shown for the right ratio (automated test on the limits).
- A player can skip the typing with one click and start the next shift with a second.

## Added 2026-12-20

Two more numbers: things lost to Kevin, and times you ate the floor. A missed quota prints the write-up in red.
