extends Node
## Dedicated phone benchmark. Only its APK (or the desktop --surge-test argument) boots here.
const Game = preload("res://scenes/main.tscn")
const Stats = preload("res://scripts/frame_stats.gd")
const LENGTH := 18.0
const BOMB_AT := [7.0, 12.0]
const LOADOUT := ["spread", "chain", "spread", "chain", "rapid", "rapid", "rapid",
	"multishot", "multishot", "twin", "pierce", "ricochet", "burn", "wingman"]

@onready var panel: ColorRect = $Overlay/Panel
@onready var stack: VBoxContainer = $Overlay/Panel/Center/Stack
@onready var meter: Label = $Overlay/Meter
var game
var bomb_index := 0
var samples := PackedFloat32Array()
var last_us := 0
var window_ms := 0.0
var window_frames := 0
var peak_shots := 0
var peak_arcs := 0
var peak_mobs := 0

func _ready() -> void:
	stack.get_node("Start").pressed.connect(start_run)

func start_run() -> void:
	if is_instance_valid(game): return
	game = Game.instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	add_child(game)
	game.profile.graphics = "high"
	game.set_quality(false)
	game.set_world(1)
	game.start_game(false, false)
	game.stage = 2
	game.next_stage()
	game.build.hive_builds = true
	for id in LOADOUT: game.build.take(id)
	game.skills_enabled = false
	game.clones = LENGTH + 1.0
	game.missiles = 6
	game.rng.seed = 2196
	seed(2196)
	game.elapsed = game.T.SURGE_START
	# Let the first group enter together before the gun opens.
	game.shot_timer = 2.8
	game.show_frame_stats = false
	game.frame_stats.reset()
	bomb_index = 0
	last_us = 0
	window_ms = 0.0
	window_frames = 0
	samples.clear()
	peak_shots = 0
	peak_arcs = 0
	peak_mobs = 0
	panel.hide()
	meter.text = "HIGH   ·   18 s"
	meter.show()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(game) or game.paused or game.state != "playing": return
	if bomb_index < BOMB_AT.size() and game.elapsed - game.T.SURGE_START >= BOMB_AT[bomb_index]:
		game.bombs += 1
		game.blast_bomb()
		bomb_index += 1

func _process(_delta: float) -> void:
	if not is_instance_valid(game): return
	if game.state != "playing":
		finish(false)
		return
	if game.paused or game.drafting:
		last_us = 0
		return
	if game.profile.graphics != "high":
		game.profile.graphics = "high"
		game.set_quality(false)
	var now := Time.get_ticks_usec()
	var elapsed: float = game.elapsed - game.T.SURGE_START
	if last_us != 0:
		var ms := (now - last_us) / 1000.0
		samples.append(ms)
		window_ms += ms
		window_frames += 1
	last_us = now
	peak_shots = maxi(peak_shots, game.bullets.size())
	peak_arcs = maxi(peak_arcs, game.arcs.size())
	peak_mobs = maxi(peak_mobs, game.enemies.size())
	if window_ms >= 500.0:
		var mean_ms := window_ms / window_frames
		meter.text = "HIGH   ·   %.0f FPS   ·   %.1f ms   ·   %d s" % [1000.0 / mean_ms, mean_ms, maxi(0, ceili(LENGTH - elapsed))]
		window_ms = 0.0
		window_frames = 0
	if elapsed >= LENGTH: finish(true)

func finish(complete: bool) -> void:
	var s := Stats.summarize(samples)
	stack.get_node("Title").text = "Surge results" if complete else "Flight ended early"
	stack.get_node("Body").text = ("High graphics   ·   %.1f s of flight\n" % (game.elapsed - game.T.SURGE_START)
		+ "Average %.0f FPS   ·   Slowest 1%% cutoff %.1f ms\n" % [1000.0 / maxf(0.1, s.avg), s.p99]
		+ "Worst frame %.1f ms   ·   %d frames over 33 ms\n" % [s.worst, s.spikes]
		+ "Peaks   ·   %d shots   ·   %d monsters   ·   %d lightning arcs" % [peak_shots, peak_mobs, peak_arcs])
	stack.get_node("Start").text = "Run again"
	game.queue_free()
	game = null
	meter.hide()
	panel.show()
