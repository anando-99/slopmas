# Kevin, Bananas and Falling Over

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json`; the numbers here are the starting values and why.

## Overview

Kevin is your coworker and the Employee of the Month, every month. He steals what you are working on and walks it to the Grinder. You can hit him with things.

## Detailed Rules

1. Kevin wanders and dances until it is time, giggles, then tiptoes to the item with the most work in it.
2. Monday: loose parts only. From Tuesday also toys. From Wednesday also finished presents.
3. He carries it overhead to the end of the belt and drops it on. About two seconds later the Grinder has it.
4. Three ways to get it back: lift it out of his hands, throw something at him (3 m/s or faster), or take it off the belt.
5. A hit puts him on the floor for 4 seconds and he drops everything.
6. He leaves **bananas** on the floor, at most 3. They are parts: liftable, throwable, glueable.
7. Whoever walks on a banana slips. You lie on your back for 1.7 seconds and drop what you hold; Kevin, if he is stealing at the time, drops the loot.
8. Never under the paper: a covered toy is safe.

## Formulas

- First theft 55 s into the shift, then every `45 - 6 x day` seconds (never under 14), half that when he gives up.

## Edge Cases

- Stuck for 2 seconds, or the loot disappears: he gives up and tries later.
- You can walk through Kevin; he steps aside when you are close.
- Reduced motion: slipping holds you still without turning the view.

## Dependencies

Elf Movement, Elf-Magic Handling, Conveyor, Toy Data.

## Acceptance Criteria

- A giggle always comes before a theft.
- A thrown pipe makes him drop the loot; lifting the loot takes it back.
