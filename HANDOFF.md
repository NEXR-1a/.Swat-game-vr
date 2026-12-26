# NE3OB TACTICAL RESPONSE — Project Handoff
Updated 2026-12-26, after Phase 7 code (VR controls & interaction). **Phase 7 code has NOT been run yet.**

## 1. Original 8-phase development plan
1. Project setup and architecture.
2. Playable VR core and NPC systems.
3. Environment and maps.
4. Character development and animations.
5. Missions and gameplay progression.
6. Main menu and UI.
7. VR controls and interaction improvements.
8. Optimization, testing and final APK.

## 2. Completed phases 1–4
- **Phase 1 — Project setup / VR core**: Godot 4 + OpenXR project scaffolding, room-scale VR
  rig with smooth locomotion and snap turn, two tracked hands, the stun-tool weapon (two-hand
  hold, semi/rapid fire, cell reload, sling), grabbable doors, sound system.
- **Phase 2 — NPC systems**: jointed, animated NPC rig; waypoint-based navigation; Suspect AI
  (patrol → investigate → engage ↔ cover → retreat → surrender/stunned → secured); Civilian AI
  (idle → call for help/cower → follow ↔ wait → safe); alert level; player "condition" (health);
  the first mission (rescue operation: secure 4 suspects, escort 3 civilians to a safe zone).
- **Phase 3 — Environment**: the city district — street, walk-in HQ, noodle shop, west alley,
  east drone yard, back service lane; procedural materials; a dressed training house; sky/fog/
  neon lighting and ambience; all static geometry merged into batches for Quest-friendly draw
  calls.
- **Phase 4 — Character development & animation** (this session, additive only, no state
  machines rewritten):
  - Heads now track a point of interest (the player, or the last-known threat position)
    independently of which way the body is facing, instead of only ever looking straight ahead.
  - A small chest lean while an NPC turns on the spot or pivots a corner, for a natural weight
    shift instead of a rigid spin.
  - A brief recoil "flinch" layered on top of whatever pose is already playing when an NPC is
    hit, without changing the underlying pose state.
  - Idle breathing/cower/wave animations are desynced per NPC instance (previously every NPC of
    the same look ticked in lockstep, reading as clones).
  - A second suspect colourway ("suspect_b") sharing the original suspect's armour silhouette, so
    the 4 suspects read as two pairs rather than 4 identical copies; small per-archetype and
    per-instance height variation so NPCs of the same look aren't quite the same size.
  - 6 new automated checks covering the above, added to the existing test suite.

- **Phase 5 - Missions and progression**:
  - `scripts/missions.gd`: 5 operations as data (Night Rescue, Safe Passage, Cold Trail, Scattered,
    Last Convoy). Add an entry to add a mission.
  - Escort witnesses have composure (drains while an engaged suspect has them in sight; 0 = fail).
  - Investigation: `scripts/evidence.gd`, 3 cases scanned by grip, clues identify one suspect.
  - Time limits and tougher suspects (health, morale, aim time) in ops 4-5.
  - Score, S/A/B/C rank, summary board, unlock chain, best results in `user://progress.cfg`
    (`scripts/progress.gd`).
  - In-world blue NEXT OP button beside RESET cycles unlocked ops (locked while running).
    This is a stand-in until the Phase 6 menu.
  - Outdoor suspects can now fall back when hit.

- **Phase 6 - Main menu and UI**:
  - `scripts/menu.gd`: game flow (intro, main, mission select, briefing, playing, pause, settings,
    results), floating panel, controller laser pointer (aim pose + trigger), hover/click haptics,
    hologram room, lazy recentring, pause on menu button or headset-off.
  - `scripts/screens.gd`: every page as real Godot Controls rendered in a SubViewport. Cards and
    briefings are built from `Missions.all()` and `Progress`.
  - `scripts/settings.gd`: turning (snap/smooth/off), snap angle, smooth speed, move speed,
    vignette, master/effects/ambience/interface volume, anti-aliasing, foveation, refresh rate,
    fog. Saved to `user://settings.cfg`.
  - `scripts/comfort.gd`: movement vignette.
  - `Mission` now emits `finished` and `menu_requested`; NEXT OP became the MISSIONS button.
    `menu.skip()` turns the flow off (used by gameplay tests).
  - While a menu is open the tree is paused and `Hand.ui_mode` stops grabbing and actions.

## 3. Exact current project status
- **129/129 automated checks pass** on Godot 4.6.3-stable headless (93 before Phase 6).
- Menu pages were also rendered under xvfb (`tests/shot.tscn` now saves `ui_*.png`) and checked by eye.
- One Phase 5 test line changed: the old NEXT OP check now checks the MISSIONS button.
- Desktop only, simulated hands. Never run on a headset. No APK built.
- Escort checks move witnesses with suspects paused; completion checks restrain suspects by script.
  No mission has been played start to finish against live AI, so difficulty and pars are untuned.

## 4. Godot and OpenXR versions
- **Engine**: Godot 4.6.3-stable (`config/features` in `project.godot` is pinned to `"4.6"` +
  `"GL Compatibility"`). This exact version is downloadable from Godot's GitHub releases
  (`godotengine/godot`, tag `4.6.3-stable`) — confirmed reachable from a sandboxed environment
  with only pypi/npm/github domains open, so it does not need to come from you.
- **Rendering**: `gl_compatibility` renderer (both desktop and mobile), chosen for Quest 3S
  performance headroom ("balanced graphics").
- **XR**: `xr/openxr/enabled = true` in `project.godot`. The actual OpenXR runtime on-device is
  whatever Meta Quest's firmware provides (Meta's OpenXR 1.x runtime) — the project targets the
  OpenXR standard rather than a pinned runtime version.
- **OpenXR vendor plugin**: `godot_openxr_vendors` 5.1.0-stable. Not bundled in the ZIP (the
  `addons/` folder is present but empty) — unzip the asset's `addons/godotopenxrvendors` into
  `addons/` before an actual device build or headset test.
- Export templates for 4.6.3-stable are likewise not bundled and need fetching for an APK build.

## 5. Remaining tasks and known issues
- **Never tested on a headset.** All animation, NPC AI, locomotion and interaction work so far is
  validated only by the desktop test suite with simulated hand input. Expect some tuning once run
  on real hardware (grab distances, turn/comfort settings, frame pacing).
- **No APK has been built.** The `.github/workflows/quest-apk.yml` workflow exists but the
  Android/Gradle export step has never actually been completed or verified end to end.
- **No outdoor cover points**: district suspects stand and fire instead of taking cover.
- **Balance untested**: composure drain, time limits, pars, rank thresholds.
- **No moving background pedestrians** — the city district is populated with the mission's own
  suspects/civilians/staff, but there's no ambient street life.
- **Art and audio are still placeholder-grade** (procedural low-poly geometry, programmer-art
  materials, a small sound set) — fine for prototyping, but flagged as "richer art and audio" in
  the still-open list since Phase 1.
- **No comfort or frame-rate testing on Quest** has been done (vignetting, teleport-vs-smooth
  locomotion options, actual frame times on the headset's GPU).
- **Headset checks for Phase 6**: panel distance and text size, aim-ray angle, menu button,
  vignette strength, and whether foveation and refresh rate take effect (both can only be applied
  with a live OpenXR session, so tests cover the saved choice, not the effect).
- **Pointer needs Touch controllers**: optical bare-hand tracking/pinch is not set up (Phase 7 candidate).
- **VR controls/interaction polish** (owner's Phase 7) and **optimization/testing/final APK**
  (owner's Phase 8) are untouched, by design — they're later phases.

Sections 3 and 5 above describe the Phase 6 state. Where they differ, section 6 wins.

## 6. Phase 7: VR controls and interaction
The interrupted earlier attempt had saved nothing: the tree was clean at the Phase 6 commit.

**Status: written and reviewed by reading only.** No Godot binary or network download was
available, so nothing was imported, parsed or tested. The 129/129 figure is from Phase 6 and does
not cover this code. Run the **Tests** workflow (`.github/workflows/tests.yml`) first and fix
whatever it reports before any Phase 8 work.

Caution: `quest-apk.yml` (existing) builds an APK on every push to `main`. Push Phase 7 to another
branch until the tests pass.

### Changes
- `project.godot`: OpenXR hand tracking and hand interaction profile enabled.
- `export_presets.cfg`: `meta_xr_features/hand_tracking=1` (optional). Verify the key in Phase 8.
- `openxr_action_map.tres`, hand profile: pinch now drives `trigger` (was `primary`, the
  thumbstick), grasp drives `grip`; aim-activate and `ready` bindings removed. Touch unchanged.
- `scripts/hand.gd`: controller/bare-hand modes, gestures, tracking-loss handling (0.4 s grace).
- `scripts/wrist.gd` (new), `main.gd`: PAUSE / ORDER / MODE pads on each wrist, bare hands only.
- `scripts/weapon.gd`: pinch at magazine well ejects (bare hands); two-hand aim guarded against
  flipping; support hand detaches when too far; releasing main hand frees the support hand.
- `scripts/door.gd`: handle breaks away when left behind; only the holding hand releases; reset and
  grab cancel an NPC swing; no jitter at the hinge.
- `scripts/menu.gd`: aim stays on a button while squeezing/pinching; lasers hide for untracked
  hands; losing both hands pauses.
- `scripts/player.gd`, `comfort.gd`: radial stick deadzone, snap turn ignores mostly-vertical
  pushes, brief vignette on snap turn (follows the vignette setting).
- `scripts/screens.gd`: two hints change wording in bare-hand mode.
- `tests/test.gd`: `phase7_tests` added. `.github/workflows/tests.yml` added.

### Bare-hand controls
| Action | Gesture |
|---|---|
| Menu select | point, pinch |
| Draw tool | fist on it; pinch to fire |
| Doors, evidence, people, magazine | pinch or fist |
| Walk | left hand: pinch empty air and drag |
| Turn | right hand: pinch empty air and drag sideways |
| Eject magazine | off hand pinches the magazine well |
| Pause / order / fire mode | pinch a wrist pad with the other hand |

### Needs a physical Quest 3S
- Controllers and hands are detected, and switching between them works both ways.
- Pinch/fist thresholds. Main risk: a fist reading as a pinch (accidental fire) or relaxed fingers
  reading as a fist while drag-walking.
- Holding the tool in a fist while pinching to fire may not be reliable on real tracking.
- Hand orientation: hands follow the aim pose, so glove and tool angle may look off.
- Drag-walk distance, comfort and fatigue; snap vignette.
- Wrist pad position and reach; accidental presses.
- Tracking loss, controller sleep, headset removal, system menu.
- Door breakaway distance, two-hand feel, pointer stickiness, haptics.
- Frame rate. Also everything in section 5 that was already untested.

### Not done
- No finger-jointed hand model: the existing glove is used in both modes.
- No pinch fallback if the runtime lacks `XR_EXT_hand_interaction`.
- No APK export (Phase 8).
