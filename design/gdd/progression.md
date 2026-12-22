# Progression: KPIs, the Break Room, Ranks and the File

> **Status**: In Design (first version, not yet played by a person)
> **Last Updated**: 2026-12-21
> Values live in `godot/data/modules/progress.json` under `tuning.progress`; text in `godot/assets/text/progress.csv`. Both are produced by `tools/progress_gen/gen.py`, then edited by hand if you like.

## Overview

Something to want at three distances. **Now**: three personal KPIs on a slip in the HUD. **This week**: the Break Room, a stop between the review and the next shift where aura is spent from a wallet of its own on tools, looks and useless things. **For ever**: ranks that unlock things, an employee file, a collection with blanks, and milestones. Class `Progress` (`src/progress/progress.gd`) is a feature: `setup`, `start`, `stop`. No real money, no timers, nothing is lost by staying away.

## Player Fantasy

You always have a small stamp within reach, a thing in the catalogue you can nearly afford, and a blank in the collection that makes you curious. A bad shift still pays a bit and still shows how close the next thing is.

## Detailed Rules

1. **Wallet.** `Ledger.wallet` goes up by every *positive* change of `aura.total` while working (polled each physics frame) and by KPI, bonus and milestone rewards. Bad days subtract nothing; spending subtracts only from the wallet. The rank reads `aura.total` and never sees a purchase. (The Gift-Cha machine in `punish` still spends `aura.total` directly; it should spend the wallet.)
2. **KPIs.** At the start of a shift (once the first present has ever been shipped) `Kpis.begin` draws 3 for the slip (one easy, one tricky, one silly) and 3 for the queue (easy, silly, tricky) from a pool of 59. A KPI is eligible only if its `day` has come, its toy is in today's mix, its villains can come (`needs`: `villain_any` = visits today >= 1, `villain_all` = 4, so only Christmas Eve) and its tool is owned (tool KPIs are 3x likelier). Rarely done ones are likelier; the last 8 drawn are avoided.
3. **Kinds.** `count` (event n times, with filters: `flag`, `min`, `part`, `hit_with`, `ship`, `early`, `late`, `memo`, `buzz`), `streak`, `distinct`, `calm` (seconds without an event), `combo`, `quota` (hit it with time to spare), `end` (settles at close of business). The target `n` may be one number or one per day.
4. **Done.** A tick, a green DONE stamp on the row, the reward flying to the pay slip (`tier_pay`: easy 250, tricky 600, silly 400), then the next queued KPI slides in. The third stamp pays the **full slip** bonus (1,500) with a big stamp; the sixth pays 900. A KPI that can no longer be done (`early` passed, quota reached too late, an `end` stat over its limit) is quietly withdrawn and replaced.
5. **Never impossible.** Specific parts (fish, pipe, toilet, chicken, banana) are put on the belt at 8, 40 and 70 % of the shift if none is around; a KPI about a toy appends it to the conveyor's first bags; a popup KPI triggers one at 40 %. A KPI needing visitors or a tool is not drawn without them.
6. **Break Room.** After the review closes (`Main.advance_review`) a desk opens: wallet and this shift's gain, the KPI recap, the "next thing" sticky (the cheapest open offer with a bar and a BUY button) and a binder with tabs TOOLS, LOOKS, USELESS, TEASER SHELF, FILE, COLLECTION. The big BACK TO WORK button has the focus: one press, or Esc, leaves. A visit that buys one thing takes about 10 seconds. It also opens from the pause slip (nothing to go back to). Headless runs skip it (`Progress.stops`).
7. **Buying.** One press. Cash sound, a PAID stamp, the wallet counts down, Gretchen's copy shows. Looks and workshop items cut away to the thing (a camera in the room, or your own hands and hat in view) under an INSTALLED stamp for 1.5 s. Owned looks toggle on press. No refunds (said, not enforced; nothing in the game stops a second look).
8. **Catalogue.** 46 purchases plus Kevin's Fund (8 levels, an endless sink). *Tools* (13, 31 levels) change the game's own tuning as `base + delta` (recomputed, never piled up): reach, second cocoa, bouncy mittens, quick tape, magnet mitten, insoles, stopwatch lanyard, and helpers: banana-proof slippers (uses per shift), a bell on Kevin, the lucky pen (only real flaws, not junk), a parts tray, a wind-up intern, a "please knock" sign (visitor warning). *Looks* (19): mittens, sleeves, hat brim, foam finger in first person; disco corner, Kevin's throne, a statue of you, curtains, neon, rug, fern, a second fish in the room. *Useless* (14): they stand on the Shelf of Nothing and Gretchen mentions them.
9. **Prices.** Under 800 are cheap, up to 2,000 are x1.5, up to 5,000 x2.5, above x4 (set in the generator). Level 2 and 3 of tools, and the big decorations, wait for a rank. At least 20 things cost under 800.
10. **Locks and the teaser shelf.** A level can need `rank` (best rank ever reached), `week`, a milestone (`ms`) or another item (`need`). Locked things sit on the teaser shelf with the lock in words.
11. **Ranks.** Reaching a new best rank starts a ceremony on the next Break Room visit: a PROMOTED certificate, what opens in the catalogue and the workshop gift (rank 3 nameplate, 4 your frame on the wall, 5 trophies, 6 gilded punch clock, 7 tinsel chandelier), then a cutaway of the gift. Best rank never goes down.
12. **File.** Lifetime numbers (shifts, presents, books, KPIs, full slips, earned, spent, falls, bonks, fish songs, best combo...), rank bar, reviewer's note and 26 milestones (`stat`, `owned`, `seen`, `week`), each paying aura, unreached ones shown as ???.
13. **Collection.** Toys, presents (shipped OK), junk, visitors, HR memos, incidents (about 55 entries, from game data). Unseen entries read "???" and a rumour ("Last seen in week 2..."). A first sight shows a small message and ding.
14. **Persistence.** `<save>.progress.json` next to the career save: wallet, owned levels, worn looks, stats, collection, milestones, recent KPIs, first-time flags. Every number is clamped and every id checked on load. It is saved at each review, purchase, 15 s while working, and when leaving a shift. It does not reset on "new hire".

## Formulas

- Wallet gain per frame = `max(0, aura.total_now - aura.total_before) * wallet.rate` (rate 1), plus rewards.
- Tool effect = `base + sum(fx of the owned level)`, per tuning key.
- Goal bar = `wallet / price` of the cheapest open offer, clamped to 1.

## Edge Cases

- Rewards are added to `aura.total` too and marked as seen, so they are not paid into the wallet twice.
- A stray second press cannot book the day twice: `advance_review` returns while the room is open.
- First ever shift: no slip until the guide is done (`_guide`), and the clock for KPIs starts then.
- Reduced motion: no slide, no camera shake, stamps are simply there; the cutaway keeps 1 s.
- Out of the building (moon): the slip hides with the other lane items.

## Dependencies

Aura, Career, Shift, Events, Conveyor (supplies), Kevin (bell, bananas), Elf (arms, hat, slippers), Villains (warn), Hud lanes, Menu (pause button, `menu.file`).

## Tuning Knobs

`kpi.slots`, `kpi.queue`, `kpi.bonus`, `kpi.overtime_bonus`, `kpi.tier_pay`, `kpi.recent`, `kpi.supply_at`, `wallet.rate`, `break.showcase`, item prices and `fx`, milestone rewards.

## Acceptance Criteria

- A simulation of a bad, an average and a good player over ten shifts prints what each gets per shift and nobody finishes one with nothing: something bought, a KPI stamped, a rank, a milestone, a new collection entry, or the next goal at least half paid (`tests/unit/progress/economy_test.gd`).
- Spending never changes the rank; bad days never take wallet away.
- KPIs are never drawn for toys, visitors or tools that cannot turn up; stamp, bonus and queue behave (`progress_test.gd`).
- Every tool, look, item, KPI, milestone and collection entry has words; save round trip and junk files are handled.
- The Break Room opens between review and next shift, every tab builds, one press leaves, and the day is not booked twice.
