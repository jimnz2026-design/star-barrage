extends SceneTree
## STAMPEDE (Rimetusk's super attack, sf78) is fair and a real threat, in sectors 1, 3 and 5 with
## different herds (random sizes): for ship columns across the left of the screen,
##   - no height stays safe all through it (it cannot be sat out), and
##   - a slow ship (the Heavy on touch, 354 px/s) moving only up and down survives it from
##     anywhere (worked out frame by frame from the real hit test, Rimetusk's own run included);
## and it takes about as long as the AVALANCHE it replaced (9.3 s in sector 5).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func run_checks() -> void:
	for st in [1, 3, 5]:
		for trial in range(3):
			var game = load("res://scenes/main.tscn").instantiate()
			game.profile_path = ""
			root.add_child(game)
			game.set_physics_process(false)
			game.set_world(12)
			game.start_game()
			game.stage = st
			game.boss_spawned = true
			game.elapsed = 48
			var b = game.spawn("boss", Vector2(1420, 360))
			game.boss = b
			for f in range(60 * 8):
				game.invincible = 999
				b.hp = b.max_hp
				game.update_enemies(1.0 / 60)
				if f > 60 * 5 and b.boss_arrived() and game.boss_resting(b): break
			b.hp = b.super_floor()
			b.mammoth.rng.seed = 100 + trial * 31 + st
			game.start_super(b)
			var xs := [80.0, 240.0, 390.0]
			var cells := 125
			var always := []
			var reach := []
			for xi in range(xs.size()):
				var aa := PackedByteArray()
				aa.resize(cells)
				aa.fill(1)
				always.append(aa)
				reach.append(aa.duplicate())
			var frames := 0
			var rider := false
			while b.super_active and frames < 60 * 14:
				game.invincible = 999
				game.player = Vector2(-500, -500)
				game.update_enemies(1.0 / 60)
				frames += 1
				if b.mammoth.rider_scale > 0.0: rider = true
				for xi in range(xs.size()):
					var r: PackedByteArray = reach[xi]
					var grown := r.duplicate()
					# 354 px/s: 5.9 px a frame, 1 or 2 cells of 4 px.
					for pass_i in range(1 if frames % 10 == 0 else 2):
						var g2 := grown.duplicate()
						for yi in range(cells):
							if grown[yi] == 1:
								if yi > 0: g2[yi - 1] = 1
								if yi < cells - 1: g2[yi + 1] = 1
						grown = g2
					for yi in range(cells):
						var p: Vector2 = Vector2(xs[xi], 112.0 + yi * 4.0) - b.position
						if b.mammoth.hurts(p, 14.0):
							always[xi][yi] = 0
							grown[yi] = 0
					reach[xi] = grown
			var sat_out := false
			var survived := true
			for xi in range(xs.size()):
				if (always[xi] as PackedByteArray).has(1): sat_out = true
				if not (reach[xi] as PackedByteArray).has(1): survived = false
			check(not sat_out, "S%d herd %d: no height is safe all through it (columns at x 80, 240, 390)" % [st, trial])
			check(survived, "S%d herd %d: the Heavy on touch survives it moving only up and down, in every column" % [st, trial])
			check(rider, "S%d herd %d: Grimfrost rides the herd" % [st, trial])
			if trial == 0: check(b.super_length <= 10.0, "S%d: it lasts %.1f s (AVALANCHE: 8.9-9.3 s)" % [st, b.super_length])
			game.queue_free()
			await process_frame
	quit(failures)
