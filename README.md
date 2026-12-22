# SLOPMAS

**Welcome to the North Pole Workshop. Your badge says *Kevin 2*. Please clock in.**

**SLOPMAS** is a first-person physics comedy and workplace-satire game built in **Godot 4.7.2** with **Jolt Physics**. As the newest seasonal elf hire, your job is simple: pull toy parts off an accelerating conveyor belt, snap or glue-gun them together, wind them up, wrap them in floppy paper, and drop them down the delivery chute.

The catch: **the toys have opinions, and North Pole HR keeps rewriting the rules mid-shift.** Physics stays consistent and learnable; only management is allowed to be unfair, and management admits it.

---

## What Happens on Your Shift

- **Monday to Christmas Eve Campaign (plus Coal Mine & 3 Endings):** Survive five escalating shifts under the deadpan wall-mounted gaze of Gretchen from HR. Meet daily quotas while mid-shift memos flip inspection rules ("Tape is rationed", "Ship upside down", and worse) and Week 2+ adds workshop themes, daily contract clauses, and bizarre customer special orders. Rack up three write-ups and you serve a 90-second punishment shift in the **Coal Mine** before returning to the floor. Finish Christmas Eve to earn one of three endings: **Promoted**, **Survived**, or **Fired**.
- **9 Wind-Up Physics Toys & Floppy Wrapping:** Assemble **Wooden Trains**, **Jack-in-the-Boxes**, **Dancing Bears**, **Robot Vacuums**, **Rockets**, **Cymbal Monkeys**, **Chaotic Geese**, **UFO Drones**, and **Nutcrackers** using snap sockets—or bodge them with the glue gun. Every crooked wheel, tilted head, or missing fin physically changes how the toy drives, pops, launches, claps, vacuums, hovers, or chases you. Drape soft-body wrapping paper over the result, tape it down, stamp it, and ship it—even if it is still hopping inside the parcel.
- **Living Gifts:** Ten wrapping paper designs and eight gift personalities (needy, gangster, HR, existential, influencer, dictator, diva, conspiracy) with over 300 speech-bubble lines. Leave a wrapped present sitting too long and it mutters, rattles, sprouts legs, headbutts or latches onto your mitten, huddles with other angry gifts for a gang leap—or crawls back out of the chute holding a complaint form.
- **Kevin & Four Uninvited Visitors:** Your coworker **Kevin** sneaks across the floor to steal parts, toys, and wrapped presents (bonk him with junk or leave a banana peel in his path). From Tuesday onward, four folklore and workshop visitors arrive with distinct counters:
  - **Krampus** — stomps in to stuff you in his sack; land three thrown hits or bribe him with coal.
  - **Humbug** — unwraps finished presents and unplugs the lights; chase him off with Gary the singing fish, the cocoa machine, or a well-aimed throw.
  - **The Yule Cat** — sits on whatever station you need and bats items onto the floor; lure it away with a fish.
  - **Mari Lwyd** — challenges you to a timed three-round rhyme battle while the shift clock keeps running.
- **HR Chaos, the Wheel of Consequences, Gift-Cha & The Moon:** Deal with popups, compliance surveys, fire drills, fake crashes, disco and low-gravity initiatives, the **Wheel of Consequences** (12 wheel-spun gags from Cone of Shame to Compliment Freeze), the Aura-only **Gift-Cha** capsule machine (complete with 10-pull pity and Legendary receipts), and **The Moon Trip**—stand idle for 60 seconds and HR wraps *you* and fires you to Moon Branch.
- **Conveyor Guns & Big Santa:** Every 10–15 parts on the belt, a handgun or an AK-47 rolls into the workshop. Discharge too many rounds—or shoot Gretchen's monitor—and you wake **Big Santa** upstairs, triggering a full workshop break-in and permanent termination in the Naughty Wing.
- **Break Room Progression & Replay Modes:** Spend **Aura** earned from shifts, streaks, and personal **KPI** slips in the **Break Room** on 13 multi-level tools, 19 first-person and workshop cosmetics, and 14 useless items for the Shelf of Nothing while filling out your **Employee File**, **Collection**, 26 milestones, and 42 badges. Unlock **Overtime** (endless time-attack with a personal-best ghost and escalating absurdity ladder) and **Shift of the Day** (deterministic date-seeded daily challenge with a shareable emoji result grid).
- **Comfort & Accessibility:** Includes a **Reduced Motion** toggle (disables camera shake, FOV kicks, tilts, and heavy rattle), a **Brainrot** toggle (hides live chat and the Attention Retention second screen), FOV slider, mouse sensitivity, and Y-axis inversion.

---

## Controls

All actions work with Keyboard + Mouse or Gamepad (registered at startup in [`godot/src/core/controls.gd`](godot/src/core/controls.gd)):

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move | `W` `A` `S` `D` | Left Stick |
| Look | Mouse | Right Stick |
| Lift / Drop / Grab Paper / Interact / Fire Gun / Peek / Moon Hop / Advance Review | `Left Click` | `A` (South) |
| Throw Held Object | `Right Click` | `RB` |
| Rotate Held Object | Hold `R` + Mouse | Hold `LB` |
| Move Held Object Farther / Nearer | `Scroll Up` / `Scroll Down` | `D-Pad Up` / `D-Pad Down` |
| Glue Part / Apply Tape | `G` | `X` (West) |
| Wind Up Toy | `E` | `Y` (North) |
| Stamp Present / Dismiss HR Popups | `F` | `B` (East) |
| Mari Lwyd Rhyme Battle Choices | `1` / `2` / `3` | `D-Pad Left` / `Up` / `Right` (or `X` / `Y` / `B`) |
| Pause / Free Mouse Cursor | `Esc` | `Start` |

> **Workshop tips:** Whip the mouse (or strafe back and forth) to shake off a biting present. Hold `Left Click` / `A` to peek through the lid during a Moon Trip—or to skip repeat Big Santa sequences after you have seen it once.

---

## Videos

- [Trailer](https://github.com/anando-99/slopmas/releases/download/v1.0.1/SLOPMAS-trailer.mp4) (1:26)
- [Gameplay demo](https://github.com/anando-99/slopmas/releases/download/v1.0.1/SLOPMAS-demo.mp4) (1:47): one gift, then the moon

---

## Download (Windows)

Get `SLOPMAS-windows.zip` from the [latest release](https://github.com/anando-99/slopmas/releases/latest), unzip it and run `SLOPMAS.exe`. The game is not code-signed, so Windows may warn you the first time: choose **More info**, then **Run anyway**. Needs a 64-bit PC with a graphics card that supports Vulkan.

---

## Running from Source

### Requirements
- **Godot 4.7.2** (Forward+ renderer, Jolt Physics enabled in [`godot/project.godot`](godot/project.godot))
- **Git LFS** (audio `.wav`, 3D `.glb`, and font `.ttf` assets are tracked with Git LFS — run `git lfs pull` after cloning)

### Launch
Open `godot/project.godot` in Godot 4.7.2 and press **F5**, or run from the repository root:

```bash
godot --path godot
```

To launch windowed at 1280×720:

```bash
godot --path godot --windowed --resolution 1280x720
```

---

## Optional: Regenerating Assets & Running Tests

All `.wav` audio files and `.glb` 3D models are already committed in `godot/assets/`, so neither Rust nor Blender is needed to play.

### Procedural Audio (`tools/sfxgen`)
A zero-dependency deterministic Rust synthesizer generates every sound effect, gibberish voice syllable, and public-domain carol arrangement:

```bash
cargo run --manifest-path tools/sfxgen/Cargo.toml -- godot/assets/audio
cargo test --manifest-path tools/sfxgen/Cargo.toml
```

### Procedural 3D Models (`tools/models`)
Headless Blender Python scripts generate the rigged GLB models in `godot/assets/models/`:

```bash
blender -b -P tools/models/villains.py
blender -b -P tools/models/santa.py
```

### Automated Test Suite (`gdUnit4`)
Run the unit and integration suite headlessly via gdUnit4 6.2.3:

```bash
godot --headless --path godot -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

Build the Windows download (needs the Godot 4.7.2 export templates):

```bash
mkdir -p build/windows && godot --headless --path godot --export-release Windows ../build/windows/SLOPMAS.exe
```

Quick headless boot smoke check:

```bash
godot --headless --path godot --quit-after 5
```

---

## Credits & Licences

See [`CREDITS.md`](CREDITS.md) for the full third-party asset and licence ledger (Barlow Condensed and Courier Prime Bold under SIL OFL 1.1; gdUnit4 under MIT; all audio, music arrangements, and 3D models are original work using public-domain melodies).
