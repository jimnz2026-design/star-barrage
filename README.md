# Star Barrage

I wanted to make a phone game that felt like Nokia’s *Space Impact*. In Star Barrage you steer with one thumb, build up your ship during a run, and learn each boss by watching it move. Sectors are short so you can play one and put the phone away.

![Star Barrage gameplay. The ship fires through a swarm, then moves out of the Warden’s marked lane as a tentacle lashes across the screen.](media/gameplay.webp)

*12 seconds in the Quiet Belt. First a Surge, then the Warden’s tentacle strike.*

## Play it

Open `project.godot` in **Godot 4.5.1 Standard** and press **F5**. The first import takes a moment. This desktop portfolio copy runs without an Android SDK or store plugins.

Move with **WASD** or the **arrow keys**, fire with **Space**, and launch a homing missile with **X** when you have one. **Esc** pauses.

## Inside the project

### Five sectors in each world

The campaign has 18 worlds and 90 sectors. You meet each world's boss three times, with a swarm battle between encounters. Your build and supplies carry forward, so a spread shot that cleared the swarm still has to earn its place against a single moving target.

| Sector | Example from World 1 | What you play |
| --- | --- | --- |
| 1 | The Quiet Belt | Fly through the first waves and a Surge, then meet the boss. The Warden marks the path of a tentacle before it strikes. |
| 2 | Brood Nest | The waves end in a Barrage. The whole swarm shares one bar, and taking out a larger enemy drains more of it. |
| 3 | Hollow Reef | Fight through the approach and face the boss's second form. The Warden can now aim three tentacles across neighboring lanes. |
| 4 | Black Chasm | A heavier Barrage keeps more enemies on screen at once. Formations arrive faster as the shared bar falls. |
| 5 | The Hive Heart | The final boss enters straight away. You bring the hull, weapons and ammunition you carried out of sector 4. |

### The three boss encounters

The middle fight changes something you learned in the first. Bloatmaw turns around for a second charge just when it seems safe to move back. In the Silk Deep the change is visible in the body itself. The cocoon that blocked your lane with silk hatches into a moth that can chase you out of it.

<details>
<summary>All 18 worlds and how their bosses evolve</summary>

| World | Sector 1 · First encounter | Sector 3 · What changes | Sector 5 · Final encounter |
| --- | --- | --- | --- |
| The Hive | **Warden** aims a tentacle at your ship. Dodge the tip and fire at the open eye. | Several tentacles can strike together and cover neighboring lanes. | **Elder Warden** lashes with the full brood of tentacles. Each whip in its frenzy takes fresh aim. |
| The Drowned Moon | **Bloatmaw** points its horn at you before charging across the screen. | It turns offscreen and charges back. Its gulp can pull you toward its mouth. | **Abyssal Bloatmaw** has a cracked basalt shell. Its Maelstrom sends spikes spiraling out from the body. |
| The Hollow Moon | **Orrery** slings a moonlet from a ring around its central eye. | A second moonlet follows the first. During Eclipse, a patch of shadow tracks your ship. | **Grand Orrery** brings five rings into alignment. Its beams sweep across the screen and reverse. |
| The Foundry | **Harvester** unfolds a claw from its hull. Bait a grab, then shoot the light in the stuck claw. | The three drills detach from the claw and fly at you. | **Harvester Titan** grows horns along its hull. Draw the drills to one side to leave a route back to the claw. |
| The Silk Deep | **Chrysalis** hangs from the ceiling and throws webs across flight lanes. | Its shell sheds shards and its bloom splits into two mirrored streams. | **Veilwing** emerges from the cocoon. Each wingbeat sends a tornado at your current height. |
| The Mirror Reach | **Mirror Swarm** assembles a face from drones. Aim at its forehead crystal. | Drones peel away from the face to form its Kaleidoscope pattern. | **Mirror Overmind** rebuilds its face into a copy of your ship. Break the copy while its guns charge to cancel the volley. |
| The Molten Crag | **Golem** throws a bouncing rock. Fly underneath as it rises. | Its other arm throws a second rock. | **Magma Titan** wears a crystal crown. Watch the landing marks as its meteors fall. |
| The Frozen Waste | **Grimfrost** lobs snowballs at marked spots. | It pulls off its own head and throws it at you. | **Absolute Zero** drives you behind a moving slab during Whiteout. After the third blast its amber core takes double damage for two seconds. |
| The Abyssal Trench | **Leviathan** lunges along a marked path. Break a back plate to expose the weak point underneath. | It swims a tightening coil around your ship. Escape before the loop closes. | **Deep Sovereign** ambushes from the screen edges. Look for the head before committing to a dodge. |
| The Ember Sky | **Phoenix** dives and spreads feathers around its exposed heart. | It dives twice in succession and raises pillars of fire. | **Solar Phoenix** burns down to an egg and hatches blue. During Supernova, each wingbeat shifts the gap in the fire. |
| The Iron Front | **Colossus** sends a shockwave along the ground. Break a knee for a shot at its core. | A spinning arm gun fires bursts of tracers, and its missile salvos come in pairs. | **Omega Colossus** fires its aimed cannon three times in a row. During its missile volleys, find the unmarked row. |
| The White Steppe | **Rimetusk** sends ice spikes along the ground. Aim for the forehead crystal. | Its trunk draws the ship in. Fly against the pull to keep your distance. | **Ancient Rimetusk** calls a herd. Climb above the first row, then drop into the lane it clears. |
| The Thorn Garden | **Thornmantis** marks a lane before striking with a scythe. | The other scythe follows, and the mantis can pounce from overhead. | **Thorn Empress** chains three scythe strikes. During its dance, the gap between slashes moves with each wave. |
| The Wreck Shoals | **Keelsaw** lines up its saw with the ship. Changing height leaves its gills exposed to fire. | An anchor drops from the wreck and swings across the flight path. | **Keelsaw Prime** raises the wreck and drives it across the screen. Move above or below the hull before it crosses. |
| The Singing Fen | **Cantor** snaps its tongue across your lane. Aim for the frog's eye. | It leaps twice before resting and sends out sound rings with gaps. | **High Cantor** conducts the Grand Chorus. Follow the pale green band as it shifts between beats. |
| The Glassworks | **Kilnray** banks into a low pass and sheds glass splinters. | **Crown Kilnray** follows its first spread with a delayed second spread. | **Sovereign Kilnray** leaves you a way to break its crown during Glasswake. Lay a trail of glass and lure the ray through it once it turns blue-green. |
| The Rime Forest | **Glacial Strix** fixes its eyes on the ship. An ice wall can block its stare. | Its feather fans come in pairs and it adds a dive. | **Elder Strix** calls three broken rings during Long Night. Each hoot marks the next opening before the ring reaches you. |
| The Glass Sea | **Pyre Djinn** offers a wish orb. Shoot it when its ring turns solid gold to send it back. | Both hands cast orbs, and molten glass erupts from marked spots below. | **Inferno Djinn** can return your wish. Watch the ring again before taking the next shot. |

</details>

The [sector rules](scripts/game_sectors.gd) schedule the encounters. The [boss tips](scripts/boss_tips.gd) show players where to aim and how to dodge after a defeat.

### Controls, saves and performance

- [Touch controls](scripts/mobile_controls.gd) keep track of the finger steering the ship so a second finger can fire a missile without interrupting movement.
- [Sector checkpoints](scripts/run_checkpoint.gd) let a player close the game mid-flight and restart at the beginning of that sector with the build and supplies they brought in.
- [The Surge test](scripts/surge_test.gd) recreates a crowded wave with spread fire, chain lightning, and two timed explosions. Run `godot --path . -- --surge-test` to fly the same 18-second encounter twice and compare frame times.

## Run a check

With Godot 4.5.1 available as `godot`, run these from the repository root:

```sh
godot --headless --editor --import --path .
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/checkpoints.gd
```
