# Guns

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/guns.json`.

## Overview

The developer asked for guns on the belt, HR warning you about waking somebody, and a really big buff Santa when you keep shooting or shoot HR. This document covers the guns and the warnings; the Santa is design/gdd/big-santa.md.

## Detailed Rules

1. A handgun and an AK-47 are junk: one comes down the belt once every 10–15 parts (`every_min`–`every_max`) on every workshop shift, including the first morning (never in the Coal Mine). The first one of a shift is always the AK-47 (`first`).
2. A gun is held low and to the right with both mittens on it (`hold`: right, up, forward in metres; `hold_inwards` degrees). Holding a gun, a click shoots instead of letting go (right click still throws it). The AK-47 fires a burst of three (`ak47_burst`, `ak47_gap`), which HR counts as one shot. Bullets push parts and toys, knock Kevin over, ricochet off walls.
3. Every shot costs 67 aura and counts. HR warns at 1, 3, 6 and 9 shots, each time more scared; the snoring from upstairs gets louder, then stops.
4. At 12 shots, or the moment a bullet goes through Gretchen's screen, HE wakes up: the Big Santa.
5. One shot is forgiven every 30 seconds without shooting.

## Edge Cases

- Without the Big Santa feature he only rolls over upstairs.
- Shots in the Coal Mine and outside a shift count for nothing.

## Acceptance Criteria

- The burst counting as one shot, shooting, warnings, forgiving, first-morning spawning, and the 10–15 part belt cadence are covered by `tests/integration/guns`.
