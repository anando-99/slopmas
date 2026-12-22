# HR Initiatives and the Red Button

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json`; the numbers here are the starting values and why.

## Overview

Several times per shift HR improves your working conditions. Each initiative is announced, happens, and is completely undone.

## Detailed Rules

1. Windows in the way (the shift continues behind them, F is the only way out):
   - **Ad**: a countdown that reaches 1 and starts again at 3.
   - **Cookies**: reject three times.
   - **Update**: stops at 99%; hitting it makes it slower.
   - **Captcha**: mash F ten times.
   - **Wellness break**: not scheduled. It appears when you throw or lose five things within 12 seconds, at most every 90 seconds.
2. The workshop changes:
   - **Mandatory fun** (disco), **ducks** (they rain), **lunch** (the chute shuts), **gravity cut** (88% less), **power saving** (dark, but Santa's eyes still follow you), **belt synergy** (triple speed).
3. More initiatives (`Punish` feature, `src/punish/nuisance.gd`, `src/ui/popup.gd`), each announced, then inflicted, then undone:
   - Windows (F is the only way out): **Mandatory Survey** (day 0; three questions, the answer is always 10 / 10 / 10), **Terms of Service**
     (day 1; mash F to scroll, the terms are updated near the end and you scroll back once), **Reply-All Storm** (day 2; emails pile on the glass,
     F deletes the top one and two more arrive, until the one that says UNSUBSCRIBE is on top).
   - Room: **Fake Shift End** (day 1; "SHIFT OVER!", the music stops, then "...just kidding"), **Mannequin Monday** (day 2; two or three
     3-second freezes: moving costs 400 aura once per freeze), **Fire Drill** (day 2; stand on the marked dot 3 s; at 1.8 s Kevin takes your place once;
     missing it costs 300 aura), **Low Ceiling Day** (day 3; a ceiling comes down to just above your crouched head, 14 s), **Blue Screen of Elf**
     (day 3; a silly fake crash for 4 s, you stand still, nothing is lost).
4. Harsher ones unlock later in the week.
4. The **red button** says DO NOT. Each press costs aura; the 2nd brings ducks, the 3rd an ad, the 4th Kevin, the 5th raises the quota. Then it starts over.

## Formulas

- Number per shift: `min(3 + day, 7)`, spread over 10% to 92% of the shift, never the same one twice, and at least `min_gap` (20 s)
  apart: slot `i` of `n` starts at `first + slack * (i + random) / n + 20 s * i`, with `slack = span - 20 s * (n - 1)`.
- Live rules: a scheduled event waits while 20 s have not passed since the last, and a window waits while another is open or announced, so there is
  never a second window.
- Warning: 1.8 s, enough to let go of something or throw it.

## Edge Cases

- Every window closes by itself, so it can't block a shift for good.
- The shift ends in the middle of one: gravity, chute, light and belt are put back.

## Dependencies

Shift and Quota, Conveyor, Wrap and Ship, Shift HUD.

## Acceptance Criteria

- After a shift ends, gravity, the chute, the light and the belt are normal.
- While no window is open, F stamps presents.
