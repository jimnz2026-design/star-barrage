extends RefCounted
## Lane-local sprites. Bounds are in playfield pixels and also drive swept contact.
const ATLAS := preload("res://assets/core-strikes.png")
const LOOK := {
	"warden": {"style":"lash", "row":0, "color":Color("7fbcba"), "motion":"lash", "size":Vector2(100,32), "count":1, "delay":0.00, "duration":0.82},
	"bloat": {"style":"brine", "row":1, "color":Color("7fe7ff"), "motion":"burst", "size":Vector2(72,32), "count":3, "delay":0.17, "duration":0.85},
	"orrery": {"style":"orrery_ring", "row":2, "color":Color("e0b8ff"), "motion":"accelerate", "size":Vector2(67,32), "count":2, "delay":0.24, "duration":0.90},
	"harvester": {"style":"auger", "row":3, "color":Color("ffb060"), "motion":"accelerate", "size":Vector2(116,32), "count":1, "delay":0.00, "duration":0.80},
	"chrysalis": {"style":"silk_pod", "row":4, "color":Color("c8ff9a"), "motion":"burst", "size":Vector2(62,26), "count":4, "delay":0.13, "duration":1.05},
	"veilwing": {"style":"scale_cloud", "row":5, "color":Color("b0ffff"), "motion":"flutter", "size":Vector2(80,22), "count":4, "delay":0.16, "duration":1.12},
	"mirror": {"style":"mirror_shard", "row":6, "color":Color("bfe8ff"), "motion":"burst", "size":Vector2(62,23), "count":3, "delay":0.22, "duration":0.90},
	"golem": {"style":"fault", "row":7, "color":Color("ff8a3a"), "motion":"erupt", "size":Vector2(108,32), "count":1, "delay":0.00, "duration":1.15},
	"snowman": {"style":"snowball", "row":8, "color":Color("cfefff"), "motion":"accelerate", "size":Vector2(39,32), "count":3, "delay":0.20, "duration":1.12},
	"leviathan": {"style":"vortex", "row":9, "color":Color("6ff0ff"), "motion":"surge", "size":Vector2(82,32), "count":2, "delay":0.27, "duration":0.98},
	"phoenix": {"style":"fire_quill", "row":10, "color":Color("ffcf5a"), "motion":"flutter", "size":Vector2(86,24), "count":3, "delay":0.16, "duration":0.93},
	"colossus": {"style":"shell", "row":11, "color":Color("ff6a50"), "motion":"burst", "size":Vector2(100,32), "count":1, "delay":0.00, "duration":0.58},
	"mammoth": {"style":"tusk", "row":12, "color":Color("d8f4ff"), "motion":"thrust", "size":Vector2(140,32), "count":1, "delay":0.00, "duration":0.78},
	"mantis": {"style":"scythe", "row":13, "color":Color("ff8ccc"), "motion":"return", "size":Vector2(84,29), "count":1, "delay":0.00, "duration":1.25},
	"crab": {"style":"anchor", "row":14, "color":Color("70f0d8"), "motion":"haul", "size":Vector2(104,32), "count":1, "delay":0.00, "duration":1.38},
	"cantor": {"style":"resonance", "row":15, "color":Color("ff9af0"), "motion":"burst", "size":Vector2(74,32), "count":3, "delay":0.23, "duration":1.18},
	"kilnray": {"style":"glass_needle", "row":16, "color":Color("9af9df"), "motion":"accelerate", "size":Vector2(74,29), "count":3, "delay":0.09, "duration":0.78},
	"strix": {"style":"frost_pinion", "row":17, "color":Color("b8ecff"), "motion":"flutter", "size":Vector2(70,22), "count":3, "delay":0.24, "duration":1.08},
	"djinn": {"style":"cinder_serpent", "row":18, "color":Color("ffb060"), "motion":"surge", "size":Vector2(97,24), "count":2, "delay":0.24, "duration":1.12},
}

static func pieces(look: Dictionary, reach: float) -> int:
	if look.motion == "erupt": return ceili(reach / look.size.x)
	return look.count

## Each moving piece has its own clock. A zero rectangle means it is outside its active time.
static func bounds(look: Dictionary, i: int, t: float, reach: float) -> Rect2:
	var size: Vector2 = look.size
	var count := pieces(look, reach)
	if look.motion == "erupt":
		var step := reach / count
		var phase := (t - 0.72 * i / maxi(1, count - 1)) / 0.28
		if phase <= 0.0 or phase >= 1.0: return Rect2()
		var rise := minf(1.0, sin(phase * PI) * 1.5)
		return Rect2(i * step, 16.0 - size.y * rise, step, size.y * rise)
	var delay: float = look.delay
	var p := (t - i * delay) / (1.0 - (count - 1) * delay)
	if p < 0.0 or p > 1.0: return Rect2()
	var y := 0.0
	match String(look.motion):
		"lash":
			var extension := clampf(minf(p / 0.47, (1.0-p) / 0.37), 0.0, 1.0)
			return Rect2(0, -16, reach * smoothstep(0, 1, extension), 32)
		"accelerate": p = p * (0.35 + 0.65 * p)
		"return": p = sin(p * PI)
		"haul": p = clampf(minf(p / 0.42, (1.0 - p) / 0.39), 0.0, 1.0)
		"thrust": p = smoothstep(0, 1, p)
		"flutter": y = (16.0 - size.y * 0.5) * sin(TAU * (p * 2.5 + i * 0.3))
		"surge": p += 0.04 * sin(p * TAU * 2.0)
	var travel := reach - size.x
	# Returning weapons turn in sight, where the player can see the way back.
	if look.motion in ["haul", "return"]: travel = maxf(0.0, travel - 98.0)
	return Rect2(Vector2(p * travel, y - size.y * 0.5), size)

static func lash_piece(x: float, length: float, t: float) -> Rect2:
	var taper := 1.0 - 0.6 * x / length
	var h := 32.0 * taper
	var y := (16.0 - h * 0.5) * sin(x * 0.024 - t * 11.0)
	return Rect2(x, y - h * 0.5, minf(55.0 * taper, length - x), h)

static func lash_hits(point: Vector2, pad: float, length: float, t: float) -> bool:
	if point.x - pad > length: return false
	var x := 0.0
	while x < length and x <= point.x + pad:
		var piece := lash_piece(x, length, t)
		if piece.grow(pad).has_point(point): return true
		x += piece.size.y * (47.0 / 32.0)
	return false

## Compact shapes travel far enough per tick that a thin target could fall between frames.
static func hits(look: Dictionary, local: Vector2, pad: float, old_t: float, t: float, reach: float) -> bool:
	if local.x < 0.0 or absf(local.y) >= 16.0 + pad: return false
	for i in pieces(look, reach):
		var box := bounds(look, i, t, reach)
		var previous := bounds(look, i, old_t, reach)
		if not box.has_area(): box = previous
		if not box.has_area(): continue
		if not previous.has_area(): previous = box
		if look.motion == "lash":
			return lash_hits(local,pad,box.size.x,t) or lash_hits(local,pad,previous.size.x,old_t)
		elif look.motion == "erupt":
			if box.merge(previous).grow(pad).has_point(local): return true
		else:
			var radii: Vector2 = box.size * 0.5 + Vector2.ONE * pad
			var a := previous.get_center() / radii
			var b := box.get_center() / radii
			var point := local / radii
			var nearest := a
			if not a.is_equal_approx(b): nearest = Geometry2D.get_closest_point_to_segment(point,a,b)
			if point.distance_squared_to(nearest) < 1.0: return true
	return false

static func cel(look: Dictionary, time: float, index: int = 0) -> Rect2:
	return Rect2(64 * ((int(time * 16.0) + index) % 4), int(look.row) * 32, 64, 32)

static func draw_attack(canvas: CanvasItem, look: Dictionary, t: float, reach: float) -> void:
	for i in pieces(look, reach):
		var box := bounds(look, i, t, reach)
		if not box.has_area(): continue
		var source := cel(look, t * float(look.duration), i)
		if look.motion == "lash":
			# Overlapping articulated knuckles taper at the advancing tip.
			var x := 0.0
			while x < box.size.x:
				var piece := lash_piece(x, box.size.x, t)
				canvas.draw_texture_rect_region(ATLAS,piece,source)
				x += piece.size.y * (47.0 / 32.0)
		else:
			canvas.draw_texture_rect_region(ATLAS,box,source)

static func draw_warning(canvas: CanvasItem, look: Dictionary, charge: float, locked: bool, reach: float) -> void:
	var tint: Color = look.color
	if look.style=="glass_needle":
		# The loaded glass at the furnace points along the eventual shot.
		var shard := Vector2(48,21)
		canvas.draw_circle(Vector2(5,0),14+charge*3,Color(tint,.16+.24*charge))
		canvas.draw_texture_rect_region(ATLAS,Rect2(Vector2(0,-shard.y*.5),shard),cel(look,charge),Color.WHITE if locked else Color(tint,.85))
		return
	var half := 16.0
	var alpha := 0.62 if locked else 0.38
	# Paired edge ticks leave the middle empty so live objects and the player's ship stay visible.
	canvas.draw_rect(Rect2(0,-half,reach,half*2.0),Color(tint,0.06 if locked else 0.035))
	for x in range(0, ceili(reach), 64):
		for side in [-1, 1]:
			var edge := Vector2(x, side * half)
			canvas.draw_line(edge,edge + Vector2(12 if locked else 7,0),Color(tint,alpha),2)
			if locked: canvas.draw_line(edge,edge + Vector2(0,-4 * side),Color(tint,alpha),2)
	var size: Vector2 = look.size * lerpf(0.48, 0.75, charge)
	canvas.draw_texture_rect_region(ATLAS,Rect2(Vector2(0,-size.y*0.5),size),cel(look,charge),Color(1,1,1,0.5+0.5*charge))
