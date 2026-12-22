# Pacing: the Conductor, the Moments and the Robot Player

> **Status**: In Design (first version, robot-tested, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/pace.json` (`tuning.pace`); text in `godot/assets/text/pace.csv`.

## Overview

Nobody should be bored, lost or buried. Three things serve that:

1. **The robot player** (`godot/tests/robot/`): plays whole shifts through the same doors a person has (walk, look, lift, snap, wind, carry, pull paper,
   tape, stamp, throw, close windows, hit Kevin, beat visitors with their counters) at three skill levels, and a **report** that turns Monday to
   Christmas Eve into one table. It found the snags that stopped the owner on the first day.
2. **The conductor** (`src/pace/conductor.gd`): one director in front of initiatives, visitors, Kevin, angry presents and the wheel. They keep
   their own behaviour, but ask `Conductor.ask(kind, id)` before they begin. With no conductor they work as before.
3. **Moments** (`src/pace/moments.gd`): short bursts of reward for the hands.

## Player Fantasy

There is always one more thing a step away. Something funny happens before the quiet gets uncomfortable, trouble comes in waves with room to
breathe between them, a bad stretch is met with a kind accident, and a good stretch is met with a little more chaos. Throwing a present across
the room into the chute is a flex.

## Detailed Rules

### The conductor
1. **Tension curve.** Every shift has a cap on how much trouble may be going on, as a share of `cap_scale` cost units: calm opening (first 9 %), build-up
   to the peak at 58 %, a breather before the finale, the finale in the last 60 seconds. The cap is also scaled by the day (`day_scale`).
2. **Costs.** Each running trouble has a cost (`cost`, `cost_id`): a visitor or the wheel 3, an initiative or window 2, a theft 1, an angry present 2. A
   new thing may begin only if `load + cost <= cap`.
3. **Crowding.** At most `max_major` troubles at once (2 Monday to Thursday, 3 on Christmas Eve); a minimal gap since the last start.
4. **One headline at a time.** Visitors, the wheel and the heavy initiatives (`headline`) never overlap and wait `headline_gap` after the last one ended.
5. **No repeats.** The same thing waits `repeat_gap`, the same family (all windows, everything dark, everything about gravity) waits `family_gap`.
6. **New things first.** What the player has not met in this career (own file next to the save, `.pace.json`) is preferred when the plan or the director picks;
   after that, whatever was met least.
7. **Mercy.** Somebody behind the pace (or with more rejections than presents) gets a lower cap, longer gaps, and every 40 s a help: the part the toy on
   the bench lacks drops in front of them, and once per shift, late, a kind HR mistake (a rejection becomes a present, or one is counted twice).
8. **Pressure.** Somebody ahead of the pace (or with the quota met early) gets a higher cap and shorter gaps.
9. **Fillers.** When nothing new has happened for `filler.quiet` seconds and nothing is going on, one small thing plays: a toy on the belt says something,
   Kevin dances, a shelf falls, Santa coughs, a package for "Kevin 3", Gretchen mutters, Gary practices, the chat wakes up. 32 of them, no repeats until
   all were seen.
10. **Systems keep their behaviour.** Chaos asks before an initiative or window starts (once a second while refused), Kevin before a theft, Villains before a
    visit, Punish before the wheel spins after rejections, Gifts before a present turns to attack. Refused things simply wait.

### Moments
11. **Chain.** Snaps within 6 s ring a note higher each time (a pentatonic ladder, eight steps), with a small spark; the piece that completes a toy closes the chord.
12. **Perfect toy.** A book-score present gets three quick bells and gold sparks. No words.
13. **Far shot.** A present thrown from 3.2 m or more that goes into the chute gets a call in our own words, a bonus (250 aura, 600 from 4.4 m), a beat of
    slow motion (0.45 s at 30 % speed; none with reduced motion) and confetti. Nothing in the throw range is easy; the physics decide.
14. **Double and triple.** Two presents within 20 s: "DOUBLE DELIVERY", a third: "TRIPLE".
15. **Near miss.** A thrown present that lands within 2.2 m of the chute without going in is noticed: "SO CLOSE. THE CHUTE FELT THAT."
16. **Last present of the quota.** Confetti, fanfare, a line from Gretchen, two seconds of big text. Once per quota.

### The handling fixes the robot found (shared code)
Listed in the table below, each with a test in `tests/integration/pace/`.

## Formulas

- `cap(p) = curve(p) * cap_scale * day_scale[day]`, times `mercy.cap` (0.55) when struggling, `pressure.cap` (1.3) when cruising.
- Struggling: `p > 0.3` and (`expected - accepted >= 0.9` or rejections high); `expected = quota * clamp((p - 0.2) / 0.75, 0, 1)`.
- Cruising: `accepted - expected >= 1.2`, or the quota is met before 80 % of the shift.
- Gaps (`min_gap`, `headline_gap`, `repeat_gap`, `family_gap`) times 1.5 when struggling and 0.7 when cruising.

## Edge Cases

- Mine shifts, the title screen and the briefing: the conductor allows everything (nothing to direct).
- Refused things are asked again: the chaos plan every second, visitors every `retry` seconds, thefts after `kevin_retry`.
- Slow motion is always given back: on a timer that ignores time scale, in `stop()` and when the node leaves the tree.
- A damaged `.pace.json` is ignored entry by entry (wrong types, values forced into 0 to 9999).
- Fillers never start while a window is open, the player is frozen or out of the building, or anything is going on.

## Dependencies

Chaos, Kevin, Villains, Punish (wheel), Gifts, Shift, Aura, Sound, Comedy, Chat, Events.

## Tuning Knobs

Everything in `tuning.pace`: `cap_scale`, `day_scale`, `max_major`, the curve (`calm`, `peak_at`, `finale`, ...), the gaps, `cost`, `headline`, `family`,
`mercy`, `pressure`, `filler`, `fillers`, `moments`; aura for moments (`far_shot`, `far_shot_xl`, `double`, `triple`, `quota_met`). `pace.on` false switches the whole conductor and the moments off.

## Acceptance Criteria

See the table of targets at the end (measured by the robot) and `tests/integration/pace/` (conductor rules, moments, 32 fillers, handling, a whole shift by a robot).

## The final table (robot, before and after)

Run with `godot/tests/robot/report.sh 4 conductor=0|1` (4 shifts per cell, seeds 100 to 103). Full rows for every day in `production/pace-report.txt`.
BEFORE = no conductor, original numbers (belt 4.0 to 2.2 s per part, quotas 2/3/4/4/5). AFTER = conductor and moments on, belt 3.4 to 2.0 s, Christmas Eve quota 4.

| Skill | | presents | quota met | rejected | longest quiet stretch (mean of each day's worst) | most troubles at once | seconds with 3+ troubles | lost to windows, falls, trips |
|---|---|---|---|---|---|---|---|---|
| newcomer | before | 1.1 | 20 % | 1.2 | 95 s | 5 | 9 | 6 % |
| newcomer | after | 1.6 | 30 % | 1.1 | 64 s | 2 | 0 | 7 % |
| average | before | 3.6 | 60 % | 2.1 | 68 s | 4 | 8 | 4 % |
| average | after | 3.3 | 65 % | 2.3 | 29 s | 4 | 1 | 5 % |
| good | before | 2.7 | 40 % | 3.1 | 66 s | 3 | 6 | 4 % |
| good | after | 3.0 | 50 % | 3.0 | 48 s | 3 | 0 | 7 % |

Monday, newcomer (first-day help on): before 1.8 presents, quota met 75 %; after 2.0 presents, 75 %. Monday, average: 100 % before, 75 % after (3.5 presents, first at 21 s, 39 s per present).

### Against the targets

| Target | Measured (after) | |
|---|---|---|
| newcomer ships 1 to 2 on Monday, meets the quota in half the runs | 2.0, 75 % | met |
| average meets the quota on most days | Mon 75, Tue 100, Wed 75, Thu 75, Eve 0 % | mostly; Christmas Eve is not (robot gets stuck with visitors) |
| good sweats from Thursday | good meets only 25 % on Wed to Eve | but the good robot is held back by its own flaws, see below |
| a toy takes 35 to 75 s for average | 37 to 65 s | met |
| never more than 20 s without something new | mean worst stretch 29 s (average), 10 to 47 s per day; fillers fire after 9 s of quiet | not fully: the long ones are the robot stuck, not the game quiet |
| never more than two major troubles at once (Eve: three) | peak 2 for newcomer, 3 to 4 for the others | not fully: wheel consequences, a theft and a window can still stack past the gate |
| no more than a quarter of a shift lost | 5 to 12 % | met |

### Numbers changed, and why

| Value | Before | After | Why |
|---|---|---|---|
| `conveyor.interval_start` / `interval_end` | 4.0 / 2.2 | 3.4 / 2.0 | one toy needed 32 s of belt; a fast player waited about 20 s for the next base |
| `shift.quotas[4]` (Christmas Eve) | 5 | 4 | average robot shipped 2.5 of 5 at best; the quota was out of reach |
| `pace.filler.quiet` / `gap` | none | 9 s / 6 s | nothing happened for up to 25 s while waiting for the belt |
| everything else in `tuning.pace` | none | see pace.json | new |

### What the robot found in the shared handling

| Snag | Where | Fix | Test |
|---|---|---|---|
| A part carried towards a socket near the bench front or under a toy's belly was pinned against the bench side or underside and never clicked on (rocket fins, goose wings, drone legs and battery, monkey cymbals: up to 9 of 9 failed) | `elf_magic.gd` | the held part passes through the world while a toy that needs it is within 1.8 m; collision is given back on let go, click or moving away | `pace_test`: fins reach sockets (fails without the fix), collision comes back |
| The robot's idle clock never reset, so it was wrapped and posted to the moon after 60 s of quiet bench work (20 % of Monday lost) | robot only (the game is right: nobody clicking for 60 s is idle) | the robot presses a key with every action | n/a |
| Waiting for the next toy's parts: dead time of 20 s on Monday and Tuesday | `data/tuning.json` conveyor | faster belt start, fillers | `robot_test` |

Known remaining, not fixed: a jack-in-the-box with spring and head hides the paper roll from the table side (step aside to pull paper); throws from the far side of the room fall short of the chute beyond 5 m (7 m/s, by design); a lunch break with a full hand leaves a present talking to itself.

## Limits of the numbers

The robot is not a person. It is stuck more often than a person (paper grabs, thefts far away, throws at Kevin), it never reads the room twice, and four shifts a cell is little: differences of one present per cell are noise. The table is good for spotting what cannot be met and what is crowded, not for exact balance. The longest quiet stretch is dominated by robot stalls.
