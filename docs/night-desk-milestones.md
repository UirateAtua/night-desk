# Night Desk milestones (archived 2026-12-31)

The plan for the office story, kept for reference. The active plan is in the README.

The current build is a **systems-complete prototype**. The remaining work is
art direction, horror pacing, and game feel — not features. Milestones are
ordered by ROI per hour of work.

Status legend: `[x]` done · `[~]` in progress · `[ ]` not started · `[!]` blocked

---

### Tier 1 — Highest ROI, do these first

#### M8 — Dynamic VHS Threat Response  `[x]`
**Why:** The VHS/CRT effect is currently uniform, so the eye stops noticing
it within 30 seconds. Real VHS horror (Puppet Combo, Signalis) uses the
effect *dynamically* to create tension.

**Tasks:**
- Add `PostFX.set_threat(float)` autoload method exposing `aberration`,
  `tracking`, `grain` intensities.
- `main.gd` calls `set_threat()` on entity proximity and game-state change:
  - calm → aberration 0.3, tracking 0.0, grain 0.15
  - hunted → aberration 1.2, tracking 0.8, grain 0.35
- Drop internal buffer to **360p or 240p** (verify `block` in `post.gdshader`
  actually produces that at your target window size).
- PSX shader: switch to **Gouraud / vertex lighting** and disable PBR
  normal maps and shadows. PSX had no per-pixel lighting.

**Acceptance:** When entity is within 6 m, tracking band visibly sweeps
the screen. When calm, effect is subtle. Dithering is visible at 720p
window size.

---

#### M9 — Hero Asset Pass (Meshy + CC0)  `[~]`
**So far:** CC0 props, textures and sounds are in (see `CREDITS.md`). Still open:
Meshy props, the corded phone, the ajar filing cabinet, the peephole door, and
photo-sourced textures and recordings.

**Why:** Procedural textures and primitive geometry will never look as
good as hand-authored or AI-generated assets. This is the biggest single
visual gap.

**Tasks:**
- Use **Meshy** to generate 5–10 hero props the player interacts with or
  fears:
  - desk phone with coiled cord
  - filing cabinet, one drawer slightly ajar
  - chair facing the wrong way
  - door with peephole
  - ritual dagger / flesh mound (entity-adjacent)
- Replace `tools/make_textures.gd` output with **CC0 photo-sourced**
  textures (ambientCG, Poly Haven). Downscale to 128² or 256².
- Replace synthesized footsteps, door creaks, phone ring with **CC0
  recordings** from Freesound. List sources + licenses in README.

**Acceptance:** At least 5 Meshy props visible in the level, at least 3
CC0 texture swaps, at least 3 CC0 audio swaps. `CREDITS.md` updated with
source URLs and licenses.

---

#### M10 — Entity Micro-Behaviors  `[x]`
**Why:** The entity has one trigger and one behavior, so it reads as a
trigger, not a *presence*. Micro-behaviors are cheap and create far more
dread than a chase.

**Tasks (each is independent — ship whatever subset you can):**
- **Head tracking** while dormant: entity's head rotates to face the
  player, slower than the player can turn away.
- **Footstep occlusion**: entity footsteps behind a wall are low-passed.
- **Spatial audio**: verify `enemy_step` uses `AudioStreamPlayer3D` with
  strong panning/attenuation so the player can hear *which direction*.
- **Door state drift**: a door that was closed is now ajar when the
  player re-enters a room.
- **Stop-and-listen**: when the player stops moving, entity footsteps
  pause after 0.5 s and resume when the player moves.

**Acceptance:** All implemented micro-behaviors occur at least once in
a playthrough and are noticeable without being scripted jump scares.

---

### Tier 2 — Horror depth

#### M11 — Sound & Occlusion Rework  `[x]`
**Tasks:**
- Occlusion bus with low-pass filter triggered by raycast from listener
  to audio source.
- Reverb zone per room, not globally.
- Dynamic mix: ambient hum ducks under entity footsteps and the phone
  ring so those cues read.
- Add `AudioStreamPlayer3D` for all environmental sources; keep 2D only
  for UI and reverb tail.

**Acceptance:** A sound played behind a closed door is clearly muffled
compared to the same sound in the open. Entity footsteps are always
locatable by ear.

---

#### M12 — Controller Juice  `[x]`
**Tasks:**
- **FOV kick** on sprint (72° → 78° over 0.3 s). Single cheapest feel
  upgrade available.
- **Camera sway** driven by a noise texture, scaled by movement speed
  and threat level.
- **Interaction focus**: subtle zoom or vignette when raycast hits an
  interactable.
- **Hand / held-item model** in the lower viewport corner. Even a 2D
  sprite sells first-person embodiment.
- **Breath audio** looping, pitch/volume tracking the stamina bar.
- **Movement accel/decel** on walk and sprint — currently it's
  instant-on, instant-off, which feels like gliding.

**Acceptance:** Player can feel the difference in the first 10 seconds
of movement. Sprint FOV kick is visible. Stamina exhaustion is audible.

---

#### M13 — Level Sightlines & Loop Variation  `[x]`
**Tasks:**
- Audit every room: no room fully visible from its doorway. Add corners,
  partial walls, furniture blind spots.
- The looping service passage should **change** on each traversal:
  one light source off, one item moved, one door closed that was open.
  Use a small seeded state machine per loop count.
- Verify darkness hides geometry (PSX low-res is your friend here).
- Add at least one "you thought you were safe" alcove per loop where
  the entity can be waiting.

**Acceptance:** Player cannot map the level in one pass. Loop variation
is visible on the 2nd traversal.

---

### Tier 3 — Systems (only if Tier 1–2 land well)

#### M14 — Pencil-Plan as Horror Resource  `[x]`
**Why:** Right now `Q` (pencil plan) is a puzzle. If drawing/erasing
walls can *block the entity's path* or *create a shortcut*, it becomes
a survival resource and a much stronger hook than "rub out the wall."

**Tasks:**
- Pathfinding respects drawn walls as obstacles.
- Erased walls become entity-permeable.
- Limited "pencil lead" resource that refills at specific points.
- UI feedback when the entity's path is blocked by the player's drawing.

**Acceptance:** At least one encounter where the player's pencil
decision directly determines whether they escape.

---

#### M15 — Sanity / Threat Meter  `[x]`
**Tasks:**
- Hidden threat value fills when: player is in darkness, in line of
  sight of entity, or has not completed an objective in N seconds.
- Threat value drives: VHS distortion (M8), camera sway (M12), audio
  mix (M11), and eventually a forced hallucination or behavior change.
- One visible UI indicator (e.g. breath/vision narrowing) so the player
  has something to manage.

**Acceptance:** Player can articulate "I feel worse when I'm in the
dark" without being told. No jump-scare reliance.

---

#### M16 — Environmental Wrongness Escalation  `[x]`
**Tasks:**
- Each objective completed advances a global "wrongness" counter.
- Wrongness affects: lights (on → off → flicker → dead), notes
  (text changes), door states, VHS tracking baseline (M8), ambient
  audio pitch shift.
- This is the cheapest horror in the entire list — it's data-driven and
  requires zero new systems.

**Acceptance:** End-of-game environment is visibly and audibly
different from the start, without a single new asset.

---

#### M17 — Final Polish & Docs  `[ ]`
**Tasks:**
- Main menu with VHS aesthetic.
- Re-tune all audio levels and shadow distances.
- README: controls, how to run, **asset credits/licenses** (extends
  `CREDITS.md` from M9), milestone summary, known issues.
- One full playthrough recorded for verification.

**Acceptance:** Fresh clone → play → credits → quit with no errors.
