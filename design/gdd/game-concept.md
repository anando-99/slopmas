# Game Concept: Larpmas

*Created: 2026-12-17*
*Status: Draft*

---

## Elevator Pitch

> It's a first-person physics comedy where you, a brand-new elf hire, build and wrap
> toys that fight back while North Pole HR keeps rewriting the rules mid-shift, all to
> survive the corporate ladder until Christmas Eve.

---

## Core Identity

| Aspect | Detail |
| ---- | ---- |
| **Genre** | First-person physics comedy; workplace-satire job simulator |
| **Platform** | PC (Steam): Windows and macOS first; Steam Deck friendly later |
| **Target Audience** | Comedy-seekers and streamers who enjoy rage-and-laugh physics games (see Target Player Profile) |
| **Player Count** | Single-player (player architecture kept co-op-ready, co-op not planned) |
| **Session Length** | 30–60 min (one work week); a single shift is 5–8 min |
| **Monetization** | Premium (price not decided) |
| **Estimated Scope** | Large (10–14 months, solo), targeting a Christmas 2027 launch |
| **Comparable Titles** | Trees Hate You (the user's reference, for the rage-to-laughter tone only, not its design); first-person physics-comedy games in general. Sales and market figures: not researched |

---

## Core Fantasy

You are the doomed new hire at the most important workplace in the world, and you
are terrible at it. The toys you build don't do quite what you want; they have opinions,
and HR changes the rules whenever you're close to succeeding. The promise is not
"get good"; it's "something you couldn't have predicted will go wrong, and it will be
hilarious." You improvise, bodge and survive, and the game reacts to every disaster
with deadpan corporate contempt.

---

## Unique Hook

It's like a workplace job simulator, **and also** two layers of surprise collide in
it: the *products* misbehave (systemic toys with learnable physics behaviours that
combine in unscripted ways) and the *rules* misbehave (HR memos flip what counts as
success mid-task). The player fights physics and bureaucracy at once, and the funniest
moments come from the two colliding.

---

## Player Experience Analysis (MDA Framework)

### Target Aesthetics (What the player FEELS)

| Aesthetic | Priority | How We Deliver It |
| ---- | ---- | ---- |
| **Expression** (self-expression, creativity) | 1 | Bodge freedom: glue gun sticks anything to anything; obey or defy memos; your disasters are yours |
| **Challenge** (obstacle course, mastery) | 2 | Quotas, accelerating conveyor, toys that come alive in learnable ways, rule flips |
| **Submission** *(comic sense: being trolled by the game)* | 3 | Gretchen's memos, rigged inspections and performance reviews; unfairness the game admits to |
| **Sensation** (sensory pleasure) | 4 | Squash and stretch, slide-whistle SFX, jiggle bones, Effekseer confetti and explosions |
| **Discovery** (exploration, secrets) | 5 | Finding toy-behaviour combinations and how Gretchen reacts to them |
| **Fantasy** (make-believe, role-playing) | 6 | Being an elf at the North Pole, played as workplace satire |
| **Narrative** (drama, story arc) | 7 | Light career arc (hire, departments, Christmas Eve); no branching story |
| **Fellowship** (social connection) | N/A in-game | Social energy comes from shareable clips and streams, not systems |

### Key Dynamics (Emergent player behaviors)
- Players will deliberately bodge to see how HR judges it ("will a train with a teddy head pass?").
- Players will discover toy-behaviour combinations (a wind-up carrying a jack-in-the-box) and share them.
- Players will gamble on ignoring memos when obeying looks harder than the write-up.
- Players will develop a love-hate relationship with Gretchen and quote her lines.
- Players will clip and share their worst disasters (the failure *is* the content).

### Core Mechanics (Systems we build)
1. **Elf-magic handling**: simple, reliable controls. The object you're looking at is highlighted; there is no crosshair. The highlighted part floats in front of you on a soft spring and stays fully physical (swings, bumps, has weight); scroll changes its distance, R rotates it, and you can throw it. Two goofy visible hands wiggle or flail for the look and hold nothing physically.
2. **Systemic toys**: toys built from parts, each with 1–2 learnable physics behaviours (walks, springs, flops); assembly by snap sockets or the glue gun. Finished toys **come alive when wound up** (axles, motors, springs): crooked, missing or glued parts make them veer, wobble, flip or fall apart.
3. **Wrap-and-ship station**: floppy soft-body paper (spike passed 2026-12-18; animated version is the fallback), tape, labels and a delivery chute.
4. **HR rule engine**: shift quotas, mid-shift memos that change success rules, write-ups, performance reviews, demotion and promotion.
5. **Comedy feedback layer**: player ragdoll slips, Gretchen and Santa barks (gibberish voice plus subtitles), exaggerated animation and SFX.

---

## Player Motivation Profile

### Primary Psychological Needs Served

| Need | How This Game Satisfies It | Strength |
| ---- | ---- | ---- |
| **Autonomy** (freedom, meaningful choice) | Do it right or bodge it; obey or defy memos; how you solve a toy is up to you | Core |
| **Competence** (mastery, skill growth) | Learning how parts and toys behave, and building toys that run the way you meant; quotas get met more often as skill grows | Core |
| **Relatedness** (connection, belonging) | Gretchen as a recurring nemesis; coworker elves; clips shared with friends | Supporting |

### Player Type Appeal (Bartle Taxonomy)

- [x] **Explorers** (primary): poking the systems to find what happens when toys, glue and memos collide.
- [x] **Achievers** (secondary): quotas, performance grades, Employee of the Month, climbing to Santa's Office.
- [x] **Socializers** (tertiary): outside the game, through clips, streams and quoting Gretchen.
- [ ] **Killers/Competitors**: not served; no PvP or leaderboards planned.

**Not for:** players who want precise, responsive controls or competitive mastery, and players looking for a story-driven experience.

### Flow State Design

- **Onboarding curve**: the HR application form (a pure-joke height check, decoy fields), then the fake "Workplace Safety Orientation" video that teaches controls badly, then a Gretchen quiz, then a gentle first shift with one forgiving toy (the wooden train).
- **Difficulty scaling**: within a shift, clumsy precision becomes frantic juggling, then desperate bodging, as the conveyor speeds up. Across shifts: new toy types, harsher memos, more coworker sabotage. Across departments: new tasks that reuse the same controls.
- **Feedback clarity**: performance-review stats each shift; Gretchen's tone shifts with your grade; visible quota counters.
- **Recovery from failure**: failure never costs more than one shift. Missed quotas earn write-ups, not game over; 3 write-ups mean one Coal Mine punishment shift, then back to work.

---

## Core Loop

### Moment-to-Moment (30 seconds)
Float parts over from the conveyor, fit them together (snap sockets, or the glue gun as a
fallback), wind the toy up and watch what it does, then wrap it in floppy paper, tape,
label, and drop the present down the chute.
Every action has physical feedback: squash and stretch, sounds, toys reacting.
Each toy's 1–2 learnable behaviours combine with others in unscripted ways.

### Short-Term (5-15 minutes)
One **shift** (5–8 min): hit the quota while the conveyor accelerates. Around midway a
**memo** flips a rule ("All bears must face west", "Tape is now rationed"). Coworker
elves steal, re-wrap or sleep on the belt. The shift ends with a **performance review**
read back with contempt, plus any write-ups. Choices: proper versus bodge, obey versus defy.

### Session-Level (30-120 minutes)
One **work week**: five shifts, with a Coal Mine detour at 3 write-ups. The end-of-week
review decides promotion or demotion to another department. Natural stopping points
come after each shift and week; a cliffhanger transfer memo is the hook back.

### Long-Term Progression
The **career ladder** through departments: Toy Assembly & Wrapping, Mailroom, Coal
Mine (punishment), Toy Testing *(provisional)*, then Santa's Office on Christmas Eve,
the final rush. The game ends when you survive Christmas Eve, or get fired
spectacularly (alternate endings). Growth is player skill plus cosmetic rewards
(Employee of the Month photo, hats); no stat upgrades *(guessed)*.

### Retention Hooks
- **Curiosity**: the next memo, the next toy, the next department, what Gretchen says next.
- **Investment**: career position (don't want to be demoted), cosmetic rewards.
- **Social**: clips and streams of disasters.
- **Mastery**: better grades as building gets reliable; tougher departments.

---

## Game Pillars

### Pillar 1: Surprise Over Script
The funniest moments come from systems colliding, not canned gags.

*Design test*: When choosing between a scripted gag and a systemic interaction, pick the systemic one.

### Pillar 2: Failure Is the Punchline
Failing must be as entertaining as succeeding; every failure gets a physical, verbal or paperwork reaction.

*Design test*: If a penalty is merely tedious, make it funny or cut it.

### Pillar 3: Fair Physics, Unfair Rules
Physics is consistent and learnable, so the rage feels earned. Deliberate unfairness comes only from HR, and HR admits it.

*Design test*: When choosing between a random physics event and a learnable behaviour, pick the learnable one.

### Pillar 4: Bureaucracy Is the Villain
Workplace satire is the lens for everything; Christmas is the setting, not the joke.

*Design test*: When choosing between a generic Christmas gag and a workplace gag, pick the workplace one.

### Pillar 5: Same Controls, New Job
Every department reuses the same simple handling, with no new control schemes.

*Design test*: If a feature needs new controls, rework it to use the standard handling.

### Anti-Pillars (What This Game Is NOT)

- **NOT combat or enemies to defeat**: it would compromise *Bureaucracy Is the Villain*; the threat is HR, not monsters.
- **NOT random physics glitches as content**: they compromise *Fair Physics, Unfair Rules*.
- **NOT failure that costs more than one shift**: it would compromise *Failure Is the Punchline*.
- **NOT long cutscenes or branching story**: they compromise *Surprise Over Script* and pacing.
- **NOT reindeer, sleighs or outdoor travel**: cut from scope; the whole game is the elf.

*Pillars locked 2026-12-17; the user may revise them as the project proceeds.*

---

## Visual Identity Anchor

*AD-CONCEPT-VISUAL was skipped (Lean review mode). This anchor comes from decisions already made and seeds `/art-bible`.*

- **Direction**: "Cheerful Office Hell": low-poly, flat-shaded cartoon North Pole run like a drab corporate office.
- **Visual rule**: festive on the surface, bureaucratic underneath. Every candy-cane space also has a filing cabinet, a clipboard or a warning sign.
- **Supporting principles**:
  1. *Readable chaos*: toys and parts have bold silhouettes and saturated colours so a pile-up reads at a glance. *Test*: if two props blur together in a pile, change one's colour or shape.
  2. *Squash and stretch everywhere*: animation exaggeration beats realism. *Test*: if an action looks plausible but not funny, push it further.
  3. *Asset-store consistency*: everything fits the CC0 low-poly packs (Kenney, Quaternius). *Test*: a bought asset that breaks the flat-shaded look is restyled or rejected.
- **Colour philosophy**: Christmas reds and greens for the toys, set against beige, grey and fluorescent-white office tones, so the festive things pop against the corporate backdrop.

---

## Inspiration and References

| Reference | What We Take From It | What We Do Differently | Why It Matters |
| ---- | ---- | ---- | ---- |
| Trees Hate You (user's reference) | The tone: frustration you laugh through | No design borrowed; our rage comes from physics plus bureaucracy | Validates rage-as-comedy as an appeal |
| Physgun-style object handling (as a genre convention) | Objects float in front of you and stay physical; reliable to control | Used to build toys that come alive, judged by rule-changing HR | Simple controls keep the rage on the objects and the rules, not on the input |
| Corporate workplace satire | Memos, write-ups, performance reviews, HR deadpan | Set at the North Pole, aimed at an elf | Satire gives the narrator a voice and the failures a frame |

**Non-game inspirations**: workplace sitcoms and office satire (deadpan management, pointless paperwork); slapstick and silent-film physical comedy; corporate training videos (the tutorial parodies them).

---

## Target Player Profile

| Attribute | Detail |
| ---- | ---- |
| **Age range** | 16–35 *(guessed)*; PG-13 humour |
| **Gaming experience** | Casual to mid-core |
| **Time availability** | Short sessions (a shift or a week) on weeknights; streams and binges near Christmas |
| **Platform preference** | PC (Steam) |
| **Current games they play** | Not researched |
| **What they're looking for** | Laugh-out-loud surprise and clip-worthy disasters; a seasonal comedy game to play or stream in December |
| **What would turn them away** | Unfair-feeling physics (random, not learnable); long cutscenes; repetitive shifts with no new surprises |

---

## Technical Considerations

| Consideration | Assessment |
| ---- | ---- |
| **Recommended Engine** | Godot 4.7.2 with GDScript (the user's choice, set up via `/setup-engine`). Built-in Jolt physics; plugins: Effekseer, Dialogue Manager, Phantom Camera, Beehave, gdUnit4, built-in SpringBoneSimulator3D |
| **Key Technical Challenges** | Wind-up toys whose jointed parts (axles, springs, motors) stay stable under Jolt yet misbehave readably; float handling that is reliable but still physical; soft-body wrapping paper (Jolt soft bodies changed in 4.7); first-person player ragdoll and recovery; dozens of rigid bodies on a conveyor at 60 fps; systemic toy behaviours that stay learnable |
| **Art Style** | 3D stylized: low-poly, flat-shaded cartoon |
| **Art Pipeline Complexity** | Low–Medium: CC0 and bought asset packs, Blender CLI for scripted props and retargeting, SpriteCook for 2D UI and textures |
| **Audio Needs** | Moderate: heavy comedic SFX, gibberish voice barks, cheesy public-domain carol arrangements |
| **Networking** | None (single-player) |
| **Content Volume** | About 4–5 departments, about 4–6 work weeks of shifts, about 8–12 toy types, hundreds of Gretchen and Santa lines; about 3–5 hours to finish *(estimate)* |
| **Procedural Systems** | Memo selection and shift composition drawn from authored pools (light procedural variety); no procedural levels |

---

## Risks and Open Questions

### Design Risks
- Systemic chaos may read as random noise rather than comedy (mitigated by Pillar 3: learnable behaviours).
- Shifts may get repetitive; the memo and toy pools must stay ahead of the player.
- Moving-goalpost memos may feel cheap instead of funny if they're not telegraphed with enough wit.

### Technical Risks
- Soft-body wrapping paper is unproven under Jolt in 4.7 (spike test first; animated fallback ready).
- Come-alive toys may be too chaotic to read or too stable to be funny; jointed toys must stay stable under Jolt (building prototype first).
- Conveyor rigid-body counts may threaten the 60 fps / 16.6 ms budget.
- *TD-FEASIBILITY skipped (Lean review mode): technical feasibility not formally reviewed.*

### Market Risks
- Seasonal game: missing the December 2027 window delays launch a full year (not researched).
- Physics-comedy competition and its audience size: not researched.

### Scope Risks
- Writing load (memos, reviews, barks) is large for a solo developer.
- Each department adds a new task, props and toy set; 4–5 departments in about 12 months is tight.
- Animation polish is top priority and labour-heavy.
- *PR-SCOPE skipped (Lean review mode): scope realism not formally reviewed.*

### Open Questions
- Do imperfect builds come alive in funny *and* understandable ways? Answered by the building prototype (the hands prototype was concluded as PIVOT).
- Is soft-body wrapping viable at 60 fps? Answered by the wrapping spike.
- How often can memos flip rules before it stops being funny? Answered by playtesting the vertical slice.
- Which departments make the final cut? Decided at `/map-systems` and after the vertical slice.

---

## MVP Definition

**Core hypothesis**: Players laugh and keep playing when imperfectly built toys come alive in unscripted but understandable ways, and a mid-shift rule change raises the stakes in a single quota-driven shift.

**Required for MVP**:
1. Elf-magic handling (float, distance, rotate, throw; goofy cosmetic hands) plus first-person movement.
2. Conveyor with 1–2 systemic toys, assembly (socket plus glue gun), and wrap/tape/chute (soft-body or the animated fallback).
3. One shift with a quota, one mid-shift memo, and a performance review screen with Gretchen text barks.

**Explicitly NOT in MVP** (defer to later):
- HR application form, orientation video, Coal Mine, coworker elves.
- Multiple departments, promotion and demotion, Santa, endings.
- Final art, voice, music, Effekseer polish, localization.

### Scope Tiers (if budget/time shrinks)

| Tier | Content | Features | Timeline |
| ---- | ---- | ---- | ---- |
| **MVP** | One workstation, 1–2 toys | Handling, build, wind-up, wrap, one shift, one memo, review | About 6–8 weeks (to about Feb 2027) |
| **Vertical Slice** | HR Office, Assembly & Wrapping floor, Coal Mine; 3 toys; a 5-shift week | Full milestone-1 loop: form, orientation, quotas, memos, write-ups, coworkers, ragdoll | About 4 months in (about Apr 2027) |
| **Alpha** | All departments, placeholder art | All features rough, Christmas Eve finale | About 7 months in (about Jul 2027); demo cut for the autumn 2027 Next Fest |
| **Full Vision** | 4–5 departments, 8–12 toys, endings, full writing | All features polished; voice and music; localization-ready | About 12 months (December 2027 launch) |

**If time runs out**: ship Assembly & Wrapping, Mailroom, Coal Mine and Santa's Office (cut Toy Testing first, then reduce the toy count).

---

## Next Steps

- [x] Engine and technology stack configured (`/setup-engine`)
- [x] Hands prototype (`prototypes/hands-concept/`): concluded as PIVOT
- [x] **Prototype core idea** (`prototypes/building-concept/`: wind-up toys that come alive): PROCEED (provisional); wrapping spike: YES (provisional)
- [ ] `/art-bible`: visual identity from the anchor above
- [ ] `/design-review design/gdd/game-concept.md`: validate the concept
- [ ] If prototype PROCEEDS: decompose into systems (`/map-systems`)
- [ ] Design each system (`/design-system [system-name]`)
- [ ] `/create-architecture`, `/architecture-decision`, `/architecture-review`
- [ ] Build the vertical slice in Pre-Production (`/vertical-slice`)
- [ ] Validate the core loop with a playtest (`/playtest-report`)
- [ ] Plan the first milestone (`/sprint-plan new`)
