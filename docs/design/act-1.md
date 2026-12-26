# Act 1: plan

From the back yard to the moment the "alley cats" have all six things for the
spell. The tasks, and where the work has got to, are in
[act-1-tasks.md](act-1-tasks.md). Story: the project doc "claude/Story Outline".

**Status: region A1 is built, rough (the pilot, below). The rest is a plan.** Lines marked * are Claude's
suggestions and wait for the user's word; names are all suggestions.

## Decided (December 25, 2026)

- The main quest alone takes a first-time player about **3 hours**. Side quests
  come on top.
- About **360 screens, 80 rooms** (the introduction is 12 screens, 10 rooms),
  from 20 seconds a screen of new ground for a first-time player. See Timing.
- Rooms of mixed sizes, still at most 3 screens wide and 4 tall, shaped to the
  zone: the **Alley** large and open, the **Basement** every size from cupboard
  to hall, the **Sewer** passages that wind back and forth.
- The zones grow: Alley 25%, Basement 35%, Sewer 40%.
- About a fifth of the time is spent going back. New abilities open shortcuts,
  and going back always reaches somewhere new.
- The main quest can't be finished without Dash, Wall Jump and Dig.
- The whole act is built rough first, then finished zone by zone.
- Bosses are large named stand-ins first; the real fights are later batches.
- The three undecided spell items are secretly dog things.
- Maggie is back, and Izzy is lost.

## Timing (December 25, 2026)

The user, an experienced metroidvania player, cleared the first pilot (v0.1.65) in
3:51, both hidden upgrades and all: 231 seconds for 20 screens, **11.6 a screen**.
Taking a first-time player as 1.7 times that (a guess) makes 20, so the count
stays at 360 screens.

| | New ground, a screen | Main quest, in all |
| --- | --- | --- |
| First-time player | 20 s | about 3 hours |
| Experienced player | 11.6 s | about 1 hour 45 |

They found the fights a bit too easy and the hazards easy to ignore. Tougher rooms
should bring the experienced time up to 14 or 15 seconds. If it goes past that,
rooms are cut rather than softened.

## How rooms are made hard (from the pilot, v0.1.66)

- **A hazard goes where a miss lands**, not beside the way: nails under a climb,
  glass either side of a landing. `tools/reach.py` gives the share of all jumps that
  end in one. The first pilot had 4 to 10%, and could be ignored. Aim for **15 to
  20%** in the Alley, and up to 30% later on. Rest rooms and links can have none.
- Glass on the flat is 3 cells at most, in chains with 3-cell landings between.
  Four isn't a comfortable jump. Pits are 5 cells, or more with a lower far side.
- A low ceiling of glass over a patch asks for a short hop.
- Jumping up 4 rows, leave a gap of 3 cells at most; 4 or 5 going up 2 rows or fewer.
- Climbing platforms are 4 or 5 cells wide, or 3 over nails, not 7.
- **Enemies share the space with hazards**, and mix: something in the air with
  something on the ground, a bat under the next platform. About 2 a screen, a
  quarter of them elite in the Alley.
- A beaten enemy gives a heart back one time in four (`Enemy.heal_chance`; it was
  one in two, which paid for nearly every mistake).

## Ambushes

A stretch of a room that shuts the cat in and sends waves at it, to be won before
going on (`Ambush`: `ambush`, `shut` and `wave` lines in a decor file). Asked for by
the user on December 25, 2026.

- **Once a saved game** for each: won, it's never back (the world flag `ambush:<id>`).
- Waves are **2 to 4 enemies**, the fewer the harder they are, each once the last is
  beaten. Places show for 0.9 seconds before anything comes up.
- What comes hunts the cat all over the arena, where it'd usually wait to be found.
- Dying calls it off: the gates go up, and it starts again from the first wave. So
  keep a way in with nothing to fight just outside, and a bed not far off.
- The arena is a screen wide or a bit over, and the view holds to it.
- Glass in one hurts only the cat. Nails in a pit hurt what falls in too, and make
  it easier.
- One in A1, of four waves. Where the other regions have theirs is settled as each
  is built.

| Dead end | |
| --- | --- |
| 1 | 2 grey rats, 2 green slimes |
| 2 | 2 elite crows, a plague rat |
| 3 | 2 red slimes, an elite bat |
| 4 | An ultra grey rat, an elite red slime |

## Regions

Sizes are in screens (40 x 23 tiles). "Needs" is to get in from the region before.

| | Region | Rooms | Screens | Needs | What's there | On the map |
| --- | --- | --- | --- | --- | --- | --- |
| A1 | Back yard and Bin Lane | 5 | 20 | - | The start, the alley cats, Spin's lesson | 27, 0 to 57, 11 |
| A2 | Market Court, the hub | 4 | 24 | - | Fishmonger, tomcat, garden gate | 60, 4 to 83, 15 |
| A3 | Cooper's Cut | 3 | 14 | - | **Paper scrap 1**, **Dash** | 60, -8 to 77, 1 |
| A4 | The fire escapes | 4 | 22 | Wall Jump | The Bird | 80, -15 to 96, 1 |
| A5 | The boarded lot | 2 | 10 | Dash, Dig | **Paper scrap 2** | 86, 5 to 96, 16 |
| B1 | Coal chute and cellars | 5 | 18 | Dash | The way in from A2 | 59, 18 to 74, 31 |
| B2 | The storage maze | 7 | 32 | - | The spider (**string**), the ghost | 35, 13 to 57, 30 |
| B3 | The boiler house | 5 | 24 | Dash | **Wall Jump** | 35, 33 to 57, 46 |
| B4 | The flues | 4 | 20 | Wall Jump | The way to the Sewer; latch up to A1 | 24, 13 to 33, 44 |
| B5 | The walled-up larder | 3 | 12 | Dig | The cheese; the house's cellar door from below | 8, 13 to 22, 24 |
| B6 | The Queen's nursery | 4 | 20 | All three | The Spider Queen (**whistle**) | 59, 34 to 74, 49 |
| S1 | The overflow | 6 | 24 | Wall Jump | The way in from B4; latch up to A2 | 20, 48 to 49, 58 |
| S2 | The long drains | 9 | 40 | Dash | The rat (**tag**, for the cheese), the toad | 52, 52 to 82, 68 |
| S3 | The pump works | 6 | 26 | Dash, Wall Jump | **Dig** | 85, 38 to 105, 53 |
| S4 | The silted tunnels | 6 | 24 | Dig | Ways through to B1 and A5 | 76, 20 to 95, 35 |
| S5 | The Rat King's court | 4 | 18 | Wall Jump, Dig | The Rat King (**bone**) | 98, 20 to 112, 35 |
| S6 | The dry culvert | 3 | 12 | Dig | Izzy (side quest) | 108, 38 to 119, 50 |

Alley 18 rooms, 90 screens; Basement 28, 126; Sewer 34, 144.

```
              A4 fire escapes          A5 boarded lot ----------+
                   | WJ                  | Dash+Dig             | Dig
 A1 yard ------- A2 Market Court --------+--- A3 Cooper's Cut   |
   ^ latch         | Dash        ^ latch                        |
   |             B1 cellars -----|---------------- Dig ---------+
   |               |             +--------------- S1 overflow   |
   |             B2 maze --Dash-- B3 --WJ-- B4 --WJ-/ | Dash    |
   |              | Dig  | all            |         S2 drains   |
   |             B5     B6                |           | Dash+WJ |
   +--------------------------------------+         S3 pumps    |
                                                      | Dig     |
                                      S6 --Dig-- S4 silt -------+
                                                      | WJ+Dig
                                                     S5
```

A **latch** opens from one side only, and stays open: from B4 and from S1 here.
The links to S4 are two-way once dug.

A script run over this table on December 25, 2026 found that every region and
item can be reached in the order Dash, Wall Jump, Dig. Without Dash or Wall Jump
only paper scrap 1 can be had; without Dig, only scrap 1 and the string.
`tools/gates.py` does the same check on the rooms themselves, as they're built: what
each region opens and shuts goes in `tools/world/gates.json` with it.

Each region past an ability uses it harder than the last: a gate to teach it,
then a room that's about it, then one that mixes it with what came before.

"On the map" is the space a region has to itself, in world cells (left, top to
right, bottom), about 1.6 times what its rooms need. A region's rooms go inside it,
with links running between. The Alley lies right of the yard, the Basement under
the house, and the Sewer beneath both and round to the right. The kitchen's cellar door stays shut until Act 3.

## The main quest

The three "alley cats" at the end of Bin Lane are eyes in the dark and deep
voices. They want six things, so that cats everywhere can rule the world.

| | Item | Where | How |
| --- | --- | --- | --- |
| 1 | A scrap of magic paper | Cooper's Cut | Found, before any ability |
| 2 | The other scrap | The boarded lot | Found, with Dash and Dig |
| 3 | The magical string | The storage maze | The spider's thanks for killing the Bird |
| 4 | A whistle that makes no sound* | The Queen's nursery | Taken from the Spider Queen |
| 5 | A worn brass tag* | The long drains | The rat's, in exchange for the cheese |
| 6 | A very old bone* | The Rat King's court | Taken from the Rat King |

Every one is a clue. The whistle isn't silent to a cat, and three pairs of eyes
flinch at it. The tag has a name on it, scratched out. They're very careful with
the bone.

| Quest | From | Asks | Gives |
| --- | --- | --- | --- |
| A Little Spell | The alley cats | Items 1 and 3 | Fast travel* |
| The Rest of It | The alley cats | Items 2, 4, 5 and 6 (things already held count) | The end of Act 1 |
| Something With Wings | The spider | Kill the Bird, tell her | The string |
| The Cheese | The rat | The cheese from the walled-up larder | The tag |

The act ends in Bin Lane with a short scene and a card that sends the cat to the
park.

## Cast and side quests

| Who | Where | Quest | Gives |
| --- | --- | --- | --- |
| The alley cats | A1 | The main quest | |
| The spider* (in exile from the Queen) | B2 | Something With Wings | |
| The rat | S2 | The Cheese | |
| Maggie, and Izzy | A2; S6 | **Goggy**: Izzy's got out. Follow what she left behind (paw prints in the Alley, a chewed slipper in the Basement) to the dry culvert, where she's asleep in her bed. She followed three nice dogs with deep voices*. Then she's standing at Maggie's side | One more heart |
| The old tomcat* | A2 | **My Old Haunts**: he's never seen those three before. Clear elite rats from three of his places | Max energy |
| The fishmonger* | A2 | **Gulls, He Says**: he thinks the cat wants work. Beat the crows that rob his stall | A choice of two |
| The ghost* | B2 | **Lights Out**: a lodger who went down to mend a fuse. Find three fuses, then use the fuse box | The Basement's map |
| The toad* | S2 | **High Water**: put the water back with three valves | The Sewer's map |
| The snail* | All | **Slow Post**: a postman, years behind. Deliver four letters to people the cat's met | One more heart |
| Nobody* | All | **A Torn Photograph**: starts with a piece found. Three pieces, one a zone: three big dogs in a park | Max energy |

Izzy's art has her asleep in her bed and standing; she isn't seen walking.
People don't understand the cat, but for Maggie.

## Built: the pilot (A1)

```
 the dead end  <------- the tenements
      | (down only)          ^
 yard - Bin Lane ----- Cobbler's Row
```

| Room | Screens | What |
| --- | --- | --- |
| Back yard | 1 | The introduction's last room, now open on the right |
| Bin Lane | 3 x 2 | Up the fire escapes over nails, along the warehouse's glass, down through a big skip full of slimes (Spin's lesson). A pint of milk (energy) at the back, under the terrace |
| Cobbler's Row | 2.5 x 2 | Nail pits, up and over the shops (under a low awning), up the bakery's back. A healing beam in the arcade |
| The tenements | 2 x 3 | Back and forth across a tall yard. A bed; a kipper (one more heart) up at the top right, beside a chest that isn't one |
| The dead end | 2 x 1 | An ambush of four waves in the yard (above); through the arch, three pairs of eyes, a bed, and a hole that drops into Bin Lane |

- **Low Voices** is a small quest that starts in the yard: find out who's
  talking. It ends at the eyes (`alley_eyes`), with the milestone `met_eyes`.
- For now a card comes up then, with how long each room took
  (`GameState.room_seconds`, saved; menus, talk and the map don't count). It's
  `Game._stop_here`, and goes once there's more alley.
- Up the hole again takes Wall Jump: the two walls hanging under it in Bin Lane.
- The warehouse's ground floor is shut with boxes, for Dig. It's empty so far.
- The way through, played by the tests with no enemies and no wrong turnings,
  takes a little over two minutes, without the ambush.

## Things the game hasn't got yet

- An end for the act.
- Art: the alley cats, spider, rat, tomcat, fishmonger, ghost, toad and snail,
  the Bird and the Rat King (the pack has a broodmother for the Queen), Izzy's
  sheets made ready, Maggie outdoors.
- Portal wallpapers for the Sewer (the Alley and Basement have theirs).
- Music, ambience and footsteps for the three zones: left to Astra.
