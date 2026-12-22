# Aura, Live Chat and the Attention Channel

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/tuning.json`; the numbers here are the starting values and why.

## Overview

HR has taken a course on the youth. Everything you do is now scored in aura, streamed to a chat that isn't on your side, and shown next to a video of someone else playing a better game.

## Detailed Rules

1. Good things add aura and raise the streak; the streak multiplies. Anything bad ends it.
2. Aura gives a title on the HUD. It never blocks or unlocks anything: it is a KPI.
3. At streak 8 you are an HR-certified sigma: fanfare, sunglasses on Gretchen, chat goes wild.
4. Chat reacts to rejections, slips, Kevin, the goose, memos and initiatives, and fills silence every 4 to 8 seconds. The viewer count climbs when you fail and drops when you do well.
5. After 22 seconds of standing still the Attention Retention Channel opens in the corner. It also plays on the wall all day.
6. Settings has a Brainrot switch that hides chat and the corner video.

## Formulas

- `change = points x streak` for good things (streak 1 to 10, lost after 10 s); bad things are never multiplied.
- By the book 1000, compliant 400, rejected -1000: one rejection undoes one perfect present, a streak undoes ten.
- Titles at -3000, 0, 2000, 6000, 15000, 40000 and 100000.

## Edge Cases

- Winding a toy scores nothing, so it can't be farmed.

## Dependencies

Listens to every gameplay system through Events. Changes nothing in them.

## Acceptance Criteria

- Three clicks in a row score 1x, 2x and 3x; a rejection resets to 1x.
