# Punishments: the Wheel, Gift-Cha, Badges and Small Insults

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/modules/punish.json` (`tuning.punish`); the numbers here are the starting values and why.

## Overview

HR has more ways to make a shift worse and one way to make it funnier: all of them are announced, all of them end, and the
player is told what happened to them in a sentence that is worse than the thing. Feature class: `Punish` (`src/punish/punish.gd`).

## Player Fantasy

Furious, then laughing at being furious. Gretchen turns the player's mistakes into a game show.

## Detailed Rules

1. **Wheel of Consequences.** Two rejections in a row, the Wellness Break ending (rage), or `spin()` summon it (automatic only
   while working, at most 3 per shift, 75 s apart, never in the first 20 s). Gretchen announces it; a Blender prize wheel rolls in on its own
   castors, spins 5 s, stops on a harmless neighbour, waits, and creeps one slot further onto the result. Twelve slots:
   - **Cone of Shame** 20 s: view narrowed to a hole, music muffled. **Tiny Elf** 15 s: size 0.35, slow, every step squeaks.
   - **Ice Floor** 12 s: you keep going, glossy sheet over the tiles. **Left-Handed Awareness Day** 10 s: controls mirrored.
   - **Butterfingers** 20 s: what you hold slips out every 2 to 4.5 s. **Clown Shoes** 20 s: honking steps; up to two trips over loose things.
   - **Quota +1**. **Nothing** ("Nothing. Suspicious."). **Compliment**: frozen for 7.5 s while Gretchen is nice to you, which is worse.
   - **The Moon**: calls `go("wheel")` on the feature whose script class is `MoonTrip` (if any); otherwise the wheel says the Moon is closed and spins again.
   - **Kevin's Turn** (he starts a theft now). **Free Banana** (one lands in front of you).
   Public: `Punish.spin(id := "")`, `Punish.inflict(id)`, `Effects.start(id)`.
2. **Gift-Cha** (back left corner, Blender machine with a face). Click: costs 300 aura (refuses when you have less, and mocks you).
   Knob turns, a capsule rolls out, shakes through a 1.9 s drumroll, pops, rarity fanfare, floating text: `LEGENDARY: a receipt`.
   Items by weight: boons (speed boots 30 s x1.4, golden mitten 45 s doubles aura you earn, an instant finished bear, +20 s on the clock,
   Kevin repellent 60 s), curses (tiny, ice, clown shoes, butterfingers, left, interest -250, a free wheel spin) and mostly trash with a rarity.
   **Pity**: counts pulls since the last boon (saved in the badge file), shown on the machine, mocked in words; the 10th pull is always a boon.
3. **Badges.** 37 entries of `{id, event, n}` (+ `sum` or `flag`), counted from `events.happened`; toast with a jingle; file
   `user://achievements.json` (path derived from `save_path` in tests), validated on load (unknown ids, wrong types, negative numbers dropped;
   broken file = empty). A page in the title menu (three across, locked ones show a hint).
4. **Small insults.** (a) After a present is accepted, once per shift at most (30 %), it comes back out of the chute with "WRONG FONT" and the
   quota loses one. (b) The paper roll is sometimes empty (20 % of pulls with a toy on the table): slap it twice. (c) Gretchen's sticky notes: 6 appear on
   walls in the first minute, then one every 45 to 80 s on whatever you are looking at; at most 14. (d) Swear jar: a throw within 8 s of something
   going wrong that is not aimed at Kevin or the chute costs 50 aura and a coin. (e) Poster "Days without crying": +1 per finished shift with
   the quota met and no Wellness Break, else 0.

## Formulas

- Wheel result: weighted pick (`slots[].weight`), `Moon` excluded on a re-spin. Pointer slot = floor(((pi/2 - theta) mod 2pi) / (2pi / 12)).
  The stop is `theta_end - slot_angle`; the creep adds exactly one slot.
- Golden mitten: every gain in `aura.total` is added again once.
- Gacha pity: `pity = 0` after a boon else `pity + 1`; boon forced when `pity >= pity_at - 1`.

## Edge Cases

- Everything that changes the body goes through `BodyMods` (size min, pace and pull multiplied, flags OR-ed); it touches only the fields it changed.
- `stop()` is safe twice and before start; it ends effects, wheel, capsule, notes, toasts, muffle, ice sheet, ceiling, fake crash, and puts Kevin back.
- Reduced motion: the cone is wider and still; no camera movement is added by anything here.
- Nothing flashes faster than once a second (bulbs chase at 1.6 steps per second).

## Dependencies

Main (feature list, events, aura, hud, sound), Elf (size/pace/icy/flipped/frozen), Kevin, Wrapping, Room, Chaos, Menu.

## Tuning Knobs

All of `tuning.punish`: wheel timings and weights, effect durations and strengths, gacha cost and item weights, insult chances.

## Acceptance Criteria

- Every effect ends and gives the body back (`tests/integration/punish/punish_test.gd`).
- `stop()` restores player, HUD, room and music.
- Achievements file survives garbage.
