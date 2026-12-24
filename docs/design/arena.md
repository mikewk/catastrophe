# Local arena

Title → Arena opens a two-seat join screen. Each distinct controller presses
its bound OK once. The first gets Sam and the second Rosie. The keyboard can
occupy one seat. Removing a controller ends the round and returns the other
input to the first seat. Touch users can leave the join screen. There are
no shared-screen touch controls for combat.

The round starts after three seconds. A knockout wins. OK after the result
starts a fresh round with the same assignments. Pause with Start or Esc.
OK resumes, Back exits to the title. The countdown and upgrades use physics
time and the board stops while paused.

Each cat has nine hearts, Dash, the usual attacks and its own energy and
stamina. A scratch takes half a heart. A special or hazard takes one.
Every 15–20 seconds a random pickup appears on a platform, replacing an
unclaimed one. The nearest cat within reach gets 15 seconds of Double Jump,
Wall Jump, Pounce Slam or 50% more scratch reach. A new pickup replaces the
collector's previous bonus. Opponents can have separate bonuses.

## Implementation

The arena creates two Player scenes. Each uses a separate instance of the
GameState script for combat stats, fixed coat, and device-specific copies
of live bindings. Hurtboxes retain the hazard bit and add a private duel bit
(physics layers 21 and 22). Attack masks target only the other cat.
The camera stays fixed. A 40 by 23 map covers the 640 by 360 viewport with
four pixels of solid border cropped on each vertical edge.

Bake duel_rooftop, duel_barn and duel_alley with tools/bake_room.tscn. Their
shared platform positions keep pickup placement and jump distances consistent.
Run tools/run_tests.sh arena for simulated controller checks.
