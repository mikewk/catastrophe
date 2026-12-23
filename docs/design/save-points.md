# Save points and saved games

Cat beds (`CatBed`, a room's `bed x y` decor line, one a room at most) are the
save points.

## Resting

Coming up to a bed finds it. Pressing up there, standing free on the ground,
the cat curls up (0.65 s), the screen dips to black and back, and it's asleep:
hearts, energy and stamina refilled, ailments gone, the room afresh with its
enemies back, the game saved. Any press gets it up, and nothing can hurt it for
a second (no flicker). Enemies can't see or hurt a sleeping cat
(`Player.is_out_of_play`). The paw print on the last bed rested in glows.

Each bed gets a spawn point, `Bed`, so `SpawnRules` keeps enemies clear of it.

## Dying

| Difficulty | Comes back | The room |
| --- | --- | --- |
| Easy | By the portal it came in through | As it was |
| Normal | By the portal it came in through | Afresh |
| Hard | Asleep in the last bed rested in (where the game started, if none) | Afresh |

Everything found is kept. In the test rooms Hard works like Normal.

## What's saved, and when

`Saves` keeps three slots, `user://saves/slot_<n>.json`: `GameState.snapshot()`
(difficulty, abilities, rooms visited, beds found, the last bed, world flags,
upgrades), play time and when it was saved. It writes when the cat rests, and
by itself at the end of any frame with `GameState.progress_changed` (an
ability, a new room, a bed found, a world flag, an upgrade), and on Exit.
Loading always starts in the last bed. The test rooms aren't saved. Coat, eyes
and controls are the player's, and stay in files of their own.

New progress worth keeping goes in `snapshot` and `restore`, and emits
`progress_changed`. `restore` leaves out what it doesn't know, so rooms and
beds can come and go. Raise `Saves.VERSION` only for a change `restore` can't
read past. The tests use `user://test_saves`.

## The map

Beds found are marked. On Hard the one dying goes back to is gold, with a
pulsing ring. Where a bed is comes from `data/world.json`: run
`python3 tools/world.py build` after adding or moving one.

## Equipment, later

Gear is to be changed only at save points (see
[the plan](player-customization.md)). A menu for it can open from
`Game.rest`, while the cat's asleep (`Player.is_asleep`).
