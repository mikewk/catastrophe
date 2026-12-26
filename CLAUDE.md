# Working on Cat-astrophe

- Godot 4.7, GDScript. Push straight to the `claude` branch (not main);
  pushes there that change `web/` deploy the web build to
  `SFTP_REMOTE_DIR_CLAUDE`.
- `AGENTS.md` is for the work done on the `Astra` branch. Its working rules
  are the same as the ones here, except the branch: "work on Astra" and
  "CLAUDE.md is superseded" don't apply to Claude, which stays on `claude`
  unless told otherwise. Astra's work comes in by merging it into `claude`.
- Read README.md and the notes in `docs/design/` that bear on the task first
  (listed below).
- Tests: `tools/run_tests.sh` (see README, Tests). For a change to the game,
  run the sections it touches while working (`tools/run_tests.sh ai rat`,
  `tools/run_tests.sh smoke sewer`) and the full suites before pushing (they
  run unthrottled, well under a minute). If the game is unchanged
  (documentation, plans, instructions), skip the tests, before pushing too.
- Builds: for a playable change, run `tools/export_web.sh` (it bumps the
  version) and commit `project.godot` with `web/`. Documentation-only changes
  need no build.
- Deploys: check that the GitHub Actions deploy workflow for the pushed
  commit succeeded. Don't fetch or check the deployed copy of the site;
  testing an export locally is fine.
- Time anything in the game with game time (`GameState.game_time()`, frames,
  timers, tweens), never the real clock (`Time.get_ticks_msec()`): the
  unthrottled tests run far faster than wall-clock time.
- New enemy types get a line in `SpawnRules.THREATS`
  (`scripts/enemies/spawn_rules.gd`: how near spawn points they may be placed),
  with its attack distance (`attack`).
- Level design: never place an enemy within its attack distance of a cat bed
  or a healing beam (`SpawnRules.min_bed_distance`; the baker refuses the room).
- Hazards: a zone with one Thick Coat softens (`Spikes.PRICKLY`) needs another
  for the same surfaces that always hurts (map character `!`).
- Beaten enemies stay beaten until the cat rests (`GameState.beat_enemy`,
  `revive_enemies`), except in the test rooms.
- New enemy types get an `ai_test.gd` section (added to `SECTIONS` and the
  `checks` table) that stands alone: it may not rely on an earlier section.
- Rooms link through portals (openings in a map's outer edge) by
  `tools/world/world.json`. After changing a room map or the world file,
  rebake the room and run `python3 tools/world.py build` (the tests run
  `tools/world.py check`, which fails when data/world.json is stale).
- Controls go through `Bindings` (`scripts/autoload/bindings.gd`): players can
  rebind everything, so never read a fixed key or button for play or menus
  (only the debug shortcuts are fixed).
  Menus use the `nav_*` actions (`Bindings.pressed(event, "nav_ok")`), play
  uses the character actions. Prompts name the live binding for the device in
  use (`ControlHints.binding(action)`), refreshed on `ControlHints.changed`; a
  modal that eats events in `_input` calls `ControlHints.observe(event)` first.
- Anything drawn for the cat is needed for both coats, Sam (ginger) and Rosie
  (tuxedo): the same animation names, frame counts, timing and pivots, with
  the eye colours #0069AA and #0098DC kept for eyes only.
- A downward scratch's reach is fixed (45 px), so pogo spacing never changes;
  side and upward reach can take bonuses
  (`GameState.set_scratch_range_modifier`).
- A run's progress lives in `GameState` and is saved by `Saves` (three slots).
  New progress that should last goes in `GameState.snapshot` and `restore`,
  and emits `progress_changed`. What's the player's rather than a run's is
  saved apart: `user://appearance.cfg` (coat, eyes), `user://bindings.cfg`.
- Cat beds (`bed x y` in a decor file) are save points, one a room; after
  adding or moving one, rebake the room and rebuild the world as above.

- There are two worlds, quite apart: the story (New Game) and the test world
  (Testing, Test World), with their own rooms on the map, quests, NPCs and saved games
  (README, The story and the test world). Tools take `--world test` for the
  second. Story work leaves the test world's files alone; the tests, all but
  `intro`, run in it.
- New rooms: `python3 tools/reach.py <room>` says which ways out each way in leads
  to by plain jumps, `--with dash,wall_jump,dig` with abilities, and `--skill
  perfect` that a gate can't be got past. Check both before baking. What each
  ability must open or keep shut goes in `tools/world/gates.json`;
  `python3 tools/gates.py` checks it over all the story's rooms (the tests run it).
- The introduction is played through by the `intro` smoke section, by single
  jumps. Crumbs the rat is the only thing in it that can hurt the cat, and what's
  gated there must stay out of
  a single jump's reach (`docs/design/introduction.md`).
- What's said about a thing the cat's tried goes in the `Caption` at the top of
  the screen (`Caption.say(node, text)`), not over the thing.
- `WorldData.forget()` rereads the world. Don't give a class with statics a
  `reload()`: called from outside it's Godot's `Script.reload`, which resets them.
- Quests, NPCs and what they say are data (`data/quests.json`,
  `data/npcs/*.json`); progress is the `Quests` autoload's. After changing
  them or placing an NPC, item, object or door, run
  `python3 tools/quests.py check`. Anything the cat presses up at extends
  `Interactable`. A new WorldObject
  goes at its decoration's middle (that's how it finds what to make shimmer).
  Unfinished ones are `"draft": true`, left out of the game.
- `tools/quest_sim.py` (the editor's simulator) follows `quests.gd` and
  `talks.gd`: change a rule in one, change it in the other (the smoke tests'
  `quest_sim` section compares them). A new kind of objective, reward or
  condition also goes in `tests/quest_types.json`, `tools/quests.py` and
  `tools/quest_editor.js`.

## Design notes

| For | Read |
| --- | --- |
| Coats, eye colours, wall and ladder animations | `docs/design/appearance.md` |
| The cat's animation tasks, frame and anchor conventions | `docs/design/character-animations.md` |
| Rebinding, control hints, touch layout | `docs/design/control-hints.md` |
| Scratch reach and effects | `docs/design/scratch.md` |
| Pounce Slam, Thick Coat, cracked floors, hazards that always hurt | `docs/design/abilities.md` |
| Cat beds, their menu, fast travel, saved games, dying | `docs/design/save-points.md` |
| Healing beams (sunlight that gives hearts back) | `docs/design/healing-beams.md` |
| Equipment, transmog (planned; decisions approved so far) | `docs/design/player-customization.md` |
| The story's opening: the house, Biscuit's quest, the lessons, the throwing out | `docs/design/introduction.md` |
| Act 1: regions, gates, cast and quests (a plan) | `docs/design/act-1.md` |
| Act 1: the batches, what's next, the handoff prompt | `docs/design/act-1-tasks.md` |
| NPCs, conversations, quests, items, the journal | `docs/design/npcs-and-quests.md` |
| Arena, the local two-player duel (built on Astra) | `docs/design/arena.md` |
| Music, ambience and sound effects (built on Astra) | `docs/design/audio.md` |
| Achievements (ideas only) | `docs/design/achievements.md` |
| Small things to check | `TODO.md` |
