# The Moon Trip (stand still, become a present)

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/moon.json` (`tuning.moon`); the numbers here are the starting values and why.

## Overview

Stand still for a minute and HR turns you into inventory. You are wrapped, carried down the chute, fired from the North Pole at
the Moon, sent on a short, infuriating errand at Moon Branch, shot back, and dropped out of the hatch above the belt. The shift
clock never stops, so the minute costs a minute and more. Class `MoonTrip` (src/moon/), a feature (`setup`, `start`, `stop`),
with `go(reason)` and `active`, and the events `gift_wrapped`, `moon_launch`, `moon_landing`, `moon_return` (plus `peeked`).

## Player Fantasy

The funniest and angriest minute of the shift. You are furious and you cannot stop watching, because the lid is yours to lift.

## Detailed Rules

1. **Idle.** `main.idle` counts seconds without moving or pressing anything during a normal shift (the 22 s corner video stays).
   35 s: Gretchen warns, a price tag sticks on the HUD, a tape measure sounds. 50 s: second warning, a shipping label with a
   countdown. 60 s: `go("idle")`. Moving or pressing resets it. Never in the Coal Mine, never in the last 10 s of a shift.
2. **Wrapped.** Paper folds over the view from four sides (3D sheets in front of the lens), tape, ribbon, a label
   (FRAGILE (EMOTIONALLY) / TO: THE MOON), a bow. The held item is dropped. You are frozen, but may look about in a small range.
3. **In the box.** Dark cardboard, light through a slit, air holes, Kevin's muffled giggling, a bump every second as you are carried.
4. **Peeking.** Hold use (mouse or pad A) to lift the lid; let go and it closes. What you see is real: the workshop moving by
   (the real room), the chute, the North Pole launch yard and tube with elves waving, clouds, the Earth falling away (it is worried),
   stars, a lost sleigh, a satellite selling KRAMPUS VPN, Kevin waving from a tiny rocket, gifts with eyes watching you, and a Moon
   that grows, follows you with its eyes and opens its mouth.
5. **Fines.** About 1.6 s of peeking draws a visitor to the gap (Kevin's face in the workshop, the guard goose in space, gifts,
   Gretchen), then the lid slams, is taped for 1.8 s, and PLEASE DO NOT PEEK costs 67 aura. Three fines at most per trip.
6. **The Moon** (a real stage at y = 600, low gravity via `elf.pull`, hop with use): Moon Branch with a desk, flag, a take-a-number
   machine, former employees (presents) who talk, Gretchen on a screen, the Earth in the sky. To go home: 3 RETURN TO SENDER stamps
   (take number 68 while the display says 67; one on top of the flag; one at the bottom of a crater), then get on the catapult.
   The one guard goose moves the catapult (announced by a honk one second ahead) up to three times when you get near it, then needs a rest.
7. **Limits.** 75 s on the Moon, then the goose boxes you anyway. Under 10 s left in the shift, the Moon sends you home.
8. **Return.** Catapult, the Moon waves goodbye, the Earth grows, you fall through the hatch onto the belt, the paper rips off.
   Stat line, aura loss (wrapped -300, returned -700), everything restored.

## Formulas

- Trip length for someone who gets it: wrap 5 + carry 5 + launch 3.5 + 1.3 + flight 14 + landing 2 + Moon 30 to 50 + ride and home 6 + fall 2 = about 70 to 90 s.
- Aura: `gift_wrapped` -300, `moon_return` -700, `peeked` -67 each (data `aura`).
- Moon gravity: `elf.pull` 0.17, hop speed 3.4 m/s, so a hop is 3.5 m high and 4 s long (enough to reach the flag stamp at 4.9 m).

## Edge Cases

- The shift ends, you leave to the title, or `stop()` is called in any phase: everything is undone at once (camera, environment,
  gravity, pace, frozen, position, popups, music, muffle). Safe twice and before `start`. Late timers do nothing (generation counter).
- Popups are hidden (alpha 0) during the trip and come back; the shift and the chat go on.
- The room environment is never touched: the flight and the Moon use their own `Environment` on the camera.
- Reduced motion: no shake, no spinning (the box cuts between views through short fades), gentler wrapping (no swing, no slap), no dust.
- Parts and toys in the workshop keep simulating and are not changed.

## Dependencies

Elf Movement (frozen, pull, pace), Elf-Magic Handling (let go; switched off during the trip), Shift and Quota, Aura, Chaos popups, Funny Sound.

## Tuning Knobs

`warn_1`, `warn_2`, `idle_wrap`, `min_left`, every phase time, `moon_limit`, `gravity`, `hop`, `stamps`, `ticket_wait`, `catapult_moves`,
`goose_alarm`, `peek_fine_after`, `peek_fines`, `peek_lock`, `look_yaw`, `look_pitch`.

## Acceptance Criteria

- 60 s idle wraps you; moving at 59 s does not. Warnings come at 35 s and 50 s.
- Peeking shows the outside; letting go closes the lid.
- Every phase can be interrupted by the shift ending or going to the title, and the elf is then back in a normal state.
- It does not start in the last 10 s. After the trip the elf is on the belt with normal gravity.
