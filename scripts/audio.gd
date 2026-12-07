extends Node
## Sound effects and music, synthesized (chiptune-style: scratchpad audio/synth.py; sf158's weapon
## and ARMORY sounds: audio/anime.py). A small
## pool of players for effects (with per-sound rate limits so rapid fire never turns into a
## drone) and two music players that crossfade between tracks. N cycles sound: all on, music
## off, all off.
const SFX := {
	"pip_chirp": preload("res://assets/audio/pip_chirp.wav"),
	"alarm": preload("res://assets/audio/alarm.wav"),
	"click": preload("res://assets/audio/click.wav"),
	"coin": preload("res://assets/audio/coin.wav"),
	"dash": preload("res://assets/audio/dash.wav"),
	"defeat": preload("res://assets/audio/defeat.wav"),
	"explode": preload("res://assets/audio/explode.wav"),
	"gem": preload("res://assets/audio/gem.wav"),
	"hit": preload("res://assets/audio/hit.wav"),
	"hurt": preload("res://assets/audio/hurt.wav"),
	"laser": preload("res://assets/audio/laser.wav"),
	"levelup": preload("res://assets/audio/levelup.wav"),
	"missile": preload("res://assets/audio/missile.wav"),
	"pick": preload("res://assets/audio/pick.wav"),
	"pickup": preload("res://assets/audio/pickup.wav"),
	"rumble": preload("res://assets/audio/rumble.wav"),
	"shield": preload("res://assets/audio/shield.wav"),
	"shoot": preload("res://assets/audio/shoot.wav"),
	"victory": preload("res://assets/audio/victory.wav"),
	"zap": preload("res://assets/audio/zap.wav"),
	# (sf158, Jim: "I want satisfying audio for the bullet and the armories" ... "more modern, like
	# anime sounds", picked from the Sound Lab) The ship's own weapons and ARMORY supplies, made by
	# scratchpad audio/anime.py (D beam mecha, F blade action). Boss encounters use the planet’s boss music.
	"shot": preload("res://assets/audio/sfx_shot.wav"),
	"shot_hit": preload("res://assets/audio/sfx_shot_hit.wav"),
	"missile_launch": preload("res://assets/audio/sfx_missile.wav"),
	"laser_beam": preload("res://assets/audio/sfx_laser.wav"),
	"shield_up": preload("res://assets/audio/sfx_shield_up.wav"),
	"shield_block": preload("res://assets/audio/sfx_shield_block.wav"),
	"bomb_throw": preload("res://assets/audio/sfx_bomb_throw.wav"),
	"bomb_blast": preload("res://assets/audio/sfx_bomb_blast.wav"),
	"ice": preload("res://assets/audio/sfx_ice.wav"),
	# (sf162, Jim: "Put sounds on seeker missiles") The SEEKER POD's launch; (sf175, Jim: "change
	# seeker pod sound") remade in the beam-bass family (audio/seeker2.py).
	"seeker": preload("res://assets/audio/sfx_seeker.wav"),
	# (sf172, Jim: "Change sound of rocket and shield ... something with satisfying bass" and "add
	# sounds with skills that creates a combo", picked in the Sound Lab round 3; scratchpad
	# audio/bass.py) The shield (raised H, block I) on the laser's and blast bomb's deep bass; the
	# fusions: one forming, and each one's signature moment.
	"fusion": preload("res://assets/audio/sfx_fusion.wav"),
	"tesla": preload("res://assets/audio/sfx_tesla.wav"),
	"wildfire": preload("res://assets/audio/sfx_wildfire.wav"),
	"reflect": preload("res://assets/audio/sfx_reflect.wav"),
	"comet": preload("res://assets/audio/sfx_comet.wav"),
	# (sf173, Jim: "add shock sound for arc lightning") Arc Lightning leaping between monsters
	# (scratchpad audio/shock.py).
	"shock": preload("res://assets/audio/sfx_shock.wav"),
	# (sf190, Jim: "Do 3 4 6", a different clash sound among them) LASER WARS: two beams clashing, a
	# strike, the count-in's ticks and FIGHT, a round won, the duel won and lost (scratchpad
	# audio/duel.py).
	"duel_clash": preload("res://assets/audio/sfx_duel_clash.wav"),
	"duel_strike": preload("res://assets/audio/sfx_duel_strike.wav"),
	"duel_tick": preload("res://assets/audio/sfx_duel_tick.wav"),
	"duel_fight": preload("res://assets/audio/sfx_duel_fight.wav"),
	"duel_round": preload("res://assets/audio/sfx_duel_round.wav"),
	"duel_win": preload("res://assets/audio/sfx_duel_win.wav"),
	"duel_lose": preload("res://assets/audio/sfx_duel_lose.wav"),
}
## (sf160, Jim: "background music for different regions and boss fights", synthwave, approved in the
## Music Lab) A region track and a boss track per planet, made by scratchpad music/songs.py. Each
## plays its intro once, then loops from LOOP_AT (s). The old chiptune boss and title tracks are
## no longer used (the title screen plays the chosen world's track).
const MUSIC := {
	"khepri": preload("res://assets/audio/music-khepri.ogg"),
	"khepri-boss": preload("res://assets/audio/music-khepri-boss.ogg"),
	"thalassa": preload("res://assets/audio/music-thalassa.ogg"),
	"thalassa-boss": preload("res://assets/audio/music-thalassa-boss.ogg"),
	"prismara": preload("res://assets/audio/music-prismara.ogg"),
	"prismara-boss": preload("res://assets/audio/music-prismara-boss.ogg"),
	"ferrum": preload("res://assets/audio/music-ferrum.ogg"),
	"ferrum-boss": preload("res://assets/audio/music-ferrum-boss.ogg"),
	"pyrrha": preload("res://assets/audio/music-pyrrha.ogg"),
	"pyrrha-boss": preload("res://assets/audio/music-pyrrha-boss.ogg"),
}
const LOOP_AT := {"khepri": 9.6, "khepri-boss": 3.6364, "thalassa": 10.9091, "thalassa-boss": 4.0, "prismara": 8.2759, "prismara-boss": 3.4783, "ferrum": 8.8889, "ferrum-boss": 3.75, "pyrrha": 7.7419, "pyrrha-boss": 3.4286}
## Default level (dB) and minimum gap (s) per effect.
const LEVELS := {"shoot": [-17.0, 0.07], "hit": [-15.0, 0.05], "gem": [-16.0, 0.04], "coin": [-15.0, 0.06], "explode": [-8.0, 0.05], "hurt": [-4.0, 0.2], "pickup": [-6.0, 0.1], "levelup": [-5.0, 0.3], "pick": [-6.0, 0.1], "missile": [-8.0, 0.08], "laser": [-5.0, 0.1], "alarm": [-7.0, 1.0], "rumble": [-4.0, 0.5], "shield": [-6.0, 0.2], "dash": [-8.0, 0.1], "click": [-10.0, 0.05], "zap": [-10.0, 0.05], "victory": [-4.0, 1.0], "defeat": [-4.0, 1.0],
	"shot": [-15.0, 0.06], "shot_hit": [-13.0, 0.045], "missile_launch": [-5.0, 0.08], "laser_beam": [-3.0, 0.2],
	"shield_up": [-3.0, 0.3], "shield_block": [-5.0, 0.08], "bomb_throw": [-7.0, 0.1], "bomb_blast": [-1.0, 0.15], "ice": [-3.0, 0.5], "seeker": [-9.0, 0.15],
	"fusion": [-3.0, 0.5], "tesla": [-10.0, 0.3], "wildfire": [-9.0, 0.15], "reflect": [-4.0, 0.3], "comet": [-6.0, 0.2], "shock": [-9.0, 0.12],
	"duel_clash": [-3.0, 0.1], "duel_strike": [-3.0, 0.08], "duel_tick": [-8.0, 0.1], "duel_fight": [-4.0, 0.3], "duel_round": [-5.0, 0.4], "duel_win": [-4.0, 1.0], "duel_lose": [-5.0, 1.0]}
## (sf158) Rapid little sounds (every shot and hit) take turns on their own few voices, so they
## never cut short a laser, a blast or a shield still ringing on the others.
const RAPID := ["shot", "shot_hit", "shoot", "hit", "gem", "coin", "zap", "explode", "click", "tesla", "wildfire", "shock"]
const RAPID_VOICES := 6
## (sf158) Only the new sounds play: the old chiptune ones stay off, as Jim asked earlier (set
## `legacy` to bring them back).
## (sf159, Jim: "Remove the bullet sounds") Firing makes no sound ("shot" is left out); hits still do.
## (sf175, Jim: "remove sound of bullets hitting monsters") Nor do the hits ("shot_hit" left out).
const MODERN := ["pip_chirp", "missile_launch", "laser_beam", "shield_up", "shield_block", "bomb_throw", "bomb_blast", "ice", "seeker", "fusion", "tesla", "wildfire", "reflect", "comet", "shock", "duel_clash", "duel_strike", "duel_tick", "duel_fight", "duel_round", "duel_win", "duel_lose"]
var legacy := false
var headless := false
## (sf158) The SOUND setting, kept between launches (its own small file, not the pilot's save).
const SETTINGS_PATH := "user://sound.cfg"
const MUSIC_DB := -10.0
const VOICES := 10
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var rapid_voices: Array[AudioStreamPlayer] = []
var next_rapid := 0
var last := {}
var clock := 0.0
var track := ""
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var fade := 1.0
## 0 = sound and music, 1 = effects only, 2 = silent. (sf160) Sound and music by default, now the
## music is new too (sf158 had effects only). N or SETTINGS > SOUND cycles it, and the choice is kept.
var mode := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(VOICES):
		var p := AudioStreamPlayer.new()
		add_child(p)
		voices.append(p)
	for i in range(RAPID_VOICES):
		var p := AudioStreamPlayer.new()
		add_child(p)
		rapid_voices.append(p)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	add_child(music_a)
	add_child(music_b)
	for key in MUSIC:
		var s: AudioStream = MUSIC[key]
		if s is AudioStreamOggVorbis:
			s.loop = true
			s.loop_offset = float(LOOP_AT.get(key, 0.0))
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK: mode = clampi(int(cfg.get_value("sound", "mode", mode)), 0, 2)
	# Headless runs (tests, simulations) stay silent.
	headless = DisplayServer.get_name() == "headless"
	if headless: mode = 2

func _process(delta: float) -> void:
	clock += delta
	if fade < 1.0:
		fade = minf(1.0, fade + delta / 0.8)
		music_a.volume_db = lerpf(-60.0, music_level(), fade)
		music_b.volume_db = lerpf(music_level(), -60.0, fade)
		if fade >= 1.0: music_b.stop()

func music_level() -> float:
	return MUSIC_DB if mode == 0 else -80.0

## Plays an effect (skipped if the same effect played within its minimum gap).
func play(name: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if mode == 2 or not SFX.has(name) or not (legacy or MODERN.has(name)): return
	var spec: Array = LEVELS.get(name, [-8.0, 0.05])
	if clock - float(last.get(name, -10.0)) < float(spec[1]): return
	last[name] = clock
	var p := pick_voice(RAPID.has(name))
	p.stream = SFX[name]
	p.volume_db = float(spec[0]) + db
	p.pitch_scale = pitch
	# (Headless test runs choose the voice but never start it: a playback left in the audio
	# server at exit shows up as "resources still in use".)
	if not headless: p.play()

## (sf158) A free voice of the right pool, else the one whose turn it is.
func pick_voice(rapid: bool) -> AudioStreamPlayer:
	var pool := rapid_voices if rapid else voices
	var start := next_rapid if rapid else next_voice
	var p: AudioStreamPlayer = pool[start]
	for k in range(pool.size()):
		var q: AudioStreamPlayer = pool[(start + k) % pool.size()]
		if not q.playing:
			p = q
			start = (start + k) % pool.size()
			break
	if rapid: next_rapid = (start + 1) % pool.size()
	else: next_voice = (start + 1) % pool.size()
	return p

## Switches the music, crossfading (same track: keeps playing).
func music(name: String) -> void:
	if name == track or not MUSIC.has(name): return
	# (Headless runs only note the track: a stream left playing at exit is "still in use".)
	if mode == 2 or headless:
		track = name
		return
	track = name
	var old := music_a
	music_a = music_b
	music_b = old
	music_a.stream = MUSIC[name]
	music_a.volume_db = -60.0
	music_a.play()
	fade = 0.0

func cycle_mode() -> void:
	mode = (mode + 1) % 3
	music_a.volume_db = music_level()
	if mode == 0 and not headless and not music_a.playing and MUSIC.has(track):
		music_a.stream = MUSIC[track]
		music_a.play()
	if mode == 2:
		for v in voices + rapid_voices: v.stop()
	if DisplayServer.get_name() != "headless":
		var cfg := ConfigFile.new()
		cfg.set_value("sound", "mode", mode)
		cfg.save(SETTINGS_PATH)

func mode_name() -> String:
	return ["ON", "MUSIC OFF", "OFF"][mode]

func _exit_tree() -> void:
	for p in voices + rapid_voices + [music_a, music_b]:
		p.stop()
		p.stream = null
