# Star Barrage

I wanted to make a phone game that felt like Nokia’s *Space Impact*. In Star Barrage you steer with one thumb, build up your ship during a run, and learn each boss by watching it move. Sectors are short so you can play one and put the phone away.

![Star Barrage gameplay. The ship fires through a swarm, then moves out of the Warden’s marked lane as a tentacle lashes across the screen.](media/gameplay.webp)

*12 seconds in the Quiet Belt. First a Surge, then the Warden’s tentacle strike.*

## Play it

Open `project.godot` in **Godot 4.5.1 Standard** and press **F5**. The first import takes a moment. This desktop portfolio copy runs without an Android SDK or store plugins.

Move with **WASD** or the **arrow keys**, fire with **Space**, and launch a homing missile with **X** when you have one. **Esc** pauses.

## Inside the project

- [Touch controls](scripts/mobile_controls.gd) keep track of the finger steering the ship so a second finger can fire a missile without interrupting movement.
- [Pyre Djinn](scripts/djinn_rig.gd) throws a wish that the player can shoot back. An early hit shatters it. A solid gold ring signals the return window. Originally, moving out of its lane could keep the ring from ever turning gold. The orb now arms during flight, and the same check drives the ring and the hit response. [In-game screenshot](media/pyre-djinn.png)
- [Sector checkpoints](scripts/run_checkpoint.gd) let a player close the game mid-flight and restart at the beginning of that sector with the build and supplies they brought in.
- [The Surge test](scripts/surge_test.gd) recreates a crowded wave with spread fire, chain lightning, and two timed explosions. Run `godot --path . -- --surge-test` to fly the same 18-second encounter twice and compare frame times.

## Run a check

With Godot 4.5.1 available as `godot`, run these from the repository root:

```sh
godot --headless --editor --import --path .
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/checkpoints.gd
```
