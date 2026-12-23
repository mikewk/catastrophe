# Save points and saved games

Cat beds (`CatBed`, a room's `bed x y` decor line, one a room at most) are the
save points.

## Resting

Coming up to a bed finds it. Pressing up there, standing free on the ground,
the cat curls up (0.65 s), the screen dips to black and back, and it's asleep:
hearts, energy and stamina refilled, ailments gone, every room's enemies back,
the game saved. Any press gets it up, and nothing can hurt it for
a second (no flicker). Enemies can't see or hurt a sleeping cat
(`Player.is_out_of_play`). The paw print on the last bed rested in glows.

Each bed gets a spawn point, `Bed`, so `SpawnRules` keeps enemies clear of it.

## Enemies

An enemy the cat's beaten isn't there when its room's entered again. They come
back, in every room, when the cat rests, when a saved game's loaded (it starts
just rested) and on dying on Hard; on Normal, dying brings back that room's
only, and on Easy none. Saving by itself doesn't. Only enemies placed in the
room count (`Game._leave_out_beaten`): what they turn into, split into or call
up isn't there on coming back either. One that's only hurt is whole again. The
test rooms have no beds, so there they always come back.

**Level design rule: no enemy may be placed within its attack distance of a
bed.** `SpawnRules.THREATS` has each type's (`attack`, by rank where it
differs): how far off it goes for the cat from. It's a straight line, walls or
no, on top of the usual 6 tiles and 1 s to react. The baker refuses a room that
breaks it, and the smoke tests check the test world. The rule is about where an
enemy's placed: one that paces can still wander nearer.

## Dying

| Difficulty | Comes back | The room |
| --- | --- | --- |
| Easy | By the portal it came in through | As it was |
| Normal | By the portal it came in through | Afresh, its enemies back |
| Hard | Asleep in the last bed rested in (where the game started, if none) | Every room's enemies back |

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
