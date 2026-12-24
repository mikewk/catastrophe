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

## The bed's menu

Asleep in a bed, Special opens a menu beside the cat (`BedMenu`,
`Game.open_bed_menu`), the game held still: **Fast Travel** and **Equipment**
(greyed until it's built). A line under the options says why one's greyed. Back
closes it, the cat sleeping on. Any other press still wakes it.

## Fast travel

Fast Travel opens a map (`TravelMap`, a `MapScreen`: the same rooms, panning and
zoom) over the game, which shows through blurred (`screen_blur.gdshader`).

- The left stick, D-pad or keys go to the next bed that way: the nearest,
  those off to the side counting as further (`next_bed`). The tests check every
  bed in the test world can be reached from every other with four directions.
- OK asks "Travel to the ...?", yes or no. Tapping or clicking a bed chooses it
  and asks at once.
- Rooms' names come from `name` in `tools/world/world.json`.

Arriving is as good as resting there: asleep in that bed, refilled, every
room's enemies back, the game saved, and it's where dying on Hard goes back to
(`Game.travel`).

On the way there's a dream (`DreamTravel`): night comes over the room, the bed
floats up with the cat still asleep, sails over moonlit rooftops (left or
right, as the bed it's going to lies on the map) and comes down in the new
room. It takes 3 s and can't be skipped. The rooms swap behind it at 0.75 s,
once the night hides everything. It's a `TravelScene`, which by itself is a
plain fade: another would override its times, `advance` and `_draw`
(`Game.travel_scene`). The cat's its own `sleep` animation, so both coats and
any eyes work.

**The story switches it on and off**: `GameState.set_fast_travel(on)` for all of
it, `GameState.set_bed_closed(room, closed)` for one bed, there and back. Until
it's first been on, the menu leaves Fast Travel out; after that it's greyed
while it's off, or at a closed bed, and closed beds are faint on the map and
passed over. All of it's saved. The test world always has it, every bed open
(`GameState.story_travel_in_test_world` makes it follow the switches, to try a
story out). The test rooms have no beds.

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

`Saves` keeps three slots, `user://campaign_saves/slot_<n>.json`: `GameState.snapshot()`
(difficulty, abilities, rooms visited, beds found, the last bed, fast travel's
switches, world flags, upgrades), play time and when it was saved. It writes when the cat rests, and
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
[the plan](player-customization.md)). Its place is ready in the bed's menu
(`BedMenu.EQUIPMENT`): take it out of `_notes` and give it a signal.
