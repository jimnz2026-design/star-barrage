extends Node2D
## Continuous scenery. World 1: the cavern with drifting dust. World 2: one ocean backdrop
## per sector with rising bubbles. World 3: the Hollow Moon. World 4: the Foundry ruins with embers. World 5: the Silk Deep cocoon cave.
## World 6: the Mirror Reach (floating mirror shards). World 7: the Molten Crag (embers).
## World 8: the Frozen Waste (snow falling under the aurora). World 9: the Abyssal Trench (marine snow).
## World 10: the Ember Sky (embers and ash drifting on the wind). World 11: the Iron Front (ash and
## sparks blowing across a battlefield). World 12: the White Steppe (a blizzard blowing across a
## polar dusk). World 13: the Thorn Garden (petals and pollen drifting down through the light, sf105).
## The Boss Tower (sf71) fights in one fixed arena instead: a colosseum ring under a sky whose
## weather belongs to the boss (see WEATHER).
const FrameStats = preload("res://scripts/frame_stats.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const Quality = preload("res://scripts/quality.gd")
# World 2 has different scenery in each sector. Keep only the active backdrop resident.
const REGION_SCENERY := {
	1: "res://assets/cavern-pixel.png",
	3: "res://assets/hollow-moon.png",
	4: "res://assets/foundry.png",
	5: "res://assets/silk-deep.png",
	6: "res://assets/mirror-reach.png",
	7: "res://assets/molten-crag.png",
	8: "res://assets/frozen-waste.png",
	9: "res://assets/abyssal-trench.png",
	10: "res://assets/ember-sky.png",
	11: "res://assets/iron-front.png",
	12: "res://assets/white-steppe.png",
	13: "res://assets/thorn-garden.png",
	14: "res://assets/wreck-shoals.png",
	15: "res://assets/singing-fen.png",
	16: "res://assets/glassworks.webp",
	17: "res://assets/rime-forest.png",
	18: "res://assets/glass-sea.png",
}
const ARENA_PATH := "res://assets/boss-arena.png"
var scenery: Texture2D
var scenery_change_queued := false
var world := 1:
	set(value):
		if world == value: return
		world = value
		schedule_scenery_change()
var stage := 1:
	set(value):
		if stage == value: return
		stage = value
		if world == 2: schedule_scenery_change()
var distance := 0.0
## The Boss Tower's colosseum (it does not scroll).
var arena := false:
	set(value):
		if arena == value: return
		arena = value
		schedule_scenery_change()
var stars: Array[Vector3] = []
var all_stars: Array[Vector3] = []
## The drifting particles (dust, bubbles, embers, snow) are batched into one draw.
var fm := FlatMesh.new()

func _ready() -> void:
	load_scenery()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 1701
	for i in range(70):
		all_stars.append(Vector3(rng.randf_range(0, 1380), rng.randf_range(140, 590), rng.randi_range(1, 3)))
	apply_quality()

## LOW graphics quality: half the drifting particles.
func apply_quality() -> void:
	stars = all_stars.slice(0, Quality.particles(all_stars.size()))

# A launch or resume can set the world, arena and sector together in one frame.
func schedule_scenery_change() -> void:
	if not is_node_ready() or scenery_change_queued: return
	scenery_change_queued = true
	load_scenery.call_deferred()

func load_scenery() -> void:
	scenery_change_queued = false
	var path: String = REGION_SCENERY.get(world, REGION_SCENERY[1])
	if arena:
		path = ARENA_PATH
	elif world == 2:
		path = "res://assets/w2-sector-%d.png" % clampi(stage, 1, 5)
	if scenery == null or scenery.resource_path != path:
		scenery = load(path) as Texture2D
	queue_redraw()

func draw_layer(scroll: float, target: Rect2, source: Rect2, tint: Color) -> void:
	# Mirrored tiles meet at identical edge pixels, avoiding hard seams.
	var tile := int(floor(scroll / target.size.x))
	var shift := fposmod(scroll, target.size.x)
	for i in range(2):
		var x := i * target.size.x - shift
		if (tile + i) % 2 == 1:
			draw_set_transform(Vector2(x + target.size.x, 0), 0, Vector2(-1, 1))
		else:
			draw_set_transform(Vector2(x, 0))
		draw_texture_rect_region(scenery, Rect2(0, target.position.y, target.size.x, target.size.y), source, tint)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	draw_scene()
	fm.flush(self)
	FrameStats.draw_us += Time.get_ticks_usec() - t0
	FrameStats.section("background", t0)

func draw_scene() -> void:
	if arena:
		draw_arena()
		return
	if world == 6:
		# The Mirror Reach: glints drift past and flash as they turn.
		# Kept dim so the chrome monsters stand out against it.
		var dim := 0.8 - (stage - 1) * 0.03
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(dim, dim, dim + 0.03))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.25, 1380) - 50
			var y := s.y
			var flash := pow(0.5 + 0.5*sin(distance*0.02 + s.x), 12.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(0.6, 0.75, 0.9, 0.06 + 0.05*s.z + 0.25*flash))
		return
	if world == 18:
		# (sf130) The Glass Sea: embers rise off the molten glass; the dusk deepens a little each
		# sector. (Dimmed so the red marks, the orbs and the fire stand out.)
		var dusk := (stage - 1) * 0.03
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(0.6-dusk, 0.56-dusk, 0.56-dusk))
		for s in stars:
			var x := fposmod(s.x - distance*(0.12 + s.z*0.05) + sin(distance*0.012 + s.y)*10.0, 1380) - 50
			var y := 640.0 - fposmod(s.y*1.2 + distance*(0.04 + s.z*0.02), 540.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (2.0 if s.z > 2.0 else 1.0)), Color(1.0, 0.6, 0.25, 0.12 + 0.06*s.z))
		return
	if world == 17:
		# (sf129) The Rime Forest: snow drifts down through the pines under the moon; the night
		# deepens a little each sector. (Dimmed so the red marks, the walls' shadows and the
		# frost light stand out.)
		var deep := (stage - 1) * 0.03
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(0.66-deep, 0.7-deep, 0.78-deep*0.5))
		for s in stars:
			var x := fposmod(s.x - distance*(0.1 + s.z*0.06) + sin(distance*0.01 + s.y)*12.0, 1380) - 50
			var y := 79.0 + fposmod(s.y*1.3 + distance*(0.05 + s.z*0.03), 584.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (2.0 if s.z > 2.0 else 1.0)), Color(0.9, 0.95, 1.0, 0.14 + 0.06*s.z))
		return
	if world == 16:
		# Cinders drift from the furnaces as the ship descends through the works.
		var night := (stage - 1) * 0.03
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,0,1440,660),Color(.86-night,.89-night,.93-night))
		for s in stars:
			var x := fposmod(s.x - distance*(0.12 + s.z*0.06), 1380) - 50
			var y := 600.0 - fposmod(s.y*1.2 + distance*(0.03 + s.z*0.015), 460.0)
			var tw := 0.5 + 0.5 * sin(distance*0.07 + s.x)
			if int(s.x) % 4 == 0: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(2.0, 2.0)), Color(1.0, 0.7, 0.35, (0.12 + 0.05*s.z) * (0.4 + tw)))
			else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(1.0, 1.0)), Color(0.75, 0.95, 0.9, 0.08 + 0.04*s.z))
		return
	if world == 15:
		# (sf120) The Singing Fen: glints of light drift over the marsh and rise like notes; the
		# dusk deepens each sector. (Dimmed so the pink sound, lilac notes and amethyst stand out.)
		var dusk := (stage - 1) * 0.04
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(0.6-dusk*0.7, 0.58-dusk*0.8, 0.66-dusk*0.5))
		for s in stars:
			var x := fposmod(s.x - distance*(0.12 + s.z*0.06), 1380) - 50
			var y := 560.0 - fposmod(s.y*1.1 + distance*(0.02 + s.z*0.012), 420.0)
			var tw := 0.5 + 0.5 * sin(distance*0.05 + s.x)
			if int(s.x) % 3 == 0: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (1.0 + s.z * 0.4)), Color(1.0, 0.85, 1.0, (0.1 + 0.05*s.z) * (0.5 + tw)))
			else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(1.0, 1.0)), Color(0.85, 0.9, 1.0, 0.1 + 0.04*s.z))
		return
	if world == 14:
		# (sf118) The Wreck Shoals: bubbles rise and specks drift through the sunlit water; the
		# water goes a little deeper and greener each sector. (Dimmed so the orange shrimp, rusty
		# mines and iron shot stand out.)
		var deep := (stage - 1) * 0.035
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(0.66-deep*0.8, 0.72-deep*0.5, 0.74-deep*0.3))
		for s in stars:
			var x := fposmod(s.x - distance*(0.1 + s.z*0.08) + sin(distance*0.008 + s.x)*10.0, 1380) - 50
			var y := 600.0 - fposmod(s.y*1.3 + distance*(0.03 + s.z*0.02), 520.0)
			if int(s.x) % 3 == 0: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (1.0 + s.z * 0.5)), Color(0.75, 1.0, 1.0, 0.12 + 0.05*s.z))
			else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(1.0, 1.0)), Color(0.85, 1.0, 0.95, 0.1 + 0.04*s.z))
		return
	if world == 13:
		# The Thorn Garden: petals and specks of pollen drift down through the honeyed light; the
		# light goes warmer and lower each sector. (Dimmed so the pink petals and blades of its
		# monsters stand out.)
		var dusk := (stage - 1) * 0.03
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(0.7-dusk*0.4, 0.66-dusk*1.2, 0.68-dusk*1.4))
		for s in stars:
			var x := fposmod(s.x - distance*(0.12 + s.z*0.1) + sin(distance*0.01 + s.x)*18.0, 1380) - 50
			var y := 100.0 + fposmod(s.y*1.3 + distance*(0.02 + s.z*0.012), 540.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(2.0 + s.z, 1.0 + float(s.z > 1.5))), Color(1.0, 0.85, 0.92, 0.1 + 0.05*s.z))
		return
	if world == 12:
		# The White Steppe: a blizzard blows across the polar dusk, harder and the light colder
		# each sector.
		var dusk := (stage - 1) * 0.035
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0-dusk*1.3, 1.0-dusk, 1.0-dusk*0.4))
		var gust := 1.0 + 0.12 * (stage - 1)
		for s in stars:
			var x := fposmod(s.x - distance*(0.4 + s.z*0.3)*gust, 1380) - 50
			var y := 100.0 + fposmod(s.y*1.3 + distance*(0.03 + s.z*0.02) + sin(distance*0.02 + s.x)*6.0, 520.0)
			var a := 0.25 + 0.12*s.z + 0.04*(stage - 1)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(2.0 + s.z*3.0*gust, 1.0 + (1.0 if s.z > 1.5 else 0.0))), Color(0.95, 0.97, 1.0, a))
		return
	if world == 11:
		# The Iron Front: ash and sparks blow across the battlefield; the smoke thickens each
		# sector.
		var smog := (stage - 1) * 0.04
		draw_layer(distance*0.12,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0-smog, 1.0-smog*1.2, 1.0-smog*1.3))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.35 - distance*0.1, 1380) - 50
			var y := 110.0 + fposmod(s.y*1.3 + distance*(0.01 + s.z*0.015) + sin(distance*0.01 + s.x)*8.0, 480.0)
			if int(s.x) % 3 == 0:
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(1.0, 0.6, 0.25, 0.3+0.1*s.z))
			else:
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s.z + 1.0, 1.0)), Color(0.35, 0.32, 0.32, 0.4))
		return
	if world == 10:
		# The Ember Sky: embers and flakes of ash ride the wind past; the sky burns hotter and
		# darker each sector.
		var burn := (stage - 1) * 0.04
		draw_layer(distance*0.1,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0-burn*0.6, 1.0-burn*1.4, 1.0-burn*1.2))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.3 + sin(distance*0.006 + s.x)*14.0, 1380) - 50
			var y := 640.0 - fposmod(s.y*1.4 + distance*(0.03 + s.z*0.04), 540.0)
			if int(s.x) % 4 == 0:
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s.z + 1.0, 1.0)), Color(0.25, 0.18, 0.2, 0.35))
			else:
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(1.0, 0.6+0.1*s.z, 0.25, 0.25+0.12*s.z))
		return
	if world == 9:
		# The Abyssal Trench: marine snow sinks slowly through the dark; deeper and darker each
		# sector.
		var deep := (stage - 1) * 0.045
		draw_layer(distance*0.1,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0-deep*1.4, 1.0-deep, 1.0-deep*0.6))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.12 + sin(distance*0.004 + s.x)*16.0, 1380) - 50
			var y := 90.0 + fposmod(s.y*1.3 + distance*(0.02 + s.z*0.02), 560.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*(s.z*0.7 + 0.5)), Color(0.75, 0.9, 0.9, 0.12 + 0.08*s.z))
		return
	if world == 8:
		# The Frozen Waste: snow drifts down on the wind, thicker and the night colder each sector.
		var cold := (stage - 1) * 0.03
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0-cold*1.2, 1.0-cold*0.6, 1.0))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.22 - distance*0.08 + sin(distance*0.01 + s.x)*10.0, 1380) - 50
			var y := 90.0 + fposmod(s.y*1.4 + distance*(0.06 + s.z*0.05), 560.0)
			var a := 0.25 + 0.15*s.z + 0.04*(stage - 1)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*(s.z + 0.5)), Color(0.92, 0.97, 1.0, a))
		return
	if world == 7:
		# The Molten Crag: embers rise and flicker; the sky reddens each sector.
		var heat := (stage - 1) * 0.035
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(1.0, 1.0-heat, 1.0-heat*1.2))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.2 + sin(distance*0.005+s.x)*12.0, 1380) - 50
			var y := 640.0 - fposmod(s.y*1.5 + distance*s.z*0.15, 540.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(1.0, 0.5+0.12*s.z, 0.2, 0.2+0.1*s.z))
		return
	if world == 5:
		# The Silk Deep: a dark cave strung with orb webs and wrapped cocoons, glowing fungus on the
		# floor; silk threads and spores drift down.
		var dim := 1.0 - (stage - 1) * 0.035
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(0,24,1672,860),Color(dim, dim, dim + 0.02))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.18 + sin(distance*0.006+s.x)*14.0, 1380) - 50
			var y := 110.0 + fposmod(s.y*1.3 + distance*s.z*0.05, 520.0)
			if int(s.x) % 3 == 0:
				fm.draw_line(Vector2(x, y), Vector2(x + 6, y + 10), Color(0.8, 0.86, 0.9, 0.12 + 0.05*s.z), 1.0)
			else:
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(0.47, 0.93, 0.93, 0.1 + 0.08*s.z))
		return
	if world == 4:
		# The Foundry: industrial ruins under a pale moon, darker and redder each sector,
		# with embers drifting up from the furnaces and warning lights blinking on the spires.
		var heat := (stage - 1) * 0.04
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(Vector2.ZERO,scenery.get_size()),Color(1.0, 1.0-heat*0.8, 1.0-heat))
		for s in stars:
			var x := fposmod(s.x - distance*s.z*0.2 + sin(distance*0.004+s.x)*10.0, 1380) - 50
			var y := 640.0 - fposmod(s.y*1.7 + distance*s.z*0.12, 520.0)
			fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE*s.z), Color(1.0, 0.55+0.1*s.z, 0.3, 0.18+0.08*s.z+heat))
		for i in range(6):
			var x := fposmod(160.0 + i*233.0 - distance*0.13*0.766, 1280.0)
			var on := fposmod(distance*0.02 + i*0.37, 1.0) < 0.5
			if on: fm.draw_rect(Rect2(Vector2(x, 220 + (i*53)%110), Vector2(3, 3)), Color(1.0, 0.3, 0.25, 0.7))
		return
	if world == 3:
		draw_layer(distance*0.13,Rect2(0,79,1280,584),Rect2(Vector2.ZERO,scenery.get_size()),Color(1.0-stage*0.025,1,1))
		for s in stars:
			var p := Vector2(fposmod(s.x-distance*s.z*0.32,1380)-50,s.y)
			fm.draw_rect(Rect2(p.round(),Vector2.ONE*(s.z+1)),Color(0.35,0.65,0.66,0.45))
		return
	if world == 2:
		draw_layer(distance * 0.16, Rect2(0, 79, 1280, 584), Rect2(Vector2.ZERO, scenery.get_size()), Color.WHITE)
		for s in stars:
			# Bubbles rise and sway; deeper ones are fainter. (sf93: 6-sided rings, not 8: drawn as
			# rings they cost the most of any world's backdrop.)
			var x := fposmod(s.x - distance * s.z * 0.12 + sin(distance*0.01+s.x)*6.0, 1380) - 50
			var y := fposmod(s.y - distance * s.z * 0.18, 520) + 110
			fm.draw_arc(Vector2(x, y).round(), 1.5+s.z*0.8, 0, TAU, 6, Color(0.75, 0.95, 0.95, 0.12+s.z*0.08), 1.0)
		return
	var full := Rect2(Vector2.ZERO, scenery.get_size())
	draw_layer(distance * 0.16, Rect2(0, 79, 1280, 584), full, Color.WHITE)
	for s in stars:
		var x := fposmod(s.x - distance * s.z * 0.22, 1380) - 50
		fm.draw_rect(Rect2(Vector2(x, s.y).round(), Vector2(2, 2)), Color(0.67, 0.95, 0.84, 0.12 + s.z * 0.1))

## --- the Boss Tower's arena ------------------------------------------------------------------------
## Each boss brings its weather to the ring: the sky (top and horizon), the light on the stone,
## a haze over the sand, and what falls or blows through it.
const WEATHER := {
	1: {"top": Color("1a130c"), "low": Color("6b4620"), "light": Color(0.78, 0.68, 0.54), "haze": Color(0.55, 0.38, 0.16, 0.18), "fx": "spores"},
	2: {"top": Color("0c141c"), "low": Color("34485a"), "light": Color(0.56, 0.64, 0.72), "haze": Color(0.3, 0.4, 0.5, 0.22), "fx": "rain"},
	3: {"top": Color("04050d"), "low": Color("1a2040"), "light": Color(0.5, 0.56, 0.78), "haze": Color(0.2, 0.25, 0.5, 0.1), "fx": "stars"},
	4: {"top": Color("13110d"), "low": Color("48402c"), "light": Color(0.66, 0.62, 0.5), "haze": Color(0.35, 0.32, 0.22, 0.3), "fx": "smog"},
	5: {"top": Color("0c0913"), "low": Color("382b46"), "light": Color(0.58, 0.54, 0.7), "haze": Color(0.45, 0.36, 0.6, 0.26), "fx": "silk"},
	6: {"top": Color("060f18"), "low": Color("214256"), "light": Color(0.56, 0.68, 0.78), "haze": Color(0.3, 0.55, 0.65, 0.12), "fx": "prism"},
	7: {"top": Color("190705"), "low": Color("7a2410"), "light": Color(0.86, 0.56, 0.44), "haze": Color(0.6, 0.2, 0.08, 0.2), "fx": "embers"},
	8: {"top": Color("050c17"), "low": Color("243e58"), "light": Color(0.6, 0.7, 0.86), "haze": Color(0.5, 0.6, 0.75, 0.14), "fx": "snow"},
	9: {"top": Color("04070a"), "low": Color("1b2930"), "light": Color(0.46, 0.53, 0.58), "haze": Color(0.2, 0.28, 0.32, 0.25), "fx": "storm"},
	10: {"top": Color("260a07"), "low": Color("c45a26"), "light": Color(0.95, 0.66, 0.5), "haze": Color(0.8, 0.35, 0.12, 0.16), "fx": "ash"},
	11: {"top": Color("1a120a"), "low": Color("80582c"), "light": Color(0.8, 0.64, 0.46), "haze": Color(0.62, 0.44, 0.22, 0.34), "fx": "sand"},
	12: {"top": Color("343e4a"), "low": Color("9aa6b4"), "light": Color(0.74, 0.8, 0.9), "haze": Color(0.85, 0.9, 0.95, 0.3), "fx": "blizzard"},
	13: {"top": Color("2a1608"), "low": Color("b86a3a"), "light": Color(0.9, 0.74, 0.66), "haze": Color(0.95, 0.65, 0.75, 0.16), "fx": "petals"},
	14: {"top": Color("06202a"), "low": Color("2a7a86"), "light": Color(0.6, 0.82, 0.84), "haze": Color(0.3, 0.7, 0.75, 0.2), "fx": "bubbles"},
	15: {"top": Color("140c2a"), "low": Color("a0608c"), "light": Color(0.78, 0.7, 0.86), "haze": Color(0.85, 0.6, 0.85, 0.16), "fx": "prism"},
	16: {"top": Color("060a14"), "low": Color("24484e"), "light": Color(0.62, 0.72, 0.74), "haze": Color(0.3, 0.6, 0.55, 0.16), "fx": "aurora"},
	17: {"top": Color("060a1e"), "low": Color("46608c"), "light": Color(0.66, 0.74, 0.9), "haze": Color(0.6, 0.72, 0.9, 0.16), "fx": "snow"},
	18: {"top": Color("1a0810"), "low": Color("a0401c"), "light": Color(0.9, 0.66, 0.54), "haze": Color(0.8, 0.35, 0.12, 0.16), "fx": "embers"},
}
## Where the arena art's features are (its pixels, from y = 79).
const ARENA_TOP := 79.0
const ARENA_BRAZIERS := [110.0, 430.0, 850.0, 1170.0]
const ARENA_PODIUM := 404.0
const ARENA_FLOOR := 446.0

## A lightning flash (0..1) for the storm: a few quick flickers every several seconds.
func lightning() -> float:
	var t := distance / 95.0
	var cycle := fposmod(t, 7.3)
	if cycle > 0.5: return 0.0
	return maxf(0.0, 1.0 - cycle * 4.0) * (1.0 if fposmod(cycle, 0.16) < 0.09 else 0.45)

func gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]), PackedColorArray([top, top, bottom, bottom]))

func draw_arena() -> void:
	var w: Dictionary = WEATHER.get(world, WEATHER[1])
	var fx: String = w.fx
	var t := distance / 95.0
	var flash := lightning() if fx == "storm" else 0.0
	# The sky.
	var low: Color = w.low
	gradient(Rect2(0, ARENA_TOP, 1280, 330), w.top, low.lerp(Color.WHITE, flash * 0.5))
	match fx:
		"stars", "prism", "snow", "aurora":
			for s in stars:
				var twinkle := 0.5 + 0.5 * sin(t * (1.5 + s.z) + s.x)
				fm.draw_rect(Rect2(Vector2(fposmod(s.x * 0.93, 1280), ARENA_TOP + fposmod(s.y * 0.6, 260)).round(), Vector2.ONE * (1 + int(s.z > 2.5))), Color(0.8, 0.85, 1.0, 0.25 + 0.4 * twinkle))
	if fx == "stars":
		# A pale moon, and now and then a falling star.
		draw_circle(Vector2(330, ARENA_TOP + 70), 34, Color(0.78, 0.8, 0.9, 0.9))
		draw_circle(Vector2(342, ARENA_TOP + 62), 30, Color(w.top.r, w.top.g, w.top.b, 0.5))
		var m := fposmod(t, 5.0)
		if m < 0.8:
			var a := Vector2(300 + 500 * m, ARENA_TOP + 30 + 60 * m)
			fm.draw_line(a, a - Vector2(60, 12), Color(0.9, 0.95, 1.0, 0.6 * (1.0 - m / 0.8)), 2.0)
	elif fx == "snow" or fx == "aurora":
		# An aurora ripples over the ring.
		for band in range(3):
			var pts := PackedVector2Array()
			for i in range(33):
				var x := i * 40.0
				pts.append(Vector2(x, ARENA_TOP + 60 + band * 18 + sin(x * 0.006 + t * 0.4 + band) * 22))
			draw_polyline(pts, Color(0.35, 0.95, 0.7, 0.14 - band * 0.03), 14.0 - band * 3)
	elif fx == "ash":
		# A burning sun low over the far rim.
		draw_circle(Vector2(420, ARENA_TOP + 200), 90, Color(1.0, 0.5, 0.2, 0.18))
		draw_circle(Vector2(420, ARENA_TOP + 200), 56, Color(1.0, 0.72, 0.36, 0.85))
	elif fx == "prism":
		# Glints turn and flash in the sky.
		for s in stars:
			if int(s.x) % 5 != 0: continue
			var f := pow(0.5 + 0.5 * sin(t * 1.3 + s.x), 16.0)
			if f > 0.05: fm.draw_rect(Rect2(Vector2(fposmod(s.x * 1.7, 1280), ARENA_TOP + fposmod(s.y, 240)).round(), Vector2(2, 2)), Color(0.7, 1.0, 1.0, f))
	# The colosseum, lit by the weather (and the lightning).
	var light: Color = w.light
	draw_texture(scenery, Vector2(0, ARENA_TOP), light.lerp(Color(0.9, 0.95, 1.0), flash * 0.6))
	# Braziers burn on the podium (low and guttering in the rain).
	var wet := fx in ["rain", "storm", "blizzard", "snow"]
	for i in range(ARENA_BRAZIERS.size()):
		var bx: float = ARENA_BRAZIERS[i]
		var base := Vector2(bx, ARENA_TOP + ARENA_PODIUM - 23)
		var flick := 0.8 + 0.2 * sin(t * 11.0 + i * 1.7) * sin(t * 7.3 + i)
		var size := (5.0 if wet else 8.0) * flick
		draw_circle(base + Vector2(0, -4), size * 3.2, Color(1.0, 0.55, 0.2, 0.08))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-size * 0.8, 0), base + Vector2(size * 0.8, 0), base + Vector2(sin(t * 9.0 + i) * 2.0, -size * 2.0)]), Color(1.0, 0.62, 0.22, 0.85))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-size * 0.4, 0), base + Vector2(size * 0.4, 0), base + Vector2(0, -size * 1.1)]), Color(1.0, 0.9, 0.55, 0.9))
	# The haze over the sand.
	var haze: Color = w.haze
	gradient(Rect2(0, ARENA_TOP + ARENA_PODIUM - 120, 1280, 120), Color(haze, 0.0), haze)
	gradient(Rect2(0, ARENA_TOP + ARENA_PODIUM, 1280, 584 - ARENA_PODIUM), haze, Color(haze, haze.a * 0.4))
	# The weather itself, in front of the stands.
	for s in stars:
		match fx:
			"rain", "storm":
				var slant := 0.35 if fx == "rain" else 0.6
				var speed := 900.0 if fx == "rain" else 1150.0
				for k in range(2):
					var y := ARENA_TOP + fposmod(s.y * 2.1 + k * 290.0 + t * speed * (0.8 + s.z * 0.1), 590.0)
					var x := fposmod(s.x + k * 640.0 - (y - ARENA_TOP) * slant, 1380.0) - 50
					var streak := 14.0 + s.z * 5.0
					fm.draw_line(Vector2(x, y), Vector2(x - streak * slant, y + streak), Color(0.7, 0.8, 0.9, 0.18 + 0.06 * s.z), 1.0)
				# Splashes on the sand.
				var sp := fposmod(t * 2.0 + s.x * 0.01, 1.0)
				if sp < 0.25:
					var p := Vector2(fposmod(s.x * 3.1, 1280), ARENA_TOP + ARENA_FLOOR + 10 + fposmod(s.y, 120))
					fm.draw_rect(Rect2(p + Vector2(-3, -1) * sp * 8, Vector2(2, 1)), Color(0.75, 0.85, 0.95, 0.3))
					fm.draw_rect(Rect2(p + Vector2(3, -1) * sp * 8, Vector2(2, 1)), Color(0.75, 0.85, 0.95, 0.3))
			"snow":
				var x := fposmod(s.x - t * (14.0 + s.z * 8.0) + sin(t * 0.8 + s.x) * 14.0, 1380) - 50
				var y := ARENA_TOP + fposmod(s.y * 1.4 + t * (30.0 + s.z * 16.0), 580.0)
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (s.z + 0.5)), Color(0.92, 0.97, 1.0, 0.3 + 0.15 * s.z))
			"blizzard":
				for k in range(2):
					var x := fposmod(s.x + k * 690.0 - t * (380.0 + s.z * 120.0), 1380) - 50
					var y := ARENA_TOP + fposmod(s.y * 1.3 + k * 250.0 + t * 40.0 + sin(t + s.x) * 10.0, 580.0)
					fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(3.0 + s.z * 4.0, 1.0 + float(s.z > 1.5))), Color(0.95, 0.97, 1.0, 0.3 + 0.12 * s.z))
			"sand":
				for k in range(2):
					var x := fposmod(s.x + k * 690.0 - t * (300.0 + s.z * 90.0), 1380) - 50
					var y := ARENA_TOP + 140 + fposmod(s.y * 1.2 + k * 200.0 + sin(t * 0.7 + s.x) * 16.0, 440.0)
					fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(4.0 + s.z * 5.0, 1.0)), Color(0.78, 0.6, 0.36, 0.22 + 0.08 * s.z))
			"embers", "ash":
				var x := fposmod(s.x - t * (20.0 + s.z * 14.0) + sin(t * 0.6 + s.x) * 14.0, 1380) - 50
				var y := ARENA_TOP + 584 - fposmod(s.y * 1.5 + t * (26.0 + s.z * 18.0), 560.0)
				if fx == "ash" and int(s.x) % 3 == 0:
					fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s.z + 1.0, 1.0)), Color(0.25, 0.18, 0.2, 0.4))
				else:
					fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * s.z), Color(1.0, 0.5 + 0.12 * s.z, 0.2, 0.3 + 0.12 * s.z))
			"smog":
				var x := fposmod(s.x - t * (10.0 + s.z * 6.0), 1380) - 50
				var y := ARENA_TOP + fposmod(s.y * 1.3 + t * (12.0 + s.z * 6.0), 580.0)
				if int(s.x) % 4 == 0: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * s.z), Color(1.0, 0.55, 0.3, 0.3))
				else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s.z + 1.0, 1.0)), Color(0.3, 0.28, 0.24, 0.45))
			"silk":
				var x := fposmod(s.x - t * (8.0 + s.z * 5.0) + sin(t * 0.5 + s.x) * 18.0, 1380) - 50
				var y := ARENA_TOP + fposmod(s.y * 1.3 + t * (10.0 + s.z * 4.0), 580.0)
				if int(s.x) % 3 == 0: fm.draw_line(Vector2(x, y), Vector2(x + 6, y + 10), Color(0.85, 0.85, 0.95, 0.16 + 0.05 * s.z), 1.0)
				else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * s.z), Color(0.75, 0.5, 0.95, 0.14 + 0.08 * s.z))
			"petals":
				var x := fposmod(s.x - t * (12.0 + s.z * 6.0) + sin(t * 0.9 + s.x) * 24.0, 1380) - 50
				var y := ARENA_TOP + fposmod(s.y * 1.4 + t * (16.0 + s.z * 7.0), 580.0)
				if int(s.x) % 3 == 0: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * s.z), Color(1.0, 0.88, 0.45, 0.16 + 0.08 * s.z))
				else: fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2(2.0 + s.z, 1.0 + float(s.z > 1.5))), Color(1.0, 0.8, 0.9, 0.2 + 0.08 * s.z))
			"bubbles":
				var x := fposmod(s.x - t * (6.0 + s.z * 4.0) + sin(t * 1.1 + s.x) * 12.0, 1380) - 50
				var y := ARENA_TOP + 584 - fposmod(s.y * 1.4 + t * (30.0 + s.z * 20.0), 560.0)
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * (s.z + 0.5)), Color(0.8, 1.0, 1.0, 0.16 + 0.08 * s.z))
			"spores":
				var x := fposmod(s.x - t * (6.0 + s.z * 4.0) + sin(t * 0.7 + s.x) * 20.0, 1380) - 50
				var y := ARENA_TOP + 584 - fposmod(s.y * 1.4 + t * (8.0 + s.z * 5.0), 560.0)
				fm.draw_rect(Rect2(Vector2(x, y).round(), Vector2.ONE * s.z), Color(1.0, 0.78, 0.3, 0.14 + 0.1 * s.z))
	# The lightning lights the whole ring for an instant.
	if flash > 0.0:
		draw_rect(Rect2(0, ARENA_TOP, 1280, 584), Color(0.8, 0.9, 1.0, 0.18 * flash))
