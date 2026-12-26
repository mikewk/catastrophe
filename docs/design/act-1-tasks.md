# Act 1: tasks and handoff

The plan is [act-1.md](act-1.md). This file says where the work has got to.

## Working rules

- One region at a time: maps, bake, `tools/world.py build`, tests, commit, push.
  A region is the most that should ever be lost.
- Tick the task and rewrite **Next** below in the same commit.
- A batch ends with the full tests, `tools/export_web.sh`, a push, a check that
  the deploy succeeded, and a stop for the user to play it.
- Rough means: collision, gates, enemies, beds, portals and names right, with the
  zone's own tiles and a wallpaper. No furniture, and plain characters.
- If a limit's close: commit what bakes and passes, note the rest in **Next**, push.

## Next

The user plays the pilot (New Game, or a saved game in the back yard) and says how
long it took, and how it felt: too easy, too hard, too empty. The end card has the
times. Then batch 2, starting with the screen count.

`tools/reach.py` is there already, a room at a time: what's left of the checker is
to go through all the rooms and links with each set of abilities, and run in the
tests.

## Handoff prompt

> Carry on with Act 1 of Cat-astrophe. In the repo mikewk/catastrophe, branch
> `claude`, read CLAUDE.md, then docs/design/act-1.md and
> docs/design/act-1-tasks.md, and do what "Next" says. Keep to that file's working
> rules: commit after each region, and keep the file up to date.

## Batches

Rough act:

- [x] **1. Pilot** (A1, 5 rooms, 20 screens). Open the yard, go on from the
      throwing out, Bin Lane, first enemies, Spin's lesson. The user plays and
      times it.
- [ ] **2. Groundwork.** Correct the screen count from the timing. The latch. A
      checker that reads the rooms' maps and works out what each set of
      abilities reaches, run with the tests. All 80 rooms' places on the map.
- [ ] **3. Rough Alley** (A2 to A5, 13 rooms, 70 screens), with Dash's shrine.
- [ ] **4. Rough Basement, upper** (B1 to B3, 17 rooms, 74 screens), with Wall
      Jump's shrine.
- [ ] **5. Rough Basement, lower** (B4 to B6, 11 rooms, 52 screens).
- [ ] **6. Rough Sewer, first half** (S1 and S2, 15 rooms, 64 screens).
- [ ] **7. Rough Sewer, second half** (S3 to S6, 19 rooms, 80 screens), with
      Dig's shrine.
- [ ] **8. The main quest, start to end.** Plain characters, stand-in bosses, the
      act's end. An `act1` test section plays the quest's steps. The user plays
      the whole act and times it.
- [ ] **9. Pace.** Cut, stretch and move things from that playthrough.

Finishing:

- [ ] **10. The Alley finished**: furniture, characters' art, My Old Haunts, Gulls,
      He Says.
- [ ] **11. The Basement finished**: the same, and Lights Out.
- [ ] **12. The Sewer finished**: the same, and High Water.
- [ ] **13. Quests across the zones**: Goggy (Maggie and Izzy), Slow Post, A Torn
      Photograph.
- [ ] **14. The Bird**, a real fight, its behaviour agreed with the user first.
- [ ] **15. The Spider Queen**, the same.
- [ ] **16. The Rat King**, the same.
- [ ] **17. The end of the act**: the scene, last balance, a full playthrough.
