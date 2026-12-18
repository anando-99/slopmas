<!-- PROTOTYPE - NOT FOR PRODUCTION -->
<!-- Question: Can we wrap a toy in floppy paper using Jolt SoftBody3D at 60 fps without it glitching? -->
<!-- Date: 2026-12-18 -->

# Wrapping Spike

**Status:** concluded, YES (provisional): see `SPIKE-NOTE.md`

## Question

Can we wrap a toy in floppy paper using Godot 4.7's built-in soft bodies (Jolt) at 60 fps without it
glitching? If not, the game uses animated paper instead.

## How to run

From the workspace root:

```
godot --path games/larpmas/prototypes/wrapping-spike-2026-12-18
```

Measurements: `godot --headless --fixed-fps 60 --path . -s res://bench.gd` (about 2 s)

## Controls

There is no crosshair: a yellow dot marks the bit of paper you would grab.

| Input | Action |
|---|---|
| WASD + mouse | Walk and look |
| Left click | Grab the marked bit of paper / let go |
| Scroll | Move it nearer / farther |
| G | Tape it to the train (it must be close to the train) |
| E | Lift the present and turn it / put it back |
| T | New sheet |
| 1-4 | Paper detail: 12, 20, 30 or 40 points per side (starts at 20) |
| B | Paper collides with a plain box / with the exact train |

## Findings so far (Apple M5, no low-end PC tested)

- **Cost:** one 20x20 sheet, headless: about 0.3 ms per frame. 20 sheets, all kept moving: 0.57 ms.
  Drawing cost was not measured; with one sheet on screen the window held 60 fps.
- **Stability:** no point ended up inside the train, also after yanking a corner across it and after
  lifting and turning it. Longest stretch 1.1x to 1.6x, worst on fine sheets with low precision.
- **Looks:** colliding with a plain box looks right. With the exact train shape the cab and chimney poke
  through, because only the paper's points collide, not the surface between them. At 12x12 the cab
  pokes through even with the box.
- **Limits:** paper does not collide with itself, so folds can pass through each other. It never fully
  settles in 5 s (fastest point still about 0.15 m/s).
- `soft_body_point_radius` 0.02 instead of 0.01 changed nothing measurable.
