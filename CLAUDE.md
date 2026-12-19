# Working on Cat-astrophe

- Godot 4.7, GDScript. Push straight to the `claude` branch (not main);
  pushes there deploy the web build to `SFTP_REMOTE_DIR_CLAUDE`.
- Tests: `tools/run_tests.sh` (see README, Tests). They run unthrottled, so
  the full suites take about 20 s: run them before every push. While working
  on one enemy type or mechanic, its section alone is handy
  (`tools/run_tests.sh ai rat`, `tools/run_tests.sh smoke sewer`).
- Time anything in the game with game time (`GameState.game_time()`, frames,
  timers, tweens), never the real clock (`Time.get_ticks_msec()`): the
  unthrottled tests run far faster than wall-clock time.
- New enemy types get a line in `SpawnRules.THREATS`
  (`scripts/enemies/spawn_rules.gd`: how near spawn points they may be placed).
- New enemy types get an `ai_test.gd` section (added to `SECTIONS` and the
  `checks` table) that stands alone: it may not rely on an earlier section.
- Rooms link through portals (openings in a map's outer edge) by
  `tools/world/world.json`. After changing a room map or the world file,
  rebake the room and run `python3 tools/world.py build` (the tests run
  `tools/world.py check`, which fails when data/world.json is stale).
