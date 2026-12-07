extends Node2D
## Lightweight enemy/pickup data and rendering. Motion and collisions are directed by Game.
const Art = preload("res://scripts/ship_art.gd")
const FrameStats = preload("res://scripts/frame_stats.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const SENTRY = preload("res://assets/sentry-pixel.png")
const SCOUT_SHEET = preload("res://assets/campaign-scouts.png")
const SCOUT_KINDS := ["scout", "nibbler", "moth", "drone", "grub", "mite", "cinder", "flurry", "viper", "emberling", "hornet", "owl", "dartfly", "shrimp", "glassfly", "sparkdrone", "snowfinch", "flamescarab"]
const SCOUT_CELL := Vector2(80, 64)
const SCOUT_FRAMES := 12
const SCOUT_CYCLES := [1.65, 1.8, 1.8, 2.4, 1.35, 2.2, 1.3, 1.45, 1.25, 2.0, 3.5, 1.2, 3.15, 1.65, 2.8, 2.15, 1.9, 1.85]
var scout_row := -1
var scout_phase := 0.0
const CombatArt = preload("res://scripts/combat_art.gd")
const JellyArt = preload("res://scripts/jelly_art.gd")
const BloatRig = preload("res://scripts/bloat_rig.gd")
const World2Art = preload("res://scripts/world2_art.gd")
const MoonArt = preload("res://scripts/moon_art.gd")
const OrreryRig = preload("res://scripts/orrery_rig.gd")
const HarvesterRig = preload("res://scripts/harvester_rig.gd")
const FoundryArt = preload("res://scripts/foundry_art.gd")
const ChrysalisRig = preload("res://scripts/chrysalis_rig.gd")
const VeilwingRig = preload("res://scripts/veilwing_rig.gd")
const SilkArt = preload("res://scripts/silk_art.gd")
const MirrorRig = preload("res://scripts/mirror_rig.gd")
const MirrorArt = preload("res://scripts/mirror_art.gd")
const GolemRig = preload("res://scripts/golem_rig.gd")
const CragArt = preload("res://scripts/crag_art.gd")
const SnowmanRig = preload("res://scripts/snowman_rig.gd")
const FrostArt = preload("res://scripts/frost_art.gd")
const LeviathanRig = preload("res://scripts/leviathan_rig.gd")
const TrenchArt = preload("res://scripts/trench_art.gd")
const PhoenixRig = preload("res://scripts/phoenix_rig.gd")
const EmberArt = preload("res://scripts/ember_art.gd")
const ColossusRig = preload("res://scripts/colossus_rig.gd")
const FrontArt = preload("res://scripts/front_art.gd")
const MammothRig = preload("res://scripts/mammoth_rig.gd")
const SteppeArt = preload("res://scripts/steppe_art.gd")
const MantisRig = preload("res://scripts/mantis_rig.gd")
const GardenArt = preload("res://scripts/garden_art.gd")
const ShoalsArt = preload("res://scripts/shoals_art.gd")
const CantorRig = preload("res://scripts/cantor_rig.gd")
const FenArt = preload("res://scripts/fen_art.gd")
const KilnrayRig = preload("res://scripts/kilnray_rig.gd")
const YardArt = preload("res://scripts/yard_art.gd")
const StrixRig = preload("res://scripts/strix_rig.gd")
const RimeArt = preload("res://scripts/rime_art.gd")
const DjinnRig = preload("res://scripts/djinn_rig.gd")
const PyreArt = preload("res://scripts/pyre_art.gd")
const Evolution = preload("res://scripts/evolution.gd")
## Colour of each world's final-form aura and burst (World 1 to 18).
const FINAL_COLORS := [Color(0.78, 0.35, 1.0), Color(1.0, 0.3, 0.35), Color(1.0, 0.78, 0.3), Color(1.0, 0.35, 0.25), Color(0.9, 0.7, 1.0), Color(0.55, 0.9, 1.0), Color(1.0, 0.55, 0.15), Color(0.45, 0.85, 1.0), Color(0.45, 0.8, 1.0), Color(1.0, 0.72, 0.3), Color(1.0, 0.4, 0.25), Color(0.5, 0.85, 1.0), Color(1.0, 0.4, 0.75), Color(0.35, 0.95, 0.85), Color(0.95, 0.55, 1.0), Color(0.55, 0.8, 1.0), Color(0.7, 0.92, 1.0), Color(1.0, 0.55, 0.25)]
## The World 6 boss (Mirror Swarm) and the World 7 boss (Golem).
var gunner: RefCounted
var mirror: RefCounted
var golem: RefCounted
## The World 8 boss (Grimfrost) and the World 9 boss (the Leviathan).
var snowman: RefCounted
var leviathan: RefCounted
## Both serpents share the same attack-warning layer.
var lev_warnings: Node2D
## (sf93) Its twin during AMBUSH (leviathan_twin.gd), or null.
var lev_twin: Node2D
## The World 10 boss and its painted plumage.
var phoenix: RefCounted
var phoenix_art: Node2D
## Shared 3D view for the Colossus and Rimetusk.
var view3d: Node2D
## The World 11 boss (the Colossus); it uses view3d too (colossus_3d.gd).
var colossus: RefCounted
## The World 12 boss (Rimetusk, the ice mammoth); it uses view3d too (mammoth_3d.gd).
var mammoth: RefCounted
## (sf105) The World 13 boss (the Thornmantis), a 2.5D rig (mantis_rig.gd).
var mantis: RefCounted
## (sf118) Keelsaw retains the original World 14 species key for campaign compatibility.
var crab: RefCounted
## (sf120) The World 15 boss (the Cantor), a 2.5D rig (cantor_rig.gd).
var cantor: RefCounted
## (sf126) The World 16 boss (the Kilnray), a 2.5D rig (kilnray_rig.gd).
var kilnray: RefCounted
## (sf129) The World 17 boss (the Glacial Strix), a 2.5D rig (strix_rig.gd).
var strix: RefCounted
## (sf130) The World 18 boss (the Pyre Djinn), a 2.5D rig (djinn_rig.gd).
var djinn: RefCounted
## The World 5 bosses: the Chrysalis (sectors 1–4) and the Veilwing (sector 5).
var chrysalis: RefCounted
var veilwing: RefCounted
## The Harvester's rig (World 4 boss).
var harvester: RefCounted
## The Orrery's rig (World 3 boss).
var orrery: RefCounted
var motion: RefCounted
var power_type := "twin"
var max_hp := 100
var kind := "scout"
var hp := 2
## Damage below a whole point, kept until it adds up (sf69: extra projectiles deal a share of a shot).
var dmg_frac := 0.0
var radius := 22.0
var age := 0.0
var base_y := 0.0
var cooldown := 1.6
var flash := 0.0
## (Bosses, sf77) The core's hit flash (s left) and how far its cover has closed (0..1); the two
## CoreFx layers that draw them.
var core_flash := 0.0
var cover_amt := 0.0
var core_fx: Array = []
var hurt := 0.0
var velocity := Vector2.ZERO
var tentacles: RefCounted
var shell: Sprite2D
var overlay: Node2D
var wince := 0.0
## The Warden's eyelids: 0 open, 1 shut. It shuts its eye while its tentacles attack and cannot
## be hurt until it opens again (see eye_shut()).
var lid := 0.0
## SUPER ATTACK (every boss; game.gd update_super decides when): while it runs the boss cannot be hurt. The plan is a
## timeline of {t, do, ...} steps the game carries out; after it the next one comes at random.
var super_active := false
var super_time := 0.0
var super_count := 0
var super_wait := 0.0
var super_plan: Array = []
var super_name := ""
var super_length := 0.0
## (sf88) The super attack clock (game.gd update_super): started once the boss is attackable;
## SUPER ATTACK INCOMING (s left); after one, how long its next attack may still be hurried (s left).
var super_armed := false
## How long a due super attack has been waiting for the boss to finish an attack.
var super_due := 0.0
var super_warn := 0.0
var super_kick := 0.0
var volley := 0
var eye_look := Vector2.ZERO
## "warden" (World 1) or "bloat" (World 2) when kind is "boss".
var species := "warden"
var bloat: RefCounted
var lunge := 0.0
var windup := 0.0
var attack_target := Vector2.ZERO
var committed := false
## A barrage swarm member spits one aimed shot this long after it is well on screen (sf83; < 0: never).
var spit := -1.0
var gape := 0.12
## The sector the boss was spawned in, and seconds since a sector-5 boss arrived and began its
## final-form burst (-1 before). See evolution.gd.
var stage := 1
var evolve_age := -1.0
## The Elder Warden's spine nova: tell countdown, wait until the next, and spike regrowth.
var nova_tell := 0.0
var nova_wait := 5.0
var regrow := 1.0
## Skill effects on this monster: burning (s left, next tick), cryo slow (s left), orbiter
## hit cooldown.
var burn := 0.0
## Incendiary stacks burning on it.
var burn_stacks := 0
var burn_tick := 0.0
var chill := 0.0
var orbit_cd := 0.0
## (sf93) A surge's fodder (any hit downs it; touching the ship is a light hit and it is gone), or
## a surge's elite (a tougher monster that holds its ground while the surge lasts).
var fragile := false
var elite := false
## An angler below 30% HP stops waiting and attacks relentlessly.
var enraged := false

func body_hit(from: Vector2, to: Vector2, padding: float = 0.0) -> bool:
	if kind == "boss" and species == "mirror":
		return mirror.body_hit(from-position, padding) or mirror.body_hit(to-position, padding)
	if kind == "boss" and species == "golem":
		return golem.body_hit(from-position, padding) or golem.body_hit(to-position, padding)
	if kind == "boss" and species == "snowman":
		return snowman.body_hit(from-position, padding) or snowman.body_hit(to-position, padding)
	if kind == "boss" and species == "leviathan":
		return leviathan.body_hit(from-position, padding) or leviathan.body_hit(to-position, padding)
	if kind == "boss" and species == "phoenix":
		return phoenix.hurts(from-position, padding) or phoenix.hurts(to-position, padding)
	if kind == "boss" and species == "colossus":
		return colossus.hurts(from-position, padding) or colossus.hurts(to-position, padding)
	if kind == "boss" and species == "mammoth":
		return mammoth.hurts(from-position, padding) or mammoth.hurts(to-position, padding)
	if kind == "boss" and species == "mantis":
		return mantis.body_hit(from-position, padding) or mantis.body_hit(to-position, padding)
	if kind == "boss" and species == "crab":
		return crab.body_hit(from-position, padding) or crab.body_hit(to-position, padding)
	if kind == "boss" and species == "cantor":
		return cantor.body_hit(from-position, padding) or cantor.body_hit(to-position, padding)
	if kind == "boss" and species == "kilnray":
		return kilnray.body_hit(from-position, padding) or kilnray.body_hit(to-position, padding)
	if kind == "boss" and species == "strix":
		return strix.body_hit(from-position, padding) or strix.body_hit(to-position, padding)
	if kind == "boss" and species == "djinn":
		return djinn.body_hit(from-position, padding) or djinn.body_hit(to-position, padding)
	if kind == "boss" and species == "harvester":
		return harvester.body_hit(from-position, padding) or harvester.body_hit(to-position, padding)
	if kind == "boss" and species == "chrysalis":
		return chrysalis.body_hit(from-position, padding) or chrysalis.body_hit(to-position, padding)
	if kind == "boss" and species == "veilwing":
		return veilwing.body_hit(from-position, padding) or veilwing.body_hit(to-position, padding)
	if kind == "boss" and species == "orrery":
		return orrery.body_hit(from-position, padding) or orrery.body_hit(to-position, padding)
	if kind == "boss" and species == "bloat":
		# Its hide (or puffed-up ball) and its teeth hurt on contact.
		return bloat.body_hit(from-position, to-position, padding)
	var dimensions := Vector2(radius,radius)
	match kind:
		"jelly": dimensions = Vector2(44,50)
		"nibbler": dimensions = Vector2(28,16)
		"angler": dimensions = Vector2(58,34)
		"moth": dimensions = Vector2(34,22)
		"ray": dimensions = Vector2(56,50)
		"geode": dimensions = Vector2(58,40)
		"drone": dimensions = Vector2(32,20)
		"saw": dimensions = Vector2(68,36)
		"bristleback": dimensions = Vector2(45, 23)
		"turret": dimensions = Vector2(44,38)
		"grub": dimensions = Vector2(30,15)
		"weaver": dimensions = Vector2(40,30)
		"sporepod": dimensions = Vector2(30,50)
		"mite": dimensions = Vector2(20,16)
		"prism": dimensions = Vector2(28,42)
		"relay": dimensions = Vector2(34,34)
		"cinder": dimensions = Vector2(20,20)
		"slag": dimensions = Vector2(44,40)
		"totem": dimensions = Vector2(30,60)
		"flurry": dimensions = Vector2(20,20)
		"wisp": dimensions = Vector2(34,36)
		"sentinel": dimensions = Vector2(34,44)
		"viper": dimensions = Vector2(30,14)
		"nautilus": dimensions = Vector2(34,32)
		"isopod": dimensions = Vector2(44,22)
		"emberling": dimensions = Vector2(29,17)
		"kite": dimensions = Vector2(28,42)
		"drake": dimensions = Vector2(65,32)
		"hornet": dimensions = Vector2(20,12)
		"flak": dimensions = Vector2(26,26)
		"strider": dimensions = Vector2(26,26)
		"owl": dimensions = Vector2(20,14)
		"hailcloud": dimensions = Vector2(30,20)
		"boar": dimensions = Vector2(30,22)
		"dartfly": dimensions = Vector2(26,10)
		"puffbloom": dimensions = Vector2(28,30)
		"pitcher": dimensions = Vector2(20,34)
		"shrimp": dimensions = Vector2(26,10)
		"seamine": dimensions = Vector2(22,22)
		"cannoncrab": dimensions = Vector2(26,20)
		"glassfly": dimensions = Vector2(26,10)
		"chimebell": dimensions = Vector2(20,26)
		"geodesnail": dimensions = Vector2(28,20)
		"sparkdrone": dimensions = Vector2(24,14)
		"teslabuoy": dimensions = Vector2(20,30)
		"magcrawler": dimensions = Vector2(30,20)
		"snowfinch": dimensions = Vector2(24,14)
		"pinewisp": dimensions = Vector2(22,22)
		"rimetortoise": dimensions = Vector2(30,22)
		"flamescarab": dimensions = Vector2(24,14)
		"lampwisp": dimensions = Vector2(18,26)
		"kilnbeast": dimensions = Vector2(30,22)
	dimensions += Vector2.ONE*padding
	var a := (from-position).rotated(-rotation)/dimensions
	var b := (to-position).rotated(-rotation)/dimensions
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length()<1.0

## Only a monster at least half on screen may be damaged or targeted
## (for the Warden, its eye), so nothing dies before the player sees it.
## Is it in play? (sf97, Jim: "it feels frustrating that the monsters die so quickly even before
## appearing on the screen".) A monster counts only once it has come all the way in, ENTER_X
## clear of the right edge: until then shots fly past it, skills do not pick it, and nothing hurts
## it, so every monster is seen before it dies. (It was its centre left of x 1276, so shots and
## burning spread killed whole formations off screen.)
const ENTER_X := 1260.0
func on_screen() -> bool:
	if kind == "boss": return eye_position().x < 1276.0
	if kind == "power": return position.x < 1276.0
	return position.x + radius < ENTER_X

## The boss's weak point (the Warden's eye, the Bloatmaw's great horn, ...).
func eye_position() -> Vector2:
	if species == "mirror": return position+mirror.weak_point()
	if species == "golem": return position+golem.weak_point()
	if species == "snowman": return position+snowman.weak_point()
	if species == "leviathan": return position+leviathan.weak_point()
	if species == "phoenix": return position+phoenix.weak_point()
	if species == "colossus": return position+colossus.weak_point()
	if species == "mammoth": return position+mammoth.weak_point()
	if species == "mantis": return position+mantis.weak_point()
	if species == "crab": return position+crab.weak_point()
	if species == "cantor": return position+cantor.weak_point()
	if species == "kilnray": return position+kilnray.weak_point()
	if species == "strix": return position+strix.weak_point()
	if species == "djinn": return position+djinn.weak_point()
	if species == "harvester": return position+harvester.weak_point()
	if species == "chrysalis": return position+chrysalis.weak_point()
	if species == "veilwing": return position+veilwing.weak_point()
	if species == "orrery": return position+orrery.weak_point()
	if species == "bloat": return position+bloat.weak_point()
	return position+Vector2(0,4)*tentacles.body_size()

## Does a shot from `from` to `to` hit the boss's weak point?
func weak_hit(from: Vector2, to: Vector2) -> bool:
	if super_shielded(): return false
	if species == "warden" and lid >= 0.5: return false
	if species == "mirror": return mirror.weak_hit(from-position, to-position)
	if species == "golem": return golem.weak_hit(from-position, to-position)
	if species == "snowman": return snowman.weak_hit(from-position, to-position)
	if species == "leviathan": return leviathan.weak_hit(from-position, to-position)
	if species == "phoenix": return phoenix.weak_hit(from-position, to-position)
	if species == "colossus": return colossus.weak_hit(from-position, to-position)
	if species == "mammoth": return mammoth.weak_hit(from-position, to-position)
	if species == "mantis": return mantis.weak_hit(from-position, to-position)
	if species == "crab": return crab.weak_hit(from-position, to-position)
	if species == "cantor": return cantor.weak_hit(from-position, to-position)
	if species == "kilnray": return kilnray.weak_hit(from-position, to-position)
	if species == "strix": return strix.weak_hit(from-position, to-position)
	if species == "djinn": return djinn.weak_hit(from-position, to-position)
	if species == "harvester": return harvester.weak_hit(from-position, to-position)
	if species == "chrysalis": return chrysalis.weak_hit(from-position, to-position)
	if species == "veilwing": return veilwing.weak_hit(from-position, to-position)
	if species == "orrery": return orrery.weak_hit(from-position, to-position)
	if species == "bloat": return bloat.weak_hit(from-position, to-position)
	var eye := eye_position()
	return Geometry2D.get_closest_point_to_segment(eye, from, to).distance_to(eye) < eye_radius()

## Is the boss's weak point open to damage right now? (Homing shots only chase an open one.)
func weak_open() -> bool:
	if kind != "boss": return true
	if super_shielded(): return false
	match species:
		"warden": return lid < 0.5
		"chrysalis": return chrysalis.exposed()
		"veilwing": return veilwing.exposed()
		"mirror": return mirror.exposed()
		"golem": return not golem.armored()
		"snowman": return snowman.exposed()
		"leviathan": return leviathan.exposed_any() and leviathan.active()
		"phoenix": return phoenix.heart_open()
		"colossus": return colossus.core_open() or colossus.knees_open()
		"mammoth": return mammoth.core_open()
		"mantis": return mantis.core_open()
		"crab": return crab.core_open()
		"cantor": return cantor.core_open()
		"kilnray": return kilnray.core_open()
		"strix": return strix.core_open()
		"djinn": return djinn.core_open()
		"bloat": return not bloat.guarded()
		"orrery": return orrery.exposed()
	return true

## The 50% mark: no boss passes it before its first super attack (sf89; the only health floor).
func super_floor() -> int:
	return int(ceil(max_hp * 0.5))

## "SUPER ATTACK INCOMING": a super attack is about to start, or it is held at 50% until its first.
func super_pending() -> bool:
	return kind == "boss" and (super_warn > 0.0 or first_super_held())

## (sf104) It cannot be hurt for any of its super attacks: while one runs, through its 1 s
## SUPER ATTACK INCOMING warning, and (before its first) once held at 50%. (Until sf104 only the
## first was shielded during its warning, and only when its 50% hold set it off; Jim: "boss are
## only invulnerable on first super, the next ones they are not".)
func super_shielded() -> bool:
	return kind == "boss" and (super_active or super_warn > 0.0 or first_super_held())

## (sf89, Jim: a boss does its super attack at least once a fight) It reached 50% before its first
## one: its health stops there and it is shielded until that super attack has run.
func first_super_held() -> bool:
	return kind == "boss" and super_count == 0 and hp <= super_floor()

## The Warden's eye is open all fight; it shuts only through its red-eye frenzy (its super
## attack).
func eye_shut() -> bool:
	return species == "warden" and tentacles != null and tentacles.special_active

func eye_radius() -> float:
	if species == "mirror": return mirror.weak_radius()
	if species == "golem": return golem.weak_radius()
	if species == "snowman": return snowman.weak_radius()
	if species == "leviathan": return leviathan.weak_radius()
	if species == "phoenix": return phoenix.weak_radius()
	if species == "colossus": return colossus.weak_radius()
	if species == "mammoth": return mammoth.weak_radius()
	if species == "mantis": return mantis.weak_radius()
	if species == "crab": return crab.weak_radius()
	if species == "cantor": return cantor.weak_radius()
	if species == "kilnray": return kilnray.weak_radius()
	if species == "strix": return strix.weak_radius()
	if species == "djinn": return djinn.weak_radius()
	if species == "harvester": return harvester.weak_radius()
	if species == "chrysalis": return chrysalis.weak_radius()
	if species == "veilwing": return veilwing.weak_radius()
	if species == "orrery": return orrery.weak_radius()
	if species == "bloat": return bloat.weak_radius()
	return 30.0*tentacles.body_size()

## Has the boss finished its entrance? (Its final form bursts out then, in sector 5.)
func boss_arrived() -> bool:
	match species:
		"mirror": return mirror.active()
		"golem": return golem.active()
		"snowman": return snowman.active()
		"leviathan": return leviathan.active()
		"phoenix": return phoenix.active()
		"colossus": return colossus.active()
		"mammoth": return mammoth.active()
		"mantis": return mantis.active()
		"crab": return crab.active()
		"cantor": return cantor.active()
		"kilnray": return kilnray.active()
		"strix": return strix.active()
		"djinn": return djinn.active()
		"chrysalis": return chrysalis.active()
		"veilwing": return veilwing.phase != "enter"
		"harvester": return harvester.phase != "enter"
		"orrery": return orrery.active()
	return is_equal_approx(position.x, resting_x())

## Spike glow during the spine-nova tell, 0..1.
func nova_glow() -> float:
	return clampf(1.0 - nova_tell / 1.1, 0.0, 1.0) if nova_tell > 0.0 else 0.0

func resting_x() -> float:
	if species == "harvester": return 1080.0
	if species == "orrery": return 1025.0
	if species == "mirror": return 1060.0
	if species == "golem": return 1030.0
	if species == "snowman": return 1070.0
	if species == "mantis": return 990.0
	if species == "crab": return 1000.0
	if species == "cantor": return 1000.0
	if species == "kilnray": return 970.0
	if species == "strix": return 1040.0
	if species == "djinn": return 990.0
	if species == "leviathan" or species == "phoenix" or species == "colossus" or species == "mammoth": return 640.0
	if species == "chrysalis" or species == "veilwing": return 1085.0
	# The whole fish, tail included, rests on screen.
	if species == "bloat": return 1255.0-271.0*bloat.size()
	return maxf(1120,1290-194*tentacles.body_size())

## Where the angler's glowing lure is; touching it bites.
func lure_position() -> Vector2:
	return position+World2Art.lure_offset().rotated(rotation)

## Front of the angler's jaws; a lunging, open mouth bites anything here.
func mouth_position() -> Vector2:
	return position+World2Art.mouth_offset().rotated(rotation)

func _ready() -> void:
	if kind == "boss" and species == "warden":
		shell = BossArt.make_shell(tentacles.body_size())
		add_child(shell)
		# Wet details sit above the shell sprite.
		overlay = Node2D.new()
		overlay.draw.connect(draw_front)
		add_child(overlay)
	scout_row = SCOUT_KINDS.find(kind)
	if scout_row >= 0:
		scout_phase = fposmod(position.y * 0.023 + position.x * 0.007, 1.0)
	if kind == "jelly":
		motion = JellyArt.new()

## Drawn above the Warden's shell: its wet details and the final-form burst.
func draw_front() -> void:
	BossArt.draw_overlay(overlay, shell, age, wince)
	Evolution.burst(overlay, eye_position() - position, 260.0 * tentacles.body_size(), FINAL_COLORS[0], evolve_age)

func animate() -> void:
	if motion != null: motion.update(age)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	draw_body()
	FrameStats.draw_us += Time.get_ticks_usec() - t0
	FrameStats.section("boss" if kind == "boss" else "monsters", t0)

func draw_body() -> void:
	if scout_row >= 0:
		var warning := windup > 0.0 or (spit >= 0.0 and spit < 0.40)
		var phase := age * float(SCOUT_CYCLES[scout_row]) + scout_phase
		var frame := posmod(floori(phase * SCOUT_FRAMES), SCOUT_FRAMES)
		if warning: frame += SCOUT_FRAMES
		var region := Rect2(Vector2(frame, scout_row) * SCOUT_CELL, SCOUT_CELL)
		var tint := Color(1.7, 1.7, 1.7) if flash > 0 else Color.WHITE
		draw_texture_rect_region(SCOUT_SHEET, Rect2(-SCOUT_CELL * 0.5, SCOUT_CELL), region, tint)
		return
	var color := Color("9fc8be")
	if flash > 0:
		color = Color.WHITE
	match kind:
		"prism":
			MirrorArt.prism(self)
		"relay":
			MirrorArt.relay(self)
		"nautilus":
			TrenchArt.nautilus(self)
		"isopod":
			TrenchArt.isopod(self)
		"kite":
			EmberArt.kite(self)
		"drake":
			EmberArt.drake(self)
		"flak":
			FrontArt.flak(self)
		"strider":
			FrontArt.strider(self)
		"hailcloud":
			SteppeArt.hailcloud(self)
		"boar":
			SteppeArt.boar(self)
		"puffbloom":
			GardenArt.puffbloom(self)
		"pitcher":
			GardenArt.pitcher(self)
		"chimebell":
			FenArt.bell(self)
		"geodesnail":
			FenArt.snail(self)
		"teslabuoy":
			YardArt.buoy(self)
		"magcrawler":
			YardArt.crawler(self)
		"pinewisp":
			RimeArt.wisp(self)
		"rimetortoise":
			RimeArt.tortoise(self)
		"lampwisp":
			PyreArt.lamp(self)
		"kilnbeast":
			PyreArt.kiln(self)
		"seamine":
			ShoalsArt.mine(self)
		"cannoncrab":
			ShoalsArt.crab(self)
		"wisp":
			FrostArt.wisp(self)
		"sentinel":
			FrostArt.sentinel(self)
		"slag":
			CragArt.slag(self)
		"totem":
			CragArt.totem(self)
		"weaver":
			SilkArt.weaver(self)
		"sporepod":
			SilkArt.sporepod(self)
		"saw":
			FoundryArt.saw(self)
		"bristleback":
			gunner.draw(self)
		"turret":
			FoundryArt.turret(self)
		"ray":
			MoonArt.ray(self)
		"geode":
			MoonArt.geode(self)
		"jelly":
			JellyArt.draw_jelly(self, motion, age, flash, velocity)
		"sentry":
			draw_texture_rect(SENTRY, Rect2(-50, -34, 100, 68), false, Color.WHITE if flash > 0 else Color("789c99"))
			if eye_look != Vector2.ZERO and cooldown <= 0.65:
				var tip := eye_look * 32.0
				var charge := 1.0 - clampf(cooldown / 0.65, 0.0, 1.0)
				draw_circle(tip, 2.0 + charge * 3.0, Color(1.0, 0.66, 0.28, 0.6))
				draw_line(tip, tip + eye_look * (5.0 + 7.0 * charge), Color("ffe6a9"), 2.0)
		"power":
			CombatArt.pickup(self,power_type,age)
		"boss":
			if species == "mirror":
				MirrorRig.draw(self, mirror, flash)
			elif species == "golem":
				GolemRig.draw(self, golem, flash)
			elif species == "snowman":
				SnowmanRig.draw(self, snowman, flash)
			elif species == "leviathan":
				LeviathanRig.draw(self, leviathan, flash)
			elif species == "phoenix":
				PhoenixRig.draw(self, phoenix, flash)
			elif species == "colossus":
				ColossusRig.draw(self, colossus, flash)
			elif species == "mammoth":
				MammothRig.draw(self, mammoth, flash)
			elif species == "mantis":
				MantisRig.draw(self, mantis, flash)
			elif species == "crab":
				crab.paint(self)
			elif species == "cantor":
				CantorRig.draw(self, cantor, flash)
			elif species == "kilnray":
				kilnray.paint(self, flash)
			elif species == "strix":
				StrixRig.draw(self, strix, flash)
			elif species == "djinn":
				DjinnRig.draw(self, djinn, flash)
			elif species == "chrysalis":
				ChrysalisRig.draw(self, chrysalis, flash)
			elif species == "veilwing":
				VeilwingRig.draw(self, veilwing, flash)
			elif species == "harvester":
				HarvesterRig.draw(self, harvester, flash)
			elif species == "orrery":
				OrreryRig.draw(self, orrery, flash)
			elif species == "bloat":
				BloatRig.draw(self, bloat, flash)
			else:
				BossArt.draw_boss(self, age, hp, cooldown, flash, tentacles)
				overlay.queue_redraw()
			if species != "warden" and species != "veilwing":
				Evolution.burst(self, eye_position() - position, 260.0, FINAL_COLORS[["warden", "bloat", "orrery", "harvester", "chrysalis", "mirror", "golem", "snowman", "leviathan", "phoenix", "colossus", "mammoth", "mantis", "crab", "cantor", "kilnray", "strix", "djinn"].find(species)], evolve_age)
		"urchin":
			World2Art.urchin(self, age, flash)
		"angler":
			World2Art.angler(self, age, flash, gape, enraged)
