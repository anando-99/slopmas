# Wind-Up Behaviour

> **Status**: In Design (first version, built for the First Shift milestone)
> **Last Updated**: 2026-12-18
> Values live in `godot/data/`; the numbers here are the starting values and why.

## Overview

Press E and the toy comes alive: it grows googly eyes and does the one thing it was born to do. Building mistakes change how, in ways the player can learn.

## Detailed Rules

1. **E** winds the highlighted toy (or the one you hold). Winding takes 0.5 s with a ratchet sound; pressing again during that time does nothing, and pressing while it runs tops it up.
2. While running, a toy has **googly eyes** and makes its own noise.
3. **Train**: axles are driven, running down over 4 s.
   - crooked wheel: veers; several: wobbles or stalls
   - missing wheel: drags and turns towards the gap; glued wheel: skids
   - no spinning wheels: whirrs sadly and does nothing
4. **Jack-in-the-box**: ticks for 3 s, then **pops** and jumps in the direction the head points.
   - crooked head: jumps sideways; glued head: jumps twice as hard
   - no lid: pops at once, with no warning
   - no spring or no head: a small sad fart and no jump
5. A toy covered with paper **holds its breath**: its wind does not run down until it is uncovered or sealed.
6. Same build, same starting place: same result. No hidden randomness (Pillar 3).

## Formulas

- Wheel torque: `0.6 x wind_left / wind_time` N m per wheel, until the wheel reaches 9 rad/s. Wheel radius 0.16 m, so top speed is about 1.4 m/s and a straight train covers roughly 5 to 7 m: the length of the bench.
- Axle drag 1.5 per second, so it rolls to a stop instead of creeping.
- Pop impulse: `mass x 4.0 m/s` along the head's axis (about 0.8 m high), x2 when the head is glued.

## Edge Cases

- Wound while floating: wheels spin in the air; a jack still pops, and pulls itself out of the magic.
- Toy falls off the table while running: it keeps going on the floor and screams on the way down.
- Wound twice quickly: one wind-up, not two.
- A toy is shipped while running: allowed. Some memos demand it.

## Dependencies

Depends on: Toy Assembly. Used by: Wrap and Ship (breath holding, hopping presents), Inspection (running). Presentation: Comedy Effects (eyes), Funny Sound.

## Acceptance Criteria

- The same train wound 3 times from the same spot ends within 15% of the same distance.
- A straight train veers under 5 degrees; one with a single wheel 25 degrees off veers over 10.
- A jack with a straight head jumps up (sideways drift under 0.3 m); with a 25 degree head it drifts more.

## Added 2026-12-20: bear, rocket, goose

- **Bear** (dance, 6 s): bounces on the spot every 0.45 s. Drifts the way its head leans; each missing paw makes it spin faster.
- **Rocket** (fly): ticks like the jack, then one second of thrust along its nose. Each missing fin adds tumble. No nose: fizzle.
- **Goose** (chase, 8 s): hops at you and bites, which makes you drop what you hold. Each missing wing pulls it off course; without a neck it runs in circles.

## Added 2026-12-20: monkey, drone, nutcracker, vacuum

All numbers in `tuning.gifts.toys`.

- **Cymbal monkey** (clap, 7 s): every 0.9 s it claps (the cymbals move apart 0.4 s before: the tell). Everything within 1.7 m is pushed away, you included (5.5 m/s, `clap_hit`, -80 aura), and every second clap wakes the other finished toys on the bench. Each missing cymbal weakens it (no cymbals: 40 %); a crooked head turns the push sideways; a glued head claps 1.4 x as hard. No arms: fizzle.
- **Drone** (hover, 9 s): wanders at 2 m height. For its last 3.6 s it picks the worst place and says so (`LOW BATTERY. HEADING FOR ...`): the Grinder (45 %), your head (35 %), the chute (20 %; a battery down the chute is a rejected shipment). Over it, the battery drops out for real (a loose part, and the socket is open again: put it back). Each missing leg adds wobble, a crooked dome drifts, a glued dome flies lower. No battery: fizzle. Lifting it stops the dash.
- **Nutcracker** (march, 8 s): marches at the nearer of you and Kevin, and bites when within 0.95 m. You: shoved and made to drop what you hold (-150). Kevin: it lunges at him fast enough to bonk him. No walnut: bites 1.6 x as hard. No head: marches in circles. Missing arms bend its path; a crooked head aims sideways.
- **Robot vacuum** (vacuum, 9 s): drives about, steering at loose parts within 2.8 m and swallowing them (up to 9). When it stops it burps them out in a heap. No bin: it only shoves things. No brush: it drives in circles. No lidar: it turns late. Swallowed parts are lost if it is ground first.
