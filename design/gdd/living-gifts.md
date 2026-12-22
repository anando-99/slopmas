# Living Gifts: Papers, Talk and Fights

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-20
> Values live in `godot/data/modules/gifts.json` under `tuning.gifts`; the numbers here are the starting values and why.

## Overview

A stamped toy becomes a present: one of ten wrapping papers, a ribbon cross, a bow and a gift tag, on top of the player's own sloppy paper. Presents, finished toys and now and then junk have personalities and talk in speech bubbles. A present left lying around gets impatient, then attacks. Class `Gifts` (`src/gifts/gifts.gd`) is a feature: `setup`, `start(day)`, `stop()`.

## Player Fantasy

You wrap something and it starts having opinions. Leave it alone and it sulks, shakes, grows legs and headbutts you while you hold a duck. You are furious, and so is the present.

## Detailed Rules

1. **Paper.** Pulling a sheet picks one of 10 designs at random and shows its name. The sheet is that paper until stamped. Stamping bakes the draped sheet (still crooked) and adds ribbon, bow and a tag with a silly addressee on top. Facts are unaffected.
2. **Talkers.** Presents, finished toys, and 30 % of junk get a personality (needy, gangster, hr, existential, influencer, dictator, diva, conspiracy), kept for life. At most **3 bubbles** at once; a soul speaks at most every 3 s. Triggers: lifted, thrown, dropped, taped, stamped, left lying (idle), carried near the Grinder or the chute, stolen by Kevin, next to another talker (one opens, the other answers), you stand still for 6 s, held while angry, muttering, attacking, stunned, farewell, back from the chute. Every personality has 2 lines for each of 18 events (more than 300 lines, `GIFT_<KIND>_<EVENT>_n`). Voices are squeaky gibberish, 4 voice sets, pitched per personality.
3. **Impatience.** A present that is not held, not on the belt and not Kevin's loot gathers anger by the second. Thresholds by day (Mon to Fri): mutter 34/26/20/15/12 s, shake 60/46/36/28/22 s, attack 90/68/52/40/32 s. Muttering is bubbles only; shaking adds eyes and mouth popping out of the paper, steam and a rattle; attacking adds legs and fists.
4. **Whether it attacks** is rolled at the attack threshold: chance 0.3/0.5/0.7/0.9/1.0 by day, and at most 1/1/2/3/4 attackers at once. A present that doesn't dare tries again after 20 s. Rare on Monday, regular by Thursday.
5. **Attack.** It faces you and hops at you (every 0.85 s). Close enough, it either **headbutts** (shoves you 5 m/s, you drop what you hold, aura -150, event `gift_attack`, then a 2.2 s pause) or, for biters (about 40 %), **bites the mitten** (aura -100, `gift_chomp`). A biter hangs on your right hand for at most 9 s, you cannot hold anything, and it chomps.
6. **Gang.** Three attackers within 5 m huddle for 1.3 s (announced: big text and shouting) and then leap together. If any reaches you within 0.9 s you are shoved 8 m/s, drop everything and lose 300 aura. If you walked out of the way nothing happens. They are then dazed for 7 s.
7. **Counters.** (a) **Lift it**: it stops attacking, struggles and shouts, but can be shipped angry. (b) **Throw something at it** (3 m/s or faster): stunned for 3.2 s, anger resets to muttering, `gift_calmed` +100. (c) **Ship it**. (d) Against a bite: **shake it off** with fast mouse movement or by jumping left and right 5 times; it flies off and is dazed, +100 aura.
8. **Angry shipment.** A present that was shaking or attacking when it reaches the chute pays aura +600 (`angry_shipped`) and gets a farewell insult in a bubble at the chute.
9. **Crawling back.** A rejected present may be copied back out of the chute after 2.5 s, with a complaint form held up and already angry. Chance by day 0/12/20/30/40 %, one at a time. Shipping it again is judged again (same facts); the Grinder gets rid of it without a verdict.

## Formulas

- Anger gained per second: 1 while lying around, 0 when held or carried by Kevin.
- Bubble life: 3.4 s; voice syllables: `clamp(letters / 3, 2, 10)` at 0.085 s apart, pitch = personality pitch x 0.92..1.1.
- Bite shake meter: `speed / 2400 px/s x 0.8` per second above the threshold, +0.2 per direction flip; decays 0.35 per second; full at 1.0.

## Edge Cases

- Facts are sealed at the stamp: an attacking present is judged exactly like a calm one. Upside down is still read at the shipping moment, and attackers stay upright.
- A biting present is hidden (`covered`, no collision) and drawn as a small copy on your mitten, so Kevin, the Grinder, the paper and Inspection never see it. It reappears at your hand when it lets go.
- The shift ending, going to the title, `stop()` twice: bubbles, faces, biters, pending crawlers are freed. Freed presents are always checked.
- Reduced motion: no extra camera effects are added; the rattle is a third as strong.
- No attacks in the Coal Mine, during the briefing or the review.

## Dependencies

Wind-Up Behaviour, Wrap and Ship, Elf-Magic Handling, Kevin (loot), Inspection (verdict at the chute), Aura, Funny Sound, Chat.

## Tuning Knobs

All in `tuning.gifts`: `talk`, `anger`, `attack`, `crawl`, `paper`, `personalities`; aura in `aura` (gift_attack -150, gift_chomp -100, gift_pile -300, angry_shipped 600, gift_calmed 100).

## Acceptance Criteria

- Ten papers, a sheet's paper is visible before the stamp, the stamped present has ribbon, bow and tag (automated test).
- No more than 3 bubbles at once; at least 120 lines (automated test: 18 events x 8 personalities).
- A present goes calm, muttering, shaking, attacking by anger; attacks drop what you hold and cost aura (test).
- A bite can be shaken off and lets go by itself; a thrown pipe stuns an angry present; three attackers huddle (tests).
- An angry present shipped pays and is judged normally; a rejected one can crawl back; `stop()` leaves nothing behind (tests).
