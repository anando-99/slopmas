# Menus, Application Form and Save

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json`; the numbers here are the starting values and why.

## Overview

Title screen, a job application that doesn't want to be filled in, pause, settings, endings and one save file.

## Detailed Rules

1. Starting over with a save present asks twice, because it replaces the save. Quitting and leaving a shift also ask twice.
2. The form: any name becomes KEVIN 2, the height slider sinks back to SHORT, and the contract checkbox runs from the mouse four times and then gives up. It never runs from keyboard or gamepad.
3. Esc or Start pauses; so does losing window focus. Esc again goes one step back.
4. Settings: volume, music, mouse speed, reduced motion, brainrot, fullscreen. Kept in `user://settings.cfg`.
5. The career is kept in `user://career.json` and written when a career starts and after each review.

## Edge Cases

- Missing, damaged or edited files fall back to safe values.

## Dependencies

Work Week, Funny Sound.

## Acceptance Criteria

- The form can't be signed without the tick, and can always be completed.
- Every menu works with the keyboard alone.
