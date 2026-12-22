# Work Week and Coal Mine

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json`; the numbers here are the starting values and why.

## Overview

Five shifts, Monday to Christmas Eve, then one of three endings. Missing a quota costs a write-up; three write-ups cost one punishment shift in the Coal Mine.

## Detailed Rules

1. Quotas per day: 3, 3, 4, 4, 5. Every finished week adds 1 to all of them.
2. A missed quota is one write-up. At 3, the next shift is the Coal Mine.
3. **Coal Mine**: 90 seconds, 10 lumps of coal down the chute. Only coal comes off the belt, plus the odd duck. No memo, no Kevin, no initiatives. Whatever the result, the write-ups are cleared and the week goes on.
4. Toys unlock by day: train and jack (Monday), bear (Tuesday), rocket (Wednesday), goose (Thursday). A toy's first day starts with that toy.
5. Endings: **Promoted** with no write-ups, **Fired** after any mine shift, **Survived** otherwise. All of them lead to another week.
6. Progress is saved after each review. A shift you walk out of never happened.

## Formulas

- `quota = quotas[day] + week`.
- A week without mine shifts is 5 x 7 = 35 minutes of shift time, inside the 30 to 60 minute session target.

## Edge Cases

- Third write-up on Christmas Eve: the mine shift comes first, then the ending.
- A damaged save is forced into range instead of refused.

## Dependencies

Shift and Quota, Performance Review, Conveyor, Menus and Save.

## Acceptance Criteria

- Five met quotas end in Promoted; three missed quotas give exactly one mine shift.
- Leaving mid-shift and continuing starts the same day again with the old aura.
