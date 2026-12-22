# Big Santa: the End of the Career

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/santa.json` (`tuning.santa`); the numbers here are the starting values and why. Text is in `godot/assets/text/santa.csv`.

## Overview

HR has run out of warnings (the guns feature gives up on you and calls `BigSanta.go("shooting" | "shot_hr")`). Santa, who sleeps in the flat above the workshop one night a year, wakes up, comes down through the wall, picks you up, carries you across the North Pole to the Naughty Wing, throws you in a cell and feeds you charcoal until the screen goes dark. Then a Notice of Permanent Termination and one button, RESTART. It is the only way to lose the whole game, and it is meant to be both terrifying and the best joke in it. About 49 seconds; skippable by holding the use action for 1.5 s from the second time it is seen.

## Player Fantasy

You did a thing you were told not to do, and the building itself answers. Everything goes quiet. A footstep you feel in your teeth. Then a man the size of a bus, in bunny slippers and a tank top, deadpan furious, and you are in his fist.

## Detailed Rules

`BigSanta` is a feature (`setup`, `start`, `stop`). `go(reason) -> bool` refuses while it is running, on the title screen (`main.playing` false) and on the moon (`main.away`). `active` mirrors `main.away` so nothing in the building can chase or catch you. Events: `santa_wakes`, `santa_breaks_in`, `santa_grabs`, `santa_dungeon`, `santa_feeds`, `game_over` (info has `reason`, and for game_over the career numbers).

The sequence is a clock-driven state machine (so pausing pauses it, and a test can run it fast with `tuning.santa.speed`). Phases, seconds from the start:

1. **WAKE** (0 to 10). Every other system is stopped first (`main._stop_shift`, the shift is abandoned, magic and toys disabled, the shift clock frozen). The snoring from above, audible for 2 s, stops. A long silence, one creak. Chat goes into ALL CAPS. You turn to look at Kevin, who is hiding under the bench and trembling. Gretchen whispers a last line. Five footsteps, each closer and louder: camera shake, ceiling dust, the string lights sway; the power goes at the fourth, the room is lit only by the night.
2. **BREAK IN** (10 to 14). The front wall is a mosaic of frozen chunks swapped in for the real wall at the start of WAKE. He hits at 0.9 s: about 44 chunks of wall, the ceiling over the hole, everything that hung on that wall (windows, portrait, string lights), a few presents, mugs, planks and ornaments, and every toy in the room fly. The sky behind is a night with a moon and the northern lights, snow blows in. He is 5.5 m tall and has to crouch; his head knocks the ceiling tiles loose as he comes in. He roars and says one line.
3. **GRAB** (14 to 21.8). He walks to you, the open hand comes up under your view, giant fingers close round the camera (they are fixed to it, so you are always inside them), you are lifted to his face. He says one line.
4. **CARRY** (21.8 to 28.4). Dragged at his side across the snow, looking back at the workshop (now with a roof) shrinking, then turned round for a giant candy-cane gate. "NO REFUNDS".
5. **THE CHRISTMAS DUNGEON** (28.4 to 37.4). Stone, candy-cane bars, chains with ornaments, green torches, a toaster-sized barred window with snow, a straw bed shaped like a wreath, skeletons in elf hats in the next cells, a warden elf, a portrait of Gretchen across the corridor labelled *she is watching*. You are carried past the cells, thrown (camera tumbles, thud, straw), the bars slam, the keys jingle away, he says one line.
6. **CHARCOAL** (37.4 to 49.2). You are at the hatch in the door; he squats outside it and glares at you through the bars, a long spoon in his fist and a bucket of charcoal at his feet. Five spoonfuls: "Open wide." Each one: he scoops from the bucket, brings the spoon through the hatch to your mouth and tips it, a crunch and crumbs, the empty spoon goes back, the screen gets dirtier and darker from the edges, the tally on the wall goes up (CHARCOAL: n), a line from Santa or the guard. After the fifth the screen goes black.
7. **NOTICE**. A desk screen (the Menu, screen id `santa_over`): NOTICE OF PERMANENT TERMINATION with the reason, a slip with the numbers of the career that ended (toys shipped, aura, rank, week and day, write-ups, wallet forfeited, charcoal eaten, rounds discharged if `shots` is set), a charcoal-stained coffee ring, a TERMINATED stamp, two sticky notes (Santa and Kevin, or Gretchen if you shot her), and RESTART. RESTART calls `main.start_over()` (career, wallet and tools wiped; seen things and achievements kept), which goes to the title, and then the whole scene is reloaded so the broken building is new. When Main is not the current scene (tests) the building is put back in place instead.

**Skipping**: the flag `seen` is kept in `<save>.santa.json`. Once true, holding the use action for `skip_hold` seconds (a bar and a hint show) jumps to the notice; the first time it cannot be skipped.

**Everything is put back** by `stop()` (shift ends, leave to title, the player quits): the real wall, ceiling and decor (the portrait and bulbs are reparented back, never freed), the environment (sky, fog, sun), the camera, `elf.frozen`, `pull`, `pace`, Kevin, the sound (loops, music, Gretchen's whisper volume), the HUD, `main.away`. Features it builds (the wreck, the outside, the rig, the dungeon, its camera and particles) are freed.

## Formulas

- Total length = 10 + 4 + 7.8 + 6.6 + 9 + 11.8 = 49.2 s (35 to 50 was the brief).
- Debris: at most `debris.cap` (120) loose bodies at once: `chunks` (44) wall + ceiling tiles (about 20) + decor groups and bulbs (about 15) + `props` (24), each source stopping at the cap. A piece sleeping for `life` (9 s) shrinks away over 1.2 s; one that falls out of the world goes at once. Wall and ceiling pieces are on collision layer 128: they hit the world, toys and each other, never the player.
- Voice: a line is `1.6 + 0.04 x characters` seconds (2.5 to 6), spoken as gibberish syllables of the workshop voice at 0.44 to 0.5 times the pitch, one every `0.1 / pitch x 1.3` s.
- The spoon: a child of his hand. `SPOONFUL` in `big_santa.gd` says where the bowl is at each share of `feed.gap`; the fist goes 1.9 m behind it and a two-bone reach (`SantaRig.hold_at`) bends the shoulder and elbow to suit.
- The hand: closes (fingers sweep in over 0.7 s) at `grab.close_at`; the camera rises along an arc to a point 3.4 m in front of his face, looking at it.

## Edge Cases

- `go()` during a popup, a review, the break room: the shift is abandoned and the popup cleared first; the HUD is hidden and kept hidden (resuming from pause cannot bring it back).
- Pause during the sequence works (it is driven by `_process`, so it stops); Back to title from the pause screen runs `stop()`.
- Reduced motion: no shake, no FOV kick, no sway, no tumble in the throw, no trembling in the grip, pieces vanish without shrinking; sounds, dust and the story stay. Nothing flashes faster than once a second (torches breathe slowly).
- A restart while the player is not in the title flow (a test) leaves a clean room; the scene reload only happens when Main is the current scene.
- If the player stands in a corner the giant may stand in a wall: his reach is solved to put the hand under you, not to avoid geometry. He has no collision.
- The sounds exist as `santa_*.wav` and `music_*` from `tools/sfxgen/src/santa.rs`; a missing file is skipped with a warning.

## Dependencies

Main (`_stop_shift`, `away`, `start_over`, the Menu `open_screen`), Room (wall, ceiling, decor, environment, `mood`), Elf, Kevin, Desk and Ui, Toon and Models, Sound (the dungeon carol), Events. The guns feature calls `go()`. Achievements listen to the events.

## Tuning Knobs

`santa.speed` (1), each phase's `len`, the cue times in `wake` (snore_cut, creak, caps, kevin, whisper, steps, dim, crack), `smash.hit` and `roar`, `grab` (stop_at, arm_gap, reach_at, close_at, lift_at, line_at, crouch, reach pose, reach_palm), `carry` (speed, gate_at, line_at), `cell` (throw_at, fall_time, arc, slam_at, keys_at, line_at), `feed` (first, gap, crunch, lumps), `debris` (cap, chunks, life, props), `skip_hold`.

## Achievement ideas (for the Punish module to add; this feature only tells the events)

- **Light Sleeper**: wake Santa (`santa_wakes`).
- **Wall Clause**: he comes through the wall (`santa_breaks_in`).
- **Naughty Wing, Occupied**: reach the cell (`santa_dungeon`).
- **Open Wide**: eat the fifth lump (`game_over` with `charcoal` 5).
- **Sit Through It**: watch the sequence without skipping it (`game_over` with `skipped` false).
- **Single Origin**: skip it and still be told the charcoal came from Pennsylvania.
- **HR Remembers**: be terminated for shooting HR (`reason` shot_hr).

## Acceptance Criteria

- `go()` runs wake, smash, grab, carry, cell, feed and over to the notice with all six events told.
- `stop()` or leaving to the title in any phase leaves the player body, environment, music, camera and the building as they were; no child of the feature is left.
- RESTART leaves the title with a new career.
- Loose pieces never exceed the cap and shrink away.
- Holding use skips it only after it has been seen once.
- With reduced motion the camera never shakes.
