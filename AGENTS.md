# Cat-astrophe development

Work on Astra unless explicitly directed otherwise. The legacy CLAUDE.md
branch instructions are superseded. Read README.md and relevant docs/design/
notes first. Use Godot 4.7.

If the game is unchanged, skip all test suites, including before pushing.
This includes documentation, planning and instruction-only changes.
For game changes, run targeted tests during development and the full
suite with tools/run_tests.sh before pushing.

For playable changes use tools/export_web.sh
and commit project.godot with web/. Documentation-only changes need no build.

For deployment verification, confirm the GitHub Actions deploy workflow for
the pushed commit completed successfully. Do not fetch or verify the deployed
web copy. Local export testing is fine.

Read docs/design/campaign.md and docs/design/introduction.md for the story.
The tools default to the story. Use --world test for the test world.
