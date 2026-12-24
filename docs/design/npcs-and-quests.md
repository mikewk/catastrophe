# NPCs, conversations and quests

What there is lives in data files: `data/quests.json`
(quests, items, equipment, named enemies, objects, doors, milestones) and
`data/npcs/<id>.json` (one an NPC). `QuestData` reads them. How far the cat's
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
| Things | Items, equipment, named enemies, doors, things to use, milestones |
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
  section compares them over 300 random states.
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
| `steps` | One after another. Each has an `id` and `objectives`, done in any order |
| `hand_in` | The NPC it's finished with. Left out, it's done when its last step is |
| `rewards`, `bonus` | Given when it's done; the bonus only with every optional objective done |

Objectives have an `id`, a `type`, `text`, and maybe a `hint` (the journal shows
it) and `optional`.

| Type | Needs | Counts what was done before the quest began? |
| --- | --- | --- |
| `item` | `item`, `count` | Yes: what's in the bag |
| `room` | `room` | Yes: rooms visited |
| `foe` | `foe` (a named enemy) | Yes: beaten for good |
| `defeat` | `creature` (the start of its id: `rat`), `count` | No. Only enemies placed in the world's rooms count |
| `talk` | `npc` | No |
| `deliver` | `npc`, `item`, `count` | The items do; handing them over takes them |
| `use` | `object` (pressed up at), or a world `flag` (a valve turned, a floor smashed) | An object no, a flag yes |

Rewards: `max_heart`, `max_energy`, `max_stamina` (`amount`), `ability`,
`equipment` and `item` (`id`), `milestone` (`id`), `open` (a `door`, and the
`text` that says so), `fast_travel`. An item can have `gives`, a list of
rewards: it's an upgrade then, taken on the spot.

Equipment is only owned for now (`Quests.gear`). It does nothing until
[equipment](player-customization.md) is built, which can start from that list.

## Conditions

`needs`, and any `when`: everything in it must be so (`Quests.fits`).

| Key | So when |
| --- | --- |
| `quest` | `{quest: state}`: a state above in small letters, or `begun`, `not_begun`, `not_done` |
| `step` | `{quest: step id}`: it's on that step |
| `milestone`, `no_milestone` | It's been reached, or not (one, or a list) |
| `ability`, `room`, `flag` | It's been found, visited, set (one, or a list) |
| `item` | `{item: how many}` are held |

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
Heard before, a conversation is cut to its `again`.

A conversation's `lines` are `{"text", "mood"}` (`plain`, `happy` or `cross`),
`{"who": "cat", "text"}`, or `{"replies": [{"text", "then": [lines]}, ...]}`,
2 to 4 of them, 26 letters at most. Replies change what's said, never the quest.
An offer has an `accept` and a `decline`, written the same way.

`"understands": false` (people): the reply says what the cat means, then it only
meows, and they answer what they think they heard.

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
| `door <id> x y w h` | A locked door, opened for good by an `open` reward |
| `enemy <creature> x y <rank> named <foe id>` | Its name shows; once beaten it never comes back. `size` in its data draws it bigger |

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

`tools/art/npc_art.py` draws the lot. A head sheet is 4 columns (still,
blinking, two talking) by 3 rows (the moods), 24x24, shown at 2x. A character's
`sprite` says its cell, scale, and `[frames, frames a second]` for `idle`, `talk`
and `react`. Nobody walks yet. The cat's own heads come from each coat's IDLE
sheet and keep the eye keys.

## Debug controls

In the world's rooms: F6 / Shift+F6 (D-pad right / left with the debug controls
on) choose a quest, F5 (D-pad up) starts it, does its step or hands it in, F7
(D-pad down) forgets it. What it gave stays given.

## Not yet

- Bosses: a `foe` is an ordinary enemy with a name until the boss pass.
- Rewarding looks (transmog), and walking NPCs.
- The story, its real cast and milestones. The test world's are placeholders.
