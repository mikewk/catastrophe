# Appearance

Title and pause share OptionsMenu. Appearance opens first. The second
section is a controls reference. LB and RB, Q and E, or tapping a tab
switch sections. Back restores the previous menu and keeps the map paused.

The Ginger and Tuxedo cards share one clock. They cycle through all nine
poses without animation labels. Left and right select a coat directly,
accept toggles, and tapping a card applies it. GameState stores the
selection locally in user://appearance.cfg across runs. Ginger is the default.
Changing coats preserves the current pose, frame, and playback progress.
Neither skin changes collision, attacks, abilities, or other gameplay.

The Tuxedo sheets in assets/sprites/player/tuxedo/ match the original
left-facing 80×64 cells. Use the same animation names, timing, frame count
and pivot. After importing changes, run
`godot --headless --script res://tools/build_cat_frames.gd -- --tuxedo`
to regenerate resources/sprites/tuxedo_frames.tres.
