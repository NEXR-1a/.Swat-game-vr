# NE3OB Tactical Response
Godot 4.6.3 + OpenXR, Meta Quest 3S. Fictional, non-lethal. Desktop-simulated only; not yet tried on a headset.

Phase 1: VR movement, snap turn, gloves, stun tool (two-hand, single/rapid, cell reload, sling), grab doors, sound.
Phase 2: jointed animated NPCs, waypoint navigation, suspect AI (patrol, investigate, engage, cover, retreat,
surrender, restrain), civilian AI (call, cower, follow, wait, safe), alert level, player condition, rescue mission.

Controls: left stick move, right stick turn, grip to hold / restrain / lead, trigger fire,
tool hand A/X drop cell, B/Y fire mode; free hand B/Y shout "Hands up!" (also tells nearby civilians to follow).

Test: godot --headless --xr-mode off --fixed-fps 60 res://tests/test.tscn

Phase 3: neon district (street, walk-in HQ, noodle shop, west alley, east drone yard, back service lane),
procedural materials, dressed training house, sky/fog/neon lighting, ambience, merged static geometry.
Screenshots: xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 res://tests/shot.tscn

Phase 4: character development & animation quality, no new state machines added.
- Humanoid rig: desynced idle breathing/cower/wave per instance (no more lock-step clones), a head
  that tracks a world point (look_at_point/clear_look) independently of body facing, a small chest
  lean while turning on the spot (turn_rate), and a brief recoil overlay on a hit (flinch()) that
  layers on top of the current pose without changing `pose` itself.
- NPC appearance: a second suspect colourway ("suspect_b", same armour silhouette via the `geo`
  shape-family lookup in humanoid.gd so it costs one more cached mesh, not new geometry logic) so
  the 4 suspects read as two pairs instead of identical quadruplets; per-archetype height (BUILD)
  plus a small per-instance jitter so no two NPCs of the same look are quite the same size.
- Suspect/Civilian: head now tracks the threat/the player while the body does its own thing
  (investigate/engage/cover/retreat for suspects; call_help/cower/follow for civilians); stun hits
  trigger a flinch on both.
- tests/test.gd: added phase4_tests() (6 checks) for look tracking, turn lean, flinch and the new
  suspect colourway. 55/55 checks pass on Godot 4.6.3 headless (confirmed in this session).

Phase 5: five operations (rescue, escort, investigation) defined in scripts/missions.gd; score, rank,
unlocks and saved bests. Blue NEXT OP button (staging area) picks the next unlocked operation.
