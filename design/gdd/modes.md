# Modes: Overtime, the Shift of the Day, Week Variety, Customer Orders

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/modes.json` (key `tuning.modes`), words in `godot/assets/text/modes.csv`; the numbers here are the starting values and why.

## Overview

Reasons to come back, and a different shift every time. **Overtime** is an endless run from the title screen with a clock that only presents refill. **The shift of the day** is one challenge per calendar day, the same for everyone, worked out from the date alone. **Week variety** gives week 2 and later a theme and a contract clause per day. **Orders** are customers who ask for one exact odd present. All four are built from **twists**: one rule of the room bent for a while, fully undone afterwards.

None of it costs real money, runs on a timer you must obey or punishes staying away. A missed day costs nothing. Overtime and the daily shift never write to the career save.

## Player Fantasy

"One more run, and this time I will not get bitten by the goose." Short runs, a number to beat, a funny tombstone, one press to go again. And each morning the question "what is wrong with the workshop today?".

## Detailed Rules

### Twists (`twists.gd`)
1. 29 twists, each with a `group`, a `kind` and a title, one sentence, and a line for Gretchen. `on(id)` switches one on, `off(id)` undoes it, `clear()` undoes all. Switching one on remembers exactly what it changed and puts that back.
2. Kinds: toy pool (Goose Monday, Train Tuesday, Bear Hug Wednesday, Rocket Science Thursday, Surprise Friday), gravity (Gravity Is On Leave, Gravity Works Doubles), room mood (Lights Out, Mandatory Disco), view (Tunnel Vision, Upside-Down Brain), belt (Espresso, Wellness, Parts Buffet), walk speed (Sugar Rush, Sticky Floor), reach (Noodle Arms), Kevin (identical twin, took a course), pests (Duck Season, Banana Republic), a memo in force all shift (ship in reverse, only the living ship, tape austerity, wheel budget, approachable toys), strictness (Perfectionist Friday), **Silent Shift** (every loud event costs aura), **Already Wrapped** (every part arrives in a parcel; lifting it opens it).
3. Systems that undo things themselves (a chaos event that ends, restoring gravity or the light) are overruled: twists reassert every half second.
4. Two twists of the same `group` never meet in the daily shift.

### Overtime (`modes.gd`)
1. On the title desk once one shift is finished. Starts at once: the elf is at the bench, a train waits there with two wheels missing and the wheels beside it.
2. Clock 90 s. An accepted present adds 18 s, a perfect one 28 s; a rejected one adds nothing. The clock is the card's clock; the quota box shows presents shipped.
3. The belt speeds up with the run (full speed at 420 s, then up to 1.6 times further), so everything gets faster. Every 60 s HR adds one more absurdity from a ladder of ten twists (ducks, Kevin on a course, disco, bananas, the twin, tunnel vision, gravity leave, espresso belt, noodle arms, upside-down brain); after the ladder, a new memo. A memo also arrives every 150 s.
4. Score is the aura earned in the run (combos work as always). Medals: bronze 10 000, silver 30 000, gold 70 000, platinum 140 000 (one perfect present at a high combo is about 10 000).
5. Ghost: the best run's score is stored every 5 s. The sticky tag says how many seconds ahead of or behind the old you the clock is at the current score ("12 s ahead of the old you"), or the old score at this moment while you have none.
6. At the end: "clocked out", 1.8 s later the report: score, medal, time, presents, perfect, absurdities, an epitaph, the five best runs. **AGAIN** is focused and one press away.
7. Epitaphs: sixteen with conditions (bitten, stolen twice, slipped twice, fed the grinder, rejected, glued ...); one of those met is picked at random, else one of seven fallbacks. ("Outlived by a goose.")
8. Tells `&"overtime_over"` with `{"aura": score}`.

### The shift of the day (`daily.gd`)
1. The date (local, no network) alone makes the shift: seed, twists, goal. Same date, same shift, for everyone. The belt's dice are seeded too.
2. Calendar days since 2026-12-21: the first 7 have one twist and an easy goal (ship 3 or 4); after that two twists from different groups and any goal: ship 3 to 5, ship 2 or 3 perfect, ship 3 or 4 without a rejection, or earn 4000 to 9000 aura. Silent Shift always asks for aura (3000 to 5000).
3. 240 s. HR may not move the quota. When the goal is met the clock is cut and the shift ends a second later.
4. Result card: STAMPED or CLOCKED OUT, numbers, one square per present (green perfect, yellow fine, red rejected), and **Copy summary**: a title, a tick or cross, the squares and the time left. No names, no twist, no personal data.
5. The briefing screen has a calendar of the last five weeks: past days (back to 2026-12-21) can be played; tomorrow cannot. Missing a day costs nothing. The best result of a day is kept.
6. Tells `&"daily_done"` with `{"aura": n}` when the goal is met.

### Week variety (`themes.gd`)
1. From week 2: eight themes in turn (Tinsel Audit, Snow Day, Reindeer Wellness, Ugly Sweater Compliance, Candy Cane Lockdown, Mandatory Fun Fair, Year-End Synergy Summit, Cocoa Shortage Awareness). Each has an intro line from Gretchen on Monday, a banner over the belt, props (garlands, bunting, balloons, candy poles, snow, gift boxes, giant mugs, a clothesline of sweaters), a coloured lamp and a music track.
2. Each day from week 2 a **clause**: a mild twist picked from the date of the week and day, announced in the briefing and shown on a sticky tag. Not in the Coal Mine.

### Orders (`orders.gd`)
1. From Tuesday of week 1 (not the first morning), about half the shifts: a pink slip on the wall at 22 to 55 % of the shift: "A train with no wheels. She will understand."
2. 31 orders, each a list of checks on the facts Inspection uses (`toy`, `wheels`, `glued`, `worst_tilt`, `tapes`, `wrapped`, `running`, `upside_down`, plus `missing_<part>`).
3. Shipping a present that fills the order counts as accepted even if Inspection would reject it, tells `&"order_done"` with `{"aura": 2500}` (scored as any news, so the combo multiplies it) and gets a thank-you letter at the review. An unfilled order is withdrawn without penalty and a note says so.

### The title desk
Two notes under the logo, far from the big button: Overtime and the shift of the day (with today's twist). Unseen modes carry a NEW stamp; locked ones show what unlocks them.

## Formulas

- Overtime belt progress: `clamp(t / 420, 0, 1.6)`; belt speed and interval follow the Conveyor's own curves.
- Ghost: with `s` the score now and `reach(s)` the time the best run first had `s` (interpolated between samples), `ahead = reach(s) - t`.
- Daily seed: `(day_index + 1) * 2654435761 + 40503`.

## Edge Cases

- Leaving to the title (Pause) at any moment undoes every twist, the theme and the slip, and puts back the belt, gravity, view, tuning numbers and random seed.
- A broken `<save>.modes.json` is read field by field; bad values are clamped or dropped.
- Dates are validated; a future date or one before the epoch cannot be played.
- Two Kevins may fight over one toy. That is the twist.

## Dependencies

Shift, Conveyor, Chaos, Kevin, Inspection, Aura, Hud lanes, Menu, Title desk.

## Tuning Knobs

`tuning.modes`: overtime (start, ok, book, ramp, max_progress, every, memo_every, medals, ladder), daily (epoch, single_days, seconds, goals), noise (events, cost), banana, ducks, orders (from_day, chance, at, reward), twists, themes, epitaphs.

## Acceptance Criteria

- Every twist leaves tuning, gravity, view, belt and the room as they were (test).
- A date makes the same shift twice; the first week has one twist, later days two of different groups (test).
- Overtime leaves the career file byte for byte as it was (test) and AGAIN starts a new run in one press (test).
- At least 25 orders, 6 themes, 20 twists, each with words (test).
- A filled order is accepted whatever Inspection says and tells `order_done` (test).
