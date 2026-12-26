# NPCs, conversations and quests

What there is lives in data files: `data/quests.json`
(quests, items, equipment, named enemies, objects, doors, spots, things to break,
lessons, milestones) and `data/npcs/<id>.json` (one an NPC). The test world has
its own, in `data/test/`: add `--world test` to the commands below. `QuestData` reads them. How far the cat's
got is `Quests` (an autoload), saved with the run.

```
python3 tools/world_editor.py --tab quests   # edit it all in the browser
python3 tools/quests.py check                # after editing by hand
```

## The editor

`tools/world_editor.py` has a tab for the world and six for quests:

| Tab | For |
| --- | --- |
| Quests | Text, how it starts, requirements, steps, objectives, rewards |
| Characters | Who they are, where they live and when, conversations, with a preview that plays them |
| Things | Items, equipment, named enemies, doors, things to use, spots to reach, things to break, lessons, milestones |
| Rooms | Putting characters, items, doors and the rest on a room's map |
| Quest map | Which quests come before which |
| Simulator | Playing the story without the game, from any state |

- Problems show as you type. **Save** writes only what changed, in the files'
  usual layout (Git shows just your edits), and bakes the rooms that changed
  with Godot (`$GODOT`, or `godot` on the PATH). If the baker refuses a room,
  every file is left as it was. It never touches Git.
- **What's broken is saved as a draft**, and it says so first.
- Renaming an id changes it everywhere. A quest's, step's or objective's is
  also in saved games, which may lose their place. Titles and text never are.
- If the files change on disk meanwhile (a Git pull), it asks before writing
  over them.
- The simulator (`tools/quest_sim.py`) follows `quests.gd` and `talks.gd` rule
  for rule. **Change one, change the other**: the smoke tests' `quest_sim`
  section compares them over 900 random states, 600 of them on
  `tests/quest_types.json`, which has every kind of objective, reward and
  condition. Add a new kind to it.
- `tools/quest_files.py` reads and writes the files, `tools/quests.py` checks
  them, `tools/quest_editor.js` is the page. A new kind of objective, reward or
  condition needs adding to `quests.gd`, `quests.py`, `quest_sim.py` and the page
  (and to `references` in `quest_files.py` if it names something).

The checker has self-tests, and the tests run it. It also fails if a room hasn't
been baked since what's put in it changed.

## Drafts

`"draft": true` on a quest, an NPC or one conversation leaves it out of the game
(`QuestData.without_drafts`): its problems don't fail the checks, and saved games
drop a drafted quest's progress. A quest's own conversations are drafts while it
is. Nothing in the game may wait for a drafted quest.

## Quests

LOCKED until its `needs` are so, then AVAILABLE, ACTIVE, READY (to hand in) and
DONE. Quests can't be failed or missed.

| Key | What |
| --- | --- |
| `title`, `about` | For the journal |
| `needs` | A condition (below); left out, it's available from the start |
| `start` | `{"npc": id}` (one with a conversation offering it), `{"item": id}` (picking it up), `{"room": id}` (coming in) or `{"auto": true}` |
| `thinks` | What the cat says to itself: `start` (once it's begun) and `done` (once it's done), lists of lines (`text`, `mood`). Each is said once, when the cat's next standing still |
| `steps` | One after another. Each has an `id` and `objectives`, done in any order |
| `hand_in` | The NPC it's finished with. Left out, it's done when its last step is |
| `rewards`, `bonus` | Given when it's done; the bonus only with every optional objective done |

Objectives have an `id`, a `type`, `text`, and maybe a `hint` (the journal shows
it) and `optional`. Those in a step with the same `either` (any word) are **ways
to do one thing**: once any of them is done, the others are let off. The journal
lists them under "Any one of these:".

| Type | Needs | Counts what was done before the quest began? |
| --- | --- | --- |
| `item` | `item`, `count` | Yes: what's in the bag |
| `room` | `room` | Yes: rooms visited |
| `spot` | `spot` (a marked place in a room) | Yes: been there |
| `explore` | `what` (`rooms` or `beds`), `count`, maybe a `zone` | Yes: rooms visited, beds found |
| `break` | `breakable` (a thing to break) | Yes: broken for good |
| `foe` | `foe` (a named enemy) | Yes: beaten for good |
| `defeat` | `creature` (the start of its id: `rat`), `count`, and maybe limits (below) | No. Only enemies placed in the world's rooms count |
| `talk` | `npc` | No |
| `deliver` | `npc`, `item`, `count` | The items do; handing them over takes them |
| `use` | `object` (pressed up at), or a world `flag` (a valve turned, a floor smashed, a bed rested in) | An object no, a flag yes |

A `defeat` can be limited to a `room` or a `zone`, to a `rank` (`elite` takes in
ultras; `ultra`), and to how it's done, `with`: `scratch` (any), `scratch_down`,
`scratch_up`, `pounce` (its slam too), `slam`, `spin` or `dash_attack`. The hit
that beats the enemy is what counts.

| Reward | Needs |
| --- | --- |
| `max_heart`, `fast_travel` | |
| `max_energy`, `max_stamina` | `amount` |
| `stamina_regen`, `stamina_cost` | `amount`, per cent: faster recovery, cheaper moves |
| `ability`, `equipment`, `item`, `milestone` | `id` |
| `open` | `door`, and the `text` that says so |
| `reveal` | A `zone`, or a `room` (or a list): put on the map, fainter than where the cat's been |
| `world` | `flag` (a valve or cracked floor), `text`: drains the pool, winds the gate open, breaks the floor |
| `bed` | `room`, maybe `closed`: opens or closes its bed to fast travel |
| `choice` | `of`, 2 to 4 of the others: the player picks one |

A choice is asked after the banner, and there's no way out without picking. Saved
half way, it's asked again (`Quests.owed`). Only quests give choices, not items.
A `world` change can't be undone by a quest, and only valves and cracked floors
in the world's rooms can be chosen.

An item can have a `when`: it isn't in its room till that's so, and turns up then
even with the cat there (things that aren't about until a quest asks for them).

An item can have `gives`, a list of rewards: it's an upgrade then, taken on the
spot.

Equipment is only owned for now (`Quests.gear`). It does nothing until
[equipment](player-customization.md) is built, which can start from that list.

## Conditions

`needs`, and any `when`: everything in it must be so (`Quests.fits`).

| Key | So when |
| --- | --- |
| `quest` | `{quest: state}`: a state above in small letters, or `begun`, `not_begun`, `not_done` |
| `step` | `{quest: step id}`: it's on that step |
| `milestone`, `no_milestone` | It's been reached, or not (one, or a list) |
| `ability`, `room`, `flag`, `equipment` | It's been found, visited, set, is owned (one, or a list) |
| `item` | `{item: how many}` are held |
| `quests_done` | That many quests are done, at least |
| `heard` | A conversation's been had: `"npc/conversation"` (one, or a list) |
| `rested` | The cat's rested in a bed since a quest was done (`"quest"`), or since a conversation was first had (`"npc/conversation"`) (one, or a list) |
| `cat` | It's being played as `sam` or `rosie` |
| `any`, `none` | A list of conditions: at least one is so, or not one is. They can go inside each other |

World flags: `foe:<id>`, `door:<id>`, `spot:<id>`, `broke:<breakable id>`,
`rested:<room>` (in its cat bed), and the valves' and cracked
floors' own (the editor lists them by room).

Story progress is a set of milestones rather than a number, so zones can come
in any order.

## NPCs

`npc <id> x y` in a room's decor file. One can have a line in several rooms: its
`places` (`room`, `when`) say which it's in, the first that fits. It leaves a
room only when that's next entered, but may appear while the cat's there.

`talks` are its conversations. The one it has (`Talks.pick`) is the first that
fits of: `hand_in` (a quest), `objective` (`quest/objective`), `offer` (a quest),
`during` (a quest under way), then small talk (none of those). Of the last two,
ones not heard yet go first, so new small talk comes up as the story goes on.
Small talk marked `"last": true` is only had when there's nothing else, so it
never gets in the way of a word on a quest.
Heard before, a conversation is cut to its `again`.

A conversation's `lines` are `{"text", "mood"}` (`plain`, `happy` or `cross`),
`{"who": "cat", "text"}`, or `{"replies": [{"text", "then": [lines]}, ...]}`,
2 to 4 of them, 26 letters at most. A line of theirs can have what it `means`,
shown under it in purple, in brackets: baby talk the cat follows perfectly well. Replies change what's said, never the quest.
An offer has an `accept` and a `decline`, written the same way.

`"understands": false` (people): the reply says what the cat means, then it only
meows, and they answer what they think they heard.

An NPC's picture can change: `"later": {"art": "<sheet>", "when": {...}}`, a sheet
laid out like its own (Maggie, holding her toys).

A new NPC can borrow another's art with `"look": "<id>"` until it has its own,
and an item or piece of equipment another's picture with `"icon": "<id>"`.

Enemies ignore NPCs. A scratch gets one of its `scratched` lines and doesn't
land, so there's no pogoing off anyone. `SpawnRules` keeps enemies out of attack
distance of one, as for a bed. NPCs, beds, ladders and objects all take up, so
the checker keeps them 3 tiles apart.

Marks over them: `!` a quest to give, `?` one can be finished here, a speech
bubble when they've a part in one.

## In the world

| Decor line | What |
| --- | --- |
| `item <id> x y` | Lying there till it's picked up, then gone for good |
| `object <id> x y [width]` | Something to use by pressing up, over a decoration |
| `door <id> x y w h` | A locked door, opened for good by an `open` reward, or by a scratch from the side its `latch` is on (`left`, `right`, `above`, `below`; `bolt` is what's said there) |
| `spot <id> x y w h` | Nothing to see: a block of cells the cat reaches |
| `breakable <id> x y [dx dy]` | Something to break, nudged by so many pixels (onto a mantelpiece) |
| `lesson <id> x y w h` | A block of cells where a control's explained |
| `ambush <id> x y w h`, then `shut x y w h` and `wave <n> <creature> x y [rank]` | A fight in waves, shut in till it's won, once a saved game (`Ambush`; [act-1.md](act-1.md), Ambushes) |
| `enemy <creature> x y <rank> named <foe id>` | Its name shows; once beaten it never comes back. `size` in its data draws it bigger |

An object can have `says`: what the cat makes of it, a line each time, in turn.
It shows near the top of the screen, on a see-through grey box (`Caption`), as do
a breakable's `early` and `sturdy` lines and a locked door's. Until it's been used
once (the world flag `used:<id>`), an object shimmers (`Shimmer`): a slow sheen
over the decoration nearest its middle, which it finds by itself, and a sparkle
now and then. So put an object at its decoration's middle. Cat beds sparkle till
they've been rested in.

A **breakable** (`breakables`: `name`, `art` in `assets/breakables/`) goes over
the edge when it's scratched, falls and smashes. `with` a move, only that move
breaks it, where it stands; anything else rocks it and pops up its `sturdy` line.
`solid`, the cat stands on it, and a pounce goes through. `shout` is what's heard
from somewhere in the house. With a `when`, nothing breaks it till that's so: it
only rocks, and pops up its `early` line. Broken is for good.

A **lesson** (`lessons`: `text`, `when`) shows near the top of the screen while the
cat's there and its condition is so. `{move}`, `{up}`, `{down}`, `{jump}`,
`{attack}`, `{special}` and `{pause}` in it become the live bindings, for whatever's
being played with.

Rebake the room, then `python3 tools/world.py build`: the map's marks come from
it.

## On the screen

- `DialogueBox`: the talk bubble. The game's held still. Any press finishes the
  line, then goes on; back on an offer is "not now".
- `QuestNotes`: a line at the top as things happen.
- `QuestBanner`: what a quest or upgrade gave.
- `Journal`, on the pause screen: quests and what they ask, and the bag. Later
  steps aren't given away.
- The map marks who or what's next, only in rooms already visited.

## Art

`tools/art/npc_art.py` draws the active NPC art. A head sheet is 4 columns (still,
blinking, two talking) by 3 rows (the moods), 24x24, shown at 2x. A character's
`sprite` says its cell, scale, and `[frames, frames a second]` for `idle`, `talk`
and `react`. Nobody walks yet. The cat's own heads come from each coat's IDLE
sheet and keep the eye keys.

### Izzy (approved art, not yet in game)

[Izzy’s sheets](../../assets/npcs/izzy/) are stored under `.gdignore` for later use.
Keep the originals there. They are independent of `tools/art/npc_art.py`.

- `izzy_standing.png` and `izzy_bed.png` each contain one left-facing idle row.
  Read 40 cells of 68×40 from left to right at 10 fps, looping at native scale.
  Anchor at the bottom centre. Neither sheet has world talk or react rows.
- `izzy_head.png` uses the standard 24×24 dialogue layout above. Both idles use
  the same face as this portrait.

When integrating Izzy, copy the portrait to the active NPC folder and prepare
the world sheet for the chosen pose and required animation rows.

## Debug controls

In the world's rooms: F6 / Shift+F6 (D-pad right / left with the debug controls
on) choose a quest, F5 (D-pad up) starts it, does its step or hands it in, F7
(D-pad down) forgets it. What it gave stays given.

## Not yet

- Bosses: a `foe` is an ordinary enemy with a name until the boss pass.
- Rewarding looks (transmog), and walking NPCs.
- Beating a boss unhurt or in time, wearing a piece of equipment, races: these
  are for [achievements](achievements.md), not quests.
- The story past the [introduction](introduction.md).
