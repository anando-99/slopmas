<!-- PROTOTYPE - NOT FOR PRODUCTION -->
<!-- Question: Can we wrap a toy in floppy paper using Jolt SoftBody3D at 60 fps without it glitching? -->
<!-- Date: 2026-12-18 -->

# Spike note — wrapping

**Question:** Can we wrap a toy in floppy paper using Jolt SoftBody3D at 60 fps without it glitching?

**Result:** YES technically (provisional). One 20x20 sheet costs about 0.3 ms per frame and 20 moving
sheets 0.57 ms (headless, Apple M5). Nothing passed through the toy. Numbers and limits: `README.md`.
Not answered: whether wrapping by hand is fun, and the cost on a low-end PC.

**What to do next:**
- Use soft-body paper in the first milestone build; keep the animated version as the fallback.
- Give every toy a simple box for paper to collide with.
- Once a present is sealed, consider freezing its paper into a plain mesh.
- Judge the fun at the first milestone build. Test on a low-end PC before the vertical slice.
