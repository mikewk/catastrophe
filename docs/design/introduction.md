# The introduction

New Game, up to the cat being thrown out of the house. Its files are the
story's: `data/quests.json`, `data/npcs/biscuit.json`, `data/npcs/small_one.json`, the `house_*` rooms and
`alley_yard`.

## What happens

The cat's bored. It says so to itself as the game opens, and that's the first
quest; the rest are Biscuit's, an old basset hound asleep in the hall, who knows
the way out but wants something first.

1. **Bored** (`toys`): five toys, one each in the parlour, the study, the
   conservatory, the music room and the hall, in any order. Moving, jumping, the
   map and journal, climbing shelves. These rooms have the most to look at (30
   and more objects with something to say). With all five, the cat's still bored,
   and thinks of bothering the dog. Biscuit has nothing to offer till then, only
   a word on where to look.
2. **Crumbs** (`crumbs`): a rat (`rat_grey`, normal) in the kitchen, the first
   fight. Talking, scratching. Handed in to Biscuit. Until then the three vases can't be broken:
   they rock, and say why not (`when` and `early` in `breakables`).
3. **Bad Cat** (`three_vases`): the front door opens for good dogs, slowly, and
   for bad cats all at once. Three vases to break, in any order:

| Vase | Where | Teaches |
| --- | --- | --- |
| The green vase | The landing, up the hall's shelves, in the linen cupboard | Cat beds (one's on the way), dropping through, scratching things over |
| The blue vase | The nursery, along from the landing's upper floor, right at the top | A longer climb |
| The urn | The long gallery, through the kitchen and the dining room | Pounce: through the tea chests in the old serving shaft, then onto the urn |

**Baby Talk** (`baby_talk`) is on the side, whenever the cat gets to the nursery.
The Small One, a toddler in her best red dress, has lost three squashy toys.
Nobody but the cat understands her: each line of baby talk has what it means
under it. Her clues are where they went:

| Toy | Where | She says |
| --- | --- | --- |
| The bear | The landing's linen cupboard | He was sleepy, and got in with the clean sheets |
| The duck | The kitchen sink | It wanted a bath, down where the pans are |
| The penguin | The study, by the goldfish | He went to see the fish, and all the books |

They aren't there till she's asked (`when` on the items), and she'll take them one
at a time or all together. With all three she's drawn holding them, and the cat gets one more heart.
It can be left undone: then it waits for the House to open again, in Act 3.

Biscuit has a hint every time he's asked, for the first of green, blue and urn
that's still standing (`hint_blue`, `hint_green`, `hint_urn`).

With all three gone, the cat asks him what's next. "Now I tell them where you
are, and you're finally out of my hair": he barks, and that's the quest done,
with the milestone `thrown_out`. `ThrownOut` plays (about twelve seconds; any
press after the first half second skips it): he goes on barking, the owner comes
("Good boy, Biscuit."), carries the cat past what's left of the urn and throws it
out among the bins. The
cat's put in the yard, by its bed, the game's saved, and `ChapterCard` says To Be
Continued: back to the title, or stay and look round. Later, going on from the
yard replaces the card (`Game._throw_out`).

A game saved between that and the scene goes on to the scene. It's only the
once (`scene:thrown_out`).

## The rooms

```
                 music room      landing ---- nursery
                     |              |
conservatory - study - parlour - hall      dining room - long gallery
                                    |          |
                                    +- kitchen +
```

The five on the ends (study, conservatory, music room, nursery, long gallery)
came in v0.1.46 and doubled the house. Their furniture is drawn by
`tools/art/house_rooms_art.py`. In the long gallery, up out of the way, there's a
portrait of a cat with its face scratched out by something bigger than a cat, and
one of a hound very like Biscuit, dated 1791: hints, with nothing decided behind
them.

## Rules it keeps

- Crumbs is the only enemy, and nothing else hurts. Spin's left for the alley.
- Every jump that's needed is a single one. A Pounce takes energy, which comes
  back by itself, so nobody can be stuck.
- Lessons are in the rooms, not pop-ups, and go once they've been learned.
- The owner is legs, slippers, a sleeve and a voice. Never a face, never a name.
  The Small One has a face, and no name but what the cat calls her.

## Shut, for now

Seen from the start, and for later (the House again, in Act 3):

| Where | Needs |
| --- | --- |
| The garden door, the east wing's door, the bedrooms | The story |
| The parlour's gallery and its door | Double Jump |
| The landing's attic stairs, the sardines on the way | Double Jump |
| The shelf up the dining room's bare wall | Wall Climb |
| The high shelves in the landing and dining room | High Pounce |
| The coal hole in the kitchen, and the cream in it | Dig |
| The cellar door, the dining room's side door | The story |

The quest was `bad_cat` in v0.1.44, with the vases in order. A game saved in the
middle of that starts again at Crumbs. One that's met Biscuit already skips the
toys.

The `intro` test checks a single jump doesn't reach the ledges.

## Biscuit

Friendly, sleepy, and better at getting a cat thrown out than an old dog should
be. He lets a few things slip: a drawing of a park under his blanket, and that
any big cats out there with deep voices should be treated politely. What he's
hiding isn't decided; those lines leave it open, and `biscuit.json` is the place
to sharpen them.
