# Systems Index: SLOPMAS

> **Status**: Approved (systems and tiers approved by the developer 2026-12-18)
> **Created**: 2026-12-18
> **Last Updated**: 2026-12-20
> **Source Concept**: design/gdd/game-concept.md

---

## Overview

SLOPMAS needs one tight loop (take parts, build, wind, wrap, ship) and a layer of hostile bureaucracy on
top of it. The first milestone, **First Shift**, is one complete shift with two toys: the train and the
jack-in-the-box. Physics systems (assembly, wind-up, wrapping) stay consistent and learnable; only HR
systems (memos, quota, review) are allowed to be unfair, and they admit it. Comedy effects and sound are in
the first milestone because being funny in every action is the point of the game, not a polish step.

Inspection is the hub: it turns a shipped object into a list of facts, and memos only add checks on those
facts. That keeps "unfair rules" as data and stops them from leaking into the physics.

---

## Systems Enumeration

| # | System Name | Category | Priority | Status | Design Doc | Depends On |
|---|-------------|----------|----------|--------|------------|------------|
| 1 | Elf Movement | Core | MVP | Implemented | design/gdd/elf-movement.md | — |
| 2 | Toy Data (inferred) | Core | MVP | Implemented | design/gdd/toy-data.md | — |
| 3 | Elf-Magic Handling | Core | MVP | Implemented | design/gdd/elf-magic-handling.md | Elf Movement, Toy Data |
| 4 | Toy Assembly | Gameplay | MVP | Implemented | design/gdd/toy-assembly.md | Toy Data, Elf-Magic Handling |
| 5 | Wind-Up Behaviour | Gameplay | MVP | Implemented | design/gdd/wind-up.md | Toy Assembly |
| 6 | Conveyor | Gameplay | MVP | Implemented | design/gdd/conveyor.md | Toy Data, Shift and Quota |
| 7 | Wrap and Ship | Gameplay | MVP | Implemented | design/gdd/wrap-and-ship.md | Elf-Magic Handling, Toy Assembly, Wind-Up Behaviour |
| 8 | Inspection (inferred) | Gameplay | MVP | Implemented | design/gdd/inspection.md | Toy Assembly, Wrap and Ship, HR Memos |
| 9 | Shift and Quota | Progression | MVP | Implemented | design/gdd/shift-and-quota.md | Inspection |
| 10 | HR Memos | Gameplay | MVP | Implemented | design/gdd/hr-memos.md | Shift and Quota |
| 11 | Performance Review | Narrative | MVP | Implemented | design/gdd/performance-review.md | Shift and Quota, Inspection |
| 12 | Shift HUD | UI | MVP | Implemented | design/gdd/shift-hud.md | Shift and Quota, HR Memos, Elf-Magic Handling |
| 13 | Comedy Effects | Gameplay | MVP | Implemented | design/gdd/comedy-effects.md | all gameplay systems |
| 14 | Funny Sound | Audio | MVP | Implemented | design/gdd/funny-sound.md | all gameplay systems |
| 15 | Work Week and Write-Ups | Progression | Vertical Slice | Implemented | design/gdd/work-week.md | Shift and Quota, Performance Review |
| 16 | HR Application Form | Narrative | Vertical Slice | Implemented | design/gdd/menus-and-save.md | Shift HUD |
| 17 | Orientation Video and Quiz | Meta | Vertical Slice | Implemented | design/gdd/shift-hud.md | all MVP gameplay systems |
| 18 | Coal Mine | Gameplay | Vertical Slice | Implemented | design/gdd/work-week.md | Elf-Magic Handling, Work Week and Write-Ups |
| 19 | Coworker Elves | Gameplay | Vertical Slice | Implemented | design/gdd/kevin.md | Conveyor, Wrap and Ship |
| 20 | Ragdoll Slips | Gameplay | Vertical Slice | Implemented | design/gdd/kevin.md | Elf Movement |
| 21 | Dialogue and Subtitles (inferred) | Narrative | Vertical Slice | Implemented | design/gdd/funny-sound.md | Funny Sound |
| 22 | Save, Settings and Menus (inferred) | Persistence | Vertical Slice | Implemented | design/gdd/work-week.md | Work Week and Write-Ups |
| 23 | Aura and Live Chat | Progression | Vertical Slice | Implemented | design/gdd/aura.md | all gameplay systems |
| 24 | HR Initiatives (chaos events) | Gameplay | Vertical Slice | Implemented | design/gdd/chaos.md | Shift and Quota, Conveyor, Wrap and Ship |
| 25 | Moon Trip | Gameplay | Vertical Slice | Implemented | design/gdd/moon-trip.md | Elf Movement, Shift and Quota |
| 26 | Villains | Gameplay | Vertical Slice | Implemented | design/gdd/villains.md | Toy Data, Wrap and Ship, Shift and Quota |
| 27 | Living Gifts | Gameplay | Vertical Slice | Implemented | design/gdd/living-gifts.md | Wrap and Ship, Wind-Up Behaviour |
| 28 | Punishments, Gift-Cha, Achievements | Gameplay | Vertical Slice | Implemented | design/gdd/punishments.md | HR Initiatives, Aura |
| 23 | Career Ladder | Progression | Alpha | Implemented | design/gdd/work-week.md | Work Week and Write-Ups |
| 24 | Mailroom | Gameplay | Alpha | Not Started | — | Career Ladder |
| 25 | Toy Testing (provisional) | Gameplay | Alpha | Not Started | — | Career Ladder, Wind-Up Behaviour |
| 26 | Christmas Eve and Endings | Narrative | Alpha | Not Started | — | Career Ladder |
| 27 | Cosmetic Rewards | Progression | Full Vision | Not Started | — | Career Ladder, Save, Settings and Menus |
| 28 | Accessibility and Steam Features (inferred) | Meta | Full Vision | Not Started | — | Save, Settings and Menus |

---

## Priority Tiers

| Tier | Definition | Target Milestone | Design Urgency |
|------|------------|------------------|----------------|
| **MVP** | One complete, funny shift from clock-in to review | First Shift | Design FIRST |
| **Vertical Slice** | A five-shift week across HR Office, Workshop Floor and Coal Mine | Vertical slice / demo | Design SECOND |
| **Alpha** | All departments in rough form | Alpha | Design THIRD |
| **Full Vision** | Rewards, accessibility, store features | Release | Design as needed |

---

## Dependency Map

### Foundation Layer

1. Elf Movement: the player has to stand somewhere.
2. Toy Data: every other system asks it what a part or toy is.

### Core Layer

1. Elf-Magic Handling: depends on Elf Movement, Toy Data
2. Toy Assembly: depends on Toy Data, Elf-Magic Handling
3. Wind-Up Behaviour: depends on Toy Assembly

### Feature Layer

1. Wrap and Ship: depends on Elf-Magic Handling, Toy Assembly, Wind-Up Behaviour
2. Inspection: depends on Toy Assembly, Wrap and Ship, and the active memo checks
3. Shift and Quota: depends on Inspection
4. HR Memos: depends on Shift and Quota
5. Conveyor: depends on Toy Data, Shift and Quota (for its speed)

### Presentation Layer

1. Performance Review, Shift HUD, Comedy Effects, Funny Sound: listen to everything, change nothing

---

## Recommended Design Order

| Order | System | Priority | Layer | Discipline(s) | Est. Effort |
|-------|--------|----------|-------|----------|-------------|
| 1 | Elf Movement | MVP | Foundation | game-designer | S |
| 2 | Toy Data | MVP | Foundation | systems-designer | S |
| 3 | Elf-Magic Handling | MVP | Core | game-designer | S |
| 4 | Toy Assembly | MVP | Core | game-designer | S |
| 5 | Wind-Up Behaviour | MVP | Core | systems-designer | M |
| 6 | Wrap and Ship | MVP | Feature | game-designer | M |
| 7 | Inspection | MVP | Feature | systems-designer | S |
| 8 | Shift and Quota | MVP | Feature | systems-designer | S |
| 9 | HR Memos | MVP | Feature | game-designer, writer | S |
| 10 | Conveyor | MVP | Feature | systems-designer | S |
| 11 | Performance Review | MVP | Presentation | writer | S |
| 12 | Shift HUD | MVP | Presentation | ux-designer | S |
| 13 | Comedy Effects | MVP | Presentation | art-director | S |
| 14 | Funny Sound | MVP | Presentation | sound-designer | S |

---

## Circular Dependencies

- Inspection <-> HR Memos: a memo changes what passes. Resolved: Inspection owns the facts and the check
  function; a memo is only a check name plus text, stored as data. Memos never read physics.
- Shift and Quota <-> Conveyor: the shift sets belt speed. Resolved: the conveyor receives a 0 to 1
  progress number and knows nothing else about the shift.

---

## High-Risk Systems

| System | Risk Type | Risk Description | Mitigation |
|--------|-----------|-----------------|------------|
| Wind-Up Behaviour | Technical, Design | One crooked train drove 2.3 m, then 14.3 m; if results aren't repeatable they aren't learnable | Repeatability test in the test suite |
| Wrap and Ship | Design | Works technically; may be fiddly by hand | Judged at First Shift; animated fallback |
| HR Memos | Design | Could be annoying instead of funny | Every memo is announced loudly, has a grace period, and is doable |

---

## Progress Tracker

| Metric | Count |
|--------|-------|
| Total systems identified | 28 |
| Design docs started | 14 |
| Design docs reviewed | 0 |
| Design docs approved | 0 |
| MVP systems designed | 14/14 |
| Vertical Slice systems designed | 0/8 |

---

## Next Steps

- [x] Approve the systems and tiers
- [x] First version of the 14 MVP design docs
- [x] Build First Shift (2026-12-18)
- [ ] Developer tests First Shift; update the docs from what was learned
