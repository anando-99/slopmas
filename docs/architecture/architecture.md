# Architecture — First Shift

> Godot 4.7.2, GDScript, Jolt. Last updated 2026-12-18. Designs: `design/gdd/`.

`src/main.gd` builds every system and hands each one what it needs. There are no autoloads or singletons.

| Folder | Holds | May know about |
|---|---|---|
| `src/core` | data loading, the `Events` channel, input actions | nothing else |
| `src/rules` | `Shift`, `Inspection`, `Review`: plain logic, no nodes, no physics | data |
| `src/toys` | `Part`, building parts, assembly, wind-up | core |
| `src/player`, `src/workshop` | elf, elf magic, belt, paper, room | core, toys |
| `src/ui`, `src/fx` | HUD, Gretchen, effects, sound | listen only; never change the game |

## Decisions

1. **One announcement channel.** Gameplay calls `events.tell(what, where, info)`; effects and sound decide how to
   react. A new joke for an existing action touches only `src/fx`. Cost: event names are plain strings.
2. **Facts between physics and rules.** A shipped object becomes a dictionary of facts. Inspection and memos see
   only that, so a new memo is one line in `data/memos.json` plus text.
3. **Soft paper, then a plain mesh.** The sheet is a `SoftBody3D` colliding with a box around the toy. Stamping
   copies its shape into an ordinary mesh on one solid body, so finished presents cost almost nothing.
4. **Held parts get their spin set directly.** A torque spring is unstable on light parts (prototype bug, 47 rad/s).
5. **Numbers in `data/*.json`, words in `assets/text/strings.csv`.** Reasons for the numbers are in the design docs.

## Tests

- `tests/unit`: rules and data. `tests/integration`: a robot elf builds, wraps and ships with real physics; a
  monkey elf does random things for two shifts.
- Add `--fixed-fps 60` to the test command to run physics faster than real time (all tests in about 15 s).
