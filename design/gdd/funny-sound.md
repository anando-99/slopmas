# Funny Sound

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Every action also gets a silly sound, and Gretchen speaks in gibberish. The game should be funny with the screen off.

## Detailed Rules

1. All sounds are made for the game by a small generator in `tools/sfxgen`, so there are no licences to track. They can be replaced one by one by recorded sounds later.
2. Events and sounds:

| Event | Sound |
|---|---|
| lift / drop | rising / falling wobble |
| throw | slide whistle |
| click on | cork pop |
| glue | wet squelch |
| nothing to glue | sad squirt |
| wind | ratchet |
| train running | tiny toot |
| jack ticking / pop | music-box notes / BOING |
| no-spring jack, empty whirr | small fart |
| toy falling | descending scream |
| hard landing | squeak, pitched by weight |
| paper, tape, stamp | crinkle, rip, thud |
| accepted / rejected | kazoo fanfare / sad trombone |
| Grinder | chewing, then a burp |
| memo | office siren |
| last 30 s | alarm bell |

3. **Gretchen**: each line plays as nonsense syllables, about one per 2 letters, flat in tone, rising only when she is disappointed. The real text is always on screen.
4. Pitch varies a little on every play so that repeats stay funny.
5. Background: a cheap, slightly out-of-tune holiday tune (public domain) as elevator music. It speeds up in the last 30 s.

## Formulas

- Pitch variation: random 0.92 to 1.08 (sound only; physics stays repeatable).
- Landing squeak: volume by impact speed, silent under 1.5 m/s, full at 6 m/s; pitch `1.3 - 0.2 x mass`, kept within 0.7 to 1.3.
- At most 12 sounds at once; the same sound at most every 0.06 s.

## Edge Cases

- 20 parts land together: the limits above turn it into a short squeaky crash, not noise.
- A sound file is missing: the game runs, with one warning naming it.

## Dependencies

Listens to: Elf Movement, Elf-Magic Handling, Toy Assembly, Wind-Up Behaviour, Conveyor, Wrap and Ship, Inspection, Shift and Quota, HR Memos, Performance Review.

## Acceptance Criteria

- Every event in the table plays its sound (automated check that every named file exists).
- A long Gretchen line can be skipped and its voice stops at once.

## Added 2026-12-20

- Ten tracks, all public-domain tunes: one per weekday, plus title, wellness, mine and ending. The last 30 seconds still speed up.
- A small speech synth in `tools/sfxgen` says about twenty real words ("bruh", "skill issue", "six seven").
- **Soundboard**: big moments play one random joke sound on top of the normal one, at most one every 1.2 s so they stay readable.
- Every file is levelled to the same loudness; punchlines are set louder. A limiter on the output protects ears.
- Music is muffled while a window is in the way.
