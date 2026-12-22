# UI Style: Gretchen's Desk

> **Status**: In Design (first version, not yet judged by a person)
> **Last Updated**: 2026-12-20

## Overview

Every piece of UI is a real object from a cursed HR department: forms, sticky notes, manila folders, rubber stamps, tape, paper clips, receipts, coffee stains. `src/ui/desk.gd` is the kit; `src/ui/ui.gd` has the fonts and colours.

## Rules

1. **Readable first, funny second.** At any moment the player can answer: what do I do now, how much time, how many presents. A joke never sits on top of those three.
2. **Objects, not panels.** If it has no reason to be on a desk, redesign it. Gameplay words in Barlow Black Italic, HR's words typed in Courier, stamps for verdicts, stickies for goals and reminders.
3. **Lanes.** Top left: time and the one current goal. Top right: presents, aura. Bottom left: chat. Bottom centre: Gretchen. Right edge: things that arrive and leave (achievements, villain file, effects). Centre: one thing at a time, for a short time; the aim point stays clear whenever the player can work.
4. **Motion has weight.** Paper slides, notes peel, stamps slam. Nothing floats in softly. Nothing flashes. Reduced motion: things simply appear.
5. **The joke is in the detail**: page numbers, form codes, crossed-out words, a signature by Kevin, "page 1 of 4,000". Details reward a second look and are never needed.
6. Text at least 24 px at 1080p; contrast of ink on paper; colour is never the only signal.
7. Everything works with mouse, keyboard and gamepad. Focus is always visible.

## Lanes in code

`src/ui/lanes.gd` owns the lanes: top left (punch card, goal note), top right (quota presents, pay slip, combo fire, write-up slip, memo note), right edge below that (achievement, case file, punishments, corner video), bottom left (chat), bottom centre (key caps, Gretchen's call, villain subtitles) and the centre (one message or verdict at a time, never on the aim point). A full lane shrinks its things, then tucks the least important. Windows and the memo are "solids" the lanes keep out of; on the moon only things marked for the moon stay. Speech bubbles in the world ask `Lanes.place()` for a spot.

## Acceptance Criteria

- A new player finds the next step from a single screenshot.
- With a villain, a popup, an achievement and Gretchen at once, no two pieces of text overlap.
