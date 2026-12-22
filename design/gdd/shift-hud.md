# Shift HUD

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

As little as possible on screen: clock, quota, current memo, and a short prompt for what the thing you're looking at can do.

## Detailed Rules

1. Top left: workday clock. Top right: quota as present icons, filled when accepted.
2. Under the quota: the active memo in short form.
3. Bottom centre: prompt for the highlighted object, only with actions that work now ("E wind up", "Click lift"). This replaces the long key list of the prototype: a tester never found E.
4. Middle: short messages (click!, GLUED) and the verdict stamp.
5. No crosshair, ever.
6. All text comes from the strings file by key, so it can be translated. Text is at least 22 px at 1080p, white with a dark outline.

## Edge Cases

- Two messages at once: the newer one replaces the older.
- A prompt for an object that just disappeared is removed the same frame.

## Dependencies

Depends on: Shift and Quota, HR Memos, Elf-Magic Handling. Shows only; never changes game state.

## Acceptance Criteria

- Looking at a finished, unwound toy shows the wind-up prompt.
- No on-screen text is written directly in code.
- At 1280 x 720 and 2560 x 1440 nothing overlaps.

## Added 2026-12-20

- On the first Monday a checklist walks through the eight steps from clocking in to the chute. Doing a later step ticks off the earlier ones.
- Aura, streak, write-ups, chat and windows in the way: see aura.md and chaos.md.
