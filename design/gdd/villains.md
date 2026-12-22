# The Visitors: Krampus, Humbug, the Yule Cat and Mari Lwyd

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/modules/villains.json` (`tuning.villains`); text in `godot/assets/text/villains.csv`.

## Overview

Four visitors, each with its own model, entrance, theme sting, voice, speech bubbles and subtitles, a way of ruining your shift and a way to beat it.
Two come from folklore (Krampus, Austria; the Yule Cat, Iceland; Mari Lwyd, Wales) and one is ours (Humbug). They arrive from the Management closet in the
left wall, except Humbug, who is lowered from the ceiling hatch. `Villains` (a director feature) decides who comes when.

## Player Fantasy

Something enormous and unfair walks in. You know what it wants, you know what stops it, and you have maybe twenty seconds to do it
while the quota is still running.

## Detailed Rules

1. Monday: nobody comes, except a harmless teaser. About halfway through, the closet door opens a crack, two eyes appear in the dark and something writes. Gretchen says so first.
2. From Tuesday one visit per shift, two on Thursday, all four on Christmas Eve (day 4, one after another, two may overlap, Krampus last). A new week adds one (at most four).
3. Each visitor comes at most once per shift. Never two at once except on Christmas Eve. Krampus is likelier when you have rejections or low aura; Humbug when presents exist.
4. Gretchen announces the visitor two seconds before. A visit lasts 60 seconds at most, then the visitor leaves by themselves.
5. `Villains.summon(id)` ("krampus", "humbug", "cat", "mari") starts one directly (also during tests and outside the schedule).
6. Events for each, `<id>_arrive`, `_hit`, `_beaten`, `_won`, `_left`, plus extras (`humbug_unwrap`, `humbug_lights`, `cat_push`, `mari_good`, `mari_bad`). Beating one: airhorn, confetti, chat, big text, Gretchen.
7. Visitors are CharacterBody3Ds with mask `Part.WORLD`, walking round the bench as Kevin does; things you throw are felt by an Area3D (3 m/s or faster counts as a hit).

### Krampus
Hunts you at 1.25 m/s, every footstep shakes the screen and rattles the bench. Caught (1.25 m): into the sack (dark, muffled, 4 s), carried to the farthest corner, dumped
(thrown across the floor). Costs aura, then 2 presents off your count, or 15 s off the clock if you have none. **Counters:** three thrown hits (each one he flinches, drops the sack,
takes 2.5 s to pick it up, and gets faster and more offended; the third makes him quit), or a lump of coal (two are put on the bench when he arrives), which he loves: he dances and leaves with it.

### Humbug
Tall, thin, mothball-grey and purple, in a suit that is too small. Walks to the nearest finished present and unwraps it (2.4 s; the present is replaced by a fresh naked toy of the same kind
built with the part factory, so the work is undone, not lost), then every 7 s the next one. When nothing is left to ruin he pulls the plug on the string lights (the bulbs go out; a wall socket
with a plug can be clicked to turn them back on; he will not unplug again for 10 s). **Counters:** Gary the singing fish (`fish`), the cocoa machine (`cocoa`), or a thrown hit send him out with his hands over his ears.

### The Yule Cat
Squeezes out of the closet and sits on what you need most: the wrapping table while you wrap, the chute when something is ready, else the bench. Sitting down flings what was under it. Every 6 s it pushes
one of your things off, while looking at you. Throwing things only annoys it (it pushes faster, down to 2.2 s). **Counters:** a fish (one is put on the bench when it arrives). It chases a fish you carry or throw and eats it when
it reaches it; it also leaves when a fish goes down the chute.

### Mari Lwyd
Knocks three times, hops in, and stops two metres away. When you are holding something (the worst moment) or after 10 s she challenges you. She says a line, you pick one of three answers with
**1 / 2 / 3** (pad: d-pad left / up / right, or X / Y / B), 12 seconds per round, three rounds at most (first to two wins). Each answer is funny; one is the good rhyme, one a dull rhyme, one does not rhyme. The shift goes on behind the panel.
Good: aura. Bad (or out of time): she laughs, then eats the nearest present or raises the quota. Win the battle: quota down by one and a big moment. Lose: `mari_won`. Draw: she shrugs and leaves.

## Formulas

- Visits for day *d*: `visits[d]` (0, 1, 1, 2, 4) plus 1 in a later week, at most 4. Slot times are spread evenly between 15 % and 82 % of the shift.
- Cat push gap: `max(push_min, push_every * annoy_speedup ^ annoyed)`.
- Krampus speed: `speed * (1 + angry_speed * hits)`.

## Edge Cases

- `stop()` (shift over, title): every visitor is freed, the plug is back in, the sack and the rhyme panel close, the player is unfrozen. Safe twice and before `start`.
- Freed parts mid-plan (grinder, chute): every target is checked with `is_instance_valid` and `is_queued_for_deletion`.
- Reduced motion: stomps do not shake the camera, the sack is lighter and does not wobble. Nothing flashes more than once a second.
- A visitor stuck for 2-3 s gives up on the path and goes on with the job.
- Humbug leaves, flees or is stopped: the lights come back by themselves.

## Dependencies

Kevin (walking), Part / PartFactory / Assembly (unwrapping), Wrapping, Elf (frozen, shove), Room (bulbs, chute), Shift (quota, clock), Aura, Sound, Chat.

## Tuning Knobs

All in `tuning.villains` and per visitor: speeds, hits needed, sack time, penalties, unwrap time, push gap, rhyme count and seconds, visits per day, visit length.

## Acceptance Criteria

- Three hits, or a coal, beat Krampus; being caught costs aura plus presents or time, and the player is unfrozen afterwards.
- A present is unwrapped into a toy; the fish song and cocoa hiss send Humbug out; the lights always come back.
- The cat sits, pushes, is only annoyed by throws, and leaves for a fish.
- Mari's battle can be won, lost, drawn and timed out, by keys or pad, with the shift running.
- `tests/integration/villains/villains_test.gd` passes.
