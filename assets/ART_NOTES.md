# Campaign art additions

Generated using the image-generation tool for this update:

- `creatures.png`: transparent two-creature sheet, an organic armored beetle and an eel parasite facing left, in dark teal shaded pixel art. Only the beetle half is used now; the eel (Weaver) was retired. The sentry retains its muted teal sprite.
- `power-modules.png`: six pickup modules in one strip (44×36 art pixels each, stored 8×, nearest). Order: laser, missile, clone, health, stealth, twin. Armored housing modeled on `twin-capsule.png`, with a tinted glass window and a dark pixel icon; painted procedurally in Python.
- `brood-jelly.png`: Brood Jelly bell, 62×70 art pixels stored at 8× with nearest scaling, dome facing left. Painted procedurally in Python (helmet profile, lobed inward-curving margin, mottled translucent flesh, embryo clutch, nerve knot). Stingers and mouth-arms are drawn in code.
- `warden-shell.png`: tall armored organic shell, cyan slit eye, hooked brow, jagged plates, fangs and sockets, based on the existing Starfall boss. Long tentacles were excluded so animation cannot overlap baked-in fragments.

Godot uses nearest filtering. Tentacles and armor barbs are procedural geometry; roots are hidden behind the shell. No generation service runs during gameplay. Earlier assets remain available for reference.

# World 2 (The Drowned Moon)

- `bloatmaw-head.png` and `bloatmaw-jaw.png` (250×240 each, same canvas): the Bloatmaw, built from Jim's own green sketch and repainted procedurally in Python in the Warden's style, then split along the mouth seam so the jaw can hinge at the mouth corner (hinge 170,166; eye 110,114). The throat, extra fang rows, tongue, uvula and saliva are drawn in code.
- `w2-nibbler.png`, `w2-urchin.png`: native-size creature sprites (drawn at 1.7× and 1.5×).
- `angler-head.png` and `angler-jaw.png` (100×70, same canvas, drawn at 1.45×): a realistic deep-sea anglerfish (warty dark hide, milky eye, pale jutting underbite, lure stalk) split so the lower jaw hinges at (50,40). The needle fangs, gullet and glowing lure bulb (at pixel 6,8) are drawn in code so the fangs splay as it gapes.
- `w2-sector-1..5.png` (320×146): sector backdrops drawn at 4× with mirrored tiling: Frost Shelf, Kelp Veil, Wreckfield, Lantern Trench, Bloat Nest.
- `bloatmaw-eye-rage.png` (250×240, same canvas as `bloatmaw-head.png`): only the eye socket is painted — a heavy scowling upper lid slanting down toward the snout, a squinting lower lid, a glowing blood-red iris with a black slit pupil, dark-red sclera and bloodshot veins. Drawn over the head with alpha = `rage` while it attacks.
- World 3 creatures (painted in code, scratchpad `moon/paint2.py`, native pixel art upscaled with nearest): `moth-body.png`, `moth-wing.png` (root at pixel 6,54), `moth-hindwing.png` (root 4,38), `tomb-ray.png` (top-down manta facing left), `geode-top.png` / `geode-bottom.png` (shell halves, hinge at the rear) and `geode-core.png` (crystal cluster around an eye).
- Coil Regent: `coil-head.png`, `coil-jaw.png` (half-size crops of the original serpent at source offset 220,90; neck 519.7,192.5; jaw hinge 468,232) and `coil-body.png` (the body unrolled along its centreline, 2 source px per column, 124 px each side, half size). `scripts/coil_data.gd` holds the rest spine. The original `coil-serpent.png` and `moon-creatures.png` are no longer used and were removed.

# Ships (2026-09-28)

- `kestrel-parts.png` (sf100): the Kestrel in flight, 11 layers of 140×84 in a strip: hulls (standard, light, heavy), weapon pods (pulse, needle, shell, wave, lance), utilities (salvage, dash, halo). Drawn as SVG by the concept generator (`tools/ship_art/art.py`, the same drawing as the concept sheet; `tools/ship_art/atlas.py` builds the atlas): rendered at 4×, box-filtered to the 1× grid, 20 colours, hard alpha, a dark 1-px outline, a lighter "in-flight" metal (`lit`). The ship's centre sits 6 px behind and 3 px above the cell's centre; the weapon pods are raised 19 design units toward the centreline (the shell pod set back, with a brow barrel). Exhaust and utility effects are drawn in code.
- `kestrel-parts-small.png` (sf101): the same 11 layers at 0.21 (84×50 cells) for the mechanical Wingman, so wingmen no longer touch the ship's fins.
- `manta.png` (sf100, sf101): the void manta in flight, 44×44 cells (~33 px across): rows = markings 0–3, columns = rest wingbeat 0–3, attack 0–1 (same pipeline, `manta_lit`: lighter skin, the eye 1.45×, cyan edges 2.4× and markings 1.9× at this size).
- `ship-kestrel.png`, `ship-wren.png`, `ship-bastion.png`, `ship-wraith.png`, `ship-seraph.png`: no longer used (sf100: the modular atlas above replaced the Kestrel's; the others since sf85). They were 26 cells of 96×56 painted in Python (scratchpad `ships/atlas.py`).

# World 4 (The Foundry)

- `foundry.png` (1672×941): the backdrop from Jim's reference picture with the Harvester and the small ship painted out (boss column refilled from neighbouring scenery, sky inpainted with OpenCV Telea).
- `harvester-shoulder.png`: the shoulder hub under the hull. GrabCut had dropped it (dark on a dark sky), so it was recovered with a sky-difference mask plus a hand-drawn hub outline (scratchpad `w4/recover.py` → `fg_mask2.png`, `w4/parts2.py`). `harvester-hull.png` and `-arm-upper.png` were re-cut from that mask; the cables are drawn in code.
- `harvester-hull.png`, `-arm-upper.png`, `-arm-lower.png`, `-claw.png`, `-pincer-l.png`, `-pincer-r.png`, `-drill-0..2.png`: the Harvester cut from Jim's picture with GrabCut and split at the shoulder (1345,300), elbow (1390,440) and wrist (1305,548) of the source, scaled 0.66. Pivots and joint offsets are constants in `scripts/harvester_rig.gd` (scratchpad `w4/parts.py`, `parts.json`).
- `foundry-drone.png`, `foundry-saw.png`, `foundry-turret.png`, `foundry-turret-gun.png`: creatures painted in the Harvester's palette (scratchpad `w4/monsters.py`), drawn at 1.25× (drone) and 1.5× (saw, turret). Rotor, saw blade, laser sight and jets are drawn in code.

# World 5 (The Silk Deep)

- `silk-deep.png` (1798×875): Jim's cocoon-cave picture with the pupa and the small ship painted out (patches copied from the left of the same picture with feathered edges, scratchpad `w5/plate.py`).
- `chrysalis-top.png`, `-mid.png`, `-bot.png`: the pupa's shell cut with GrabCut (scratchpad `w5/cut_pupa.py`) and split into three plates along its seams, scaled 0.62, each lower plate extended 18 px under the one above (`w5/pupa_parts.py`, `pupa.json`). Tendrils are drawn in code.
- `veilwing-body.png`, `-forewing.png`, `-hindwing.png`, `-abdomen.png`, `-farwing.png`: the moth cut with GrabCut plus hand polygons (the dark far wing), scaled 0.58 (`w5/cut_moth.py`, `w5/moth_parts.py`, `moth.json`). Antennae, legs and tail tendrils are drawn in code.
- `silk-grub.png`, `silk-weaver.png`, `silk-sporepod.png`: creatures painted procedurally in the cave palette (`w5/monsters.py`), drawn at 1.3× (grub) and 1.5×.
