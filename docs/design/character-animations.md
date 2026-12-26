# Character animation production

Astra · December 23, 2026 · [Customization plan](player-customization.md)

B1 covers 17 new animations and 173 new cells per coat, including slope slides and grave-hand pins. Preserve the nine existing animations (58 cells) and the timing of all movement, effects, hitboxes and state changes. Sam and Rosie share motion and timing.

## 01 · Wall study ready for review

![Revised wall poses for Sam and Rosie](wall-study/v2/review.png)

Revision 2 informed the approved movement cycles. Compare the previous reach with compression, full extension, pull and slide. The nearer rear contact stays at y = 47 across compression and extension, while the head rises 11 pixels. A shorter bent foreleg keeps the paw near eye level. The pull gathers the hind legs. The lower rows mirror the cats with sample gear. Review proportions before animation.

| v2 cell | Head | Neck | Front near / far | Rear near / far |
| --- | --- | --- | --- | --- |
| cling | 41,19 | 40,35 | 28,25 / 28,35 | 28,47 / 28,42 |
| reach | 40,8 | 39,24 | 28,14 / 28,26 | 28,47 / 28,38 |
| pull | 40,13 | 39,29 | 28,22 / 28,16 | 28,43 / 28,36 |
| slide | 41,20 | 40,36 | 28,22 / 28,35 | 28,52 / 28,46 |

### First study for comparison

![Both cats mirrored at a wall with optional sample equipment](wall-study/review.png)

The six transparent 80×64 cells beside this chart are design references outside the game import path. Review silhouette, wall contact, coat markings and gear clearance before completing the cycles. The raised tail distinguishes sliding from a deliberate grip. The equipment is a fit study only. No gameplay or accessory code is included.

| Study | Intended role | Head anchor | Neck anchor | Front near / far | Rear near / far |
| --- | --- | --- | --- | --- | --- |
| cling | wall_climb 0, rest | 38,17 | 38,33 | 28,16 / 28,33 | 28,47 / 28,41 |
| reach | wall_climb extension | 38,15 | 38,31 | 28,11 / 28,31 | 28,45 / 28,39 |
| slide | wall_slide 0 | 40,20 | 40,36 | 28,17 / 28,29 | 28,50 / 28,44 |

These are sample placement points for the tooling prototype. Check them with actual accessory art before adoption.

## B1 task queue

Each numbered task can be picked up independently after its prerequisites. Counts are per coat. Study frames count toward the cycles if accepted.

- [x] 01. Produce the three wall poses for both cats and the mirrored equipment comparison. Revision 2 approved.
- [x] 02a. Normal wall_climb (A) and upward wall_sprint (B), eight frames each. See [Appearance](appearance.md) for selection and playback.
- [x] 02b. Relaxed wall hang (B) with breathing, a blink and tail movement. Movement interrupts immediately.
- [x] 02c. Braced wall_slide (A), 24 frames at 20 FPS for both coats. Use for both passive sliding and controlled descent.
- [x] 03a. Use the two-frame wall_strain on locked upward attempts. Preserve the 0.18 s tug, red flash and two-pixel body lift.
- [x] 03b. Refined rear shoulder roll for ladder_climb (64 frames, two strides per head cycle). Reverse down and hold frame 0 at rest. Test on the hub ladder beside the sofa.
- [ ] 04. Add push (6) at 8 FPS. Plant front paws, cycle rear paws. Keep is_pushing_wall() and check walls and blocked bales.
- [ ] 05. Add trap_tug (3) and jump_fail (3) sampled over 0.18 s. Keep displacement, bright trap flash and red lockout flash. Update the grub AI test that expects jump.
- [x] 06. Spin (18 cells, picked in code over 0.4 s): gathering itself, a forward roll drawn in 16 steps played twice round, and out of it. Stretched into a pinwheel, its front claws lead one arc of the effect and its back claws the other. `tools/art/cat_spin_art.py` draws it, and two alternatives (buzzsaw, pirouette): give it a folder to see all three.
- [ ] 07. Add pounce (3) and pounce_land (3). Draw a 75–80 degree dive directly, extend over 0.10 s then hold. Compress on ground impact for the existing 0.15 s. Skip landing on enemy bounce.
- [ ] 08. Add dash_attack (4). Show immediate extension and hold the strike until 0.25 s or early collision.
- [ ] 09. Add held (4) at 8 FPS inside the cube and pinned (4) at 8 FPS for the grave hand. Respect holder offsets, escape, scratch, jump, interruption and death.
- [ ] 10. Add death (6) at 10 FPS. Gently collapse, close eyes, hold at 40% opacity until the existing 1.2 s respawn. Keep equipment attached.
- [ ] 11. Add slope_slide (4) at 10 FPS on steep roof contact. Mirror downhill independently of control facing. Check slope jumps and landings.
- [ ] 12. Audit all 26 animations in title and pause Options. Group transitions on a shared clock, about 16 slots of 1.5 s each, no labels. Keep the steady idle eye close-up. Verify both directions, holds, interruptions, tints, gear when available and coat swaps at gameplay scale.

## Shared implementation contract

Use left-facing 80×64 cells in row-major order. Ladder sheets use two rows of 32, other sheets one. New sheet names use uppercase snake case and animation IDs use lowercase snake case. Index from zero. Use nearest filtering and lossless transparency. Follow [Appearance](appearance.md) for palette and resource rules.

Store anchors by coat (shared with overrides), animation and frame. Use head, neck, front_near, front_far, rear_near and rear_far with angle, visibility and layer. Distinguish movement state from source animation during migration. Coordinates are local to each cell from its top left, right and down positive. The feet are at (40,48). The sprite offset (0,-2) puts the pivot at (40,34). Subtract the pivot, apply flips and rotation, then add sprite position (0,-14) and any state offsets. Mirror edge coordinates with 80 − x and integer pixel indices with 79 − x. On a left wall the body half-width of 10 and four-pixel outward shift place the contact edge at x = 26. Right contact is x = 54.

For each playable task, update both coats, frame resources, gameplay and unlabeled previews together. Preserve velocity-selected jumps, side scratch starting at frame 3, vertical attacks, pogo spacing, hurt and status effects. Use game time. Exit poses immediately on state changes. Preserve frame, progress and playback on coat change. Compare exact eye-key positions and shades between coats, including per-frame exceptions for occlusion. Check attachments under flips, spin, shudder, tint and fade.

Run targeted smoke core/title and relevant zone or AI sections during implementation. Follow [AGENTS.md](../../AGENTS.md) for full tests, versioning, web export and deployment of playable changes.

## B2 · Optional, separate approval

Estimate 37 additional cells per coat. Consider sprint (8), interruptible landing (3) and skid (4) first. Evaluate idle look (6), grooming (10) and discovery (6) later. No extra control lock or recovery. B2 does not block equipment.
