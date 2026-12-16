# Working on Cat-astrophe

- Godot 4.7, GDScript. Push straight to main.
- Tests: `tools/run_tests.sh` (see README, Tests). For a small change to one
  enemy type or mechanic, run just its section (`tools/run_tests.sh ai rat`,
  `tools/run_tests.sh smoke sewer`); run the full suites when a change reaches
  shared code (the cat, `Enemy`, `EnemyAI`, rooms, the HUD) or several files.
- New enemy types get an `ai_test.gd` section (added to `SECTIONS` and the
  `checks` table) that stands alone: it may not rely on an earlier section.
