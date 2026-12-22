# Shift and Quota

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

One shift runs from clock-in to review: a clock, a number of presents, and a boss who moves the number.

## Detailed Rules

1. States: **Briefing** (Gretchen explains nothing useful; click the punch clock to start) -> **Working** -> **Review**. Review -> Briefing starts the next shift.
2. Working lasts 7 minutes, shown as a 9:00 to 17:00 workday.
3. Quota: 3 accepted presents for the first shift, +1 for each later shift, up to 6.
4. A memo arrives at 35% of the shift.
5. **Quota met early**: if more than 60 s remain, HR raises it by 1, once, and says why ("because you could").
6. The last 30 seconds: alarm, faster music, red clock.
7. The shift always runs to the end. Missing the quota costs nothing in First Shift except dignity; write-ups come with the Work Week system.

## Formulas

- `progress = elapsed / 420`. Shown time: `9:00 + progress x 8 h`.
- Building took about 105 s and wrapping about 60 s in the prototype, so 3 presents is about 8 minutes of careful work in a 7 minute shift: you must hurry or bodge. Safe range: 300 to 600 s, quota 2 to 6.

## Edge Cases

- A present enters the chute in the last moment: it counts if it entered before the clock hit 17:00.
- The shift ends while something is held: the magic drops it.
- A new shift clears all parts, toys and paper from the room.

## Dependencies

Depends on: Inspection. Used by: Conveyor (progress), HR Memos (timing), Performance Review, Shift HUD. Presentation: Funny Sound (alarm, music).

## Acceptance Criteria

- Accepted presents, not rejected ones, raise the count.
- The quota is raised at most once per shift, and never with 60 s or less left.
- The only state changes possible are Briefing to Working to Review to Briefing.

## Changed 2026-12-20

Quotas now come from the list in work-week.md. The red button can raise the quota too.
