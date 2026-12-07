extends RefCounted
## The two visual voices of Grand Chorus use the same verse clock as the damage beats.
const FIDDLER := preload("res://assets/cantor-fiddler.png")
const FORK := preload("res://assets/cantor-chorus-fork.png")
const SCORE := preload("res://assets/cantor-score.svg")
const FORK_BOX := Rect2(-29, -74, 58, 131)
const FROG_SCALE := 0.44
const PERCH := Vector2(25, 125)
const SPRITE_ORIGIN := Vector2(-139, -200)
const BRIDGE := Vector2(119, 87)
const BOW_AXIS := Vector2(0.34, 0.94)

static func draw(n: Node2D, rig: RefCounted) -> void:
	if rig.chorus.is_empty(): return
	var flying: bool = rig.fork_t < rig.FORK_FLY
	var travel := clampf(rig.fork_t / rig.FORK_FLY, 0.0, 1.0)
	var tilt := -0.32 * sin(PI * travel) if flying else sin(rig.clock * 1.6) * 0.035
	var xf := Transform2D(tilt, rig.fork)
	n.draw_set_transform_matrix(xf)
	n.draw_texture_rect(FORK, FORK_BOX, false)
	# Suspend the perch below the fork. Even the highest hover clears the boss HUD.
	n.draw_line(Vector2(-2, 31), PERCH + Vector2(-28, 1), Color("#a98d75"), 2.5, true)
	n.draw_line(Vector2(4, 31), PERCH + Vector2(35, 0), Color("#cbad83"), 2.5, true)
	n.draw_set_transform_matrix(xf * Transform2D(0, PERCH))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-32,0),Vector2(34,-1),Vector2(39,3),
		Vector2(23,9),Vector2(-12,11),Vector2(-30,6)]), Color("#986c9d"))
	n.draw_line(Vector2(-30,1),Vector2(34,0),Color("#f0d2ba"),2.5,true)
	n.draw_set_transform_matrix(xf)
	var warning: float = rig.beat_warning()
	if warning > 0:
		for x in [-21.0,16.0]:
			n.draw_line(Vector2(x,-65), Vector2(x+1,-21), Color(1,0.84,0.98,warning*.74), 2.5,true)
	n.draw_set_transform(Vector2.ZERO)

	var age: float = rig.verse_t - rig.FORK_FLY - rig.TUNE_T
	var beats: float = age / rig.beat_gap
	var strength := smoothstep(0.03, 0.48, rig.verse_t - rig.FORK_FLY)
	var seat := xf * PERCH
	draw_fiddler(n, seat, tilt, beats, strength)
	if flying:
		n.draw_arc(rig.fork_to, 40.0, 0, TAU, 24, Color(1,1,1,.6), 2.0)
	else:
		draw_music(n, rig, seat + (SPRITE_ORIGIN + BRIDGE) * FROG_SCALE, beats)

static func draw_fiddler(n: Node2D, seat: Vector2, tilt: float, beats: float, strength: float) -> void:
	var stroke := cos(PI * beats) * strength
	var sway := 0.043 * stroke
	# Pivot at the feet. The arm and bow use the violin's own coordinates.
	var pose := Transform2D(tilt * 0.4 + sway, Vector2.ONE * FROG_SCALE, 0.0, seat)
	n.draw_set_transform_matrix(pose * Transform2D(0.0, SPRITE_ORIGIN))
	n.draw_texture(FIDDLER, Vector2.ZERO)
	var bow_axis := BOW_AXIS.rotated(0.085 * stroke)
	var grip := BRIDGE + bow_axis * (39.0 + 30.0 * stroke)
	var elbow := Vector2(179.0 + stroke * 8.0, grip.y + 9.0)
	var arm := PackedVector2Array([Vector2(170,117), elbow, grip])
	n.draw_polyline(arm, Color("#30372b"), 13.0, true)
	n.draw_polyline(arm, Color("#818047"), 9.0, true)
	n.draw_line(elbow, grip, Color("#b7a15f"), 3.0, true)
	var end := grip - bow_axis * 110.0
	var mid := (grip + end) * 0.5 + Vector2(4,-1)
	n.draw_line(grip, end, Color("#fff0c4"), 3.8, true)
	n.draw_polyline(PackedVector2Array([grip+Vector2(5,-1),mid+Vector2(5,-1),end]),
		Color("#633b2c"), 5.0, true)
	n.draw_circle(grip, 6.3, Color("#383c26"))
	n.draw_circle(grip-Vector2(1,1), 4.9, Color("#b5a763"))
	n.draw_set_transform(Vector2.ZERO)

## A pickup as the fork settles, followed by one note per bow change.
## The Cantor answers from its throat. Only recent beats are drawn.
static func draw_music(n: Node2D, rig: RefCounted, bridge: Vector2, beats: float) -> void:
	var ceiling: float = rig.top_y + 21.0
	if beats < 0.34:
		floating_note(n,bridge,beats+0.66,ceiling,false,0.83)
	if beats < 0.0 or rig.beats_left <= 0: return
	var beat := mini(floori(beats), int(rig.beats_left)-1)
	for index in range(maxi(0,beat-1),beat+1):
		var t := (beats-index)/1.24
		floating_note(n,bridge,t,ceiling,index%2==0,1.0)
		if index%2==0:
			floating_note(n,rig.sac_point()+Vector2(-15,0),t,ceiling,false,0.88)

static func floating_note(n: Node2D, from: Vector2, t: float, ceiling: float, pair: bool, scale_: float) -> void:
	if t < 0.0 or t >= 1.0: return
	var alpha := (1.0-smoothstep(.65,1.0,t))*smoothstep(0.0,.09,t)
	var p := from + Vector2(-14-95*t, -12-39*t-9*sin(PI*t))
	p.y = maxf(ceiling,p.y)
	var size_ := Vector2.ONE * (30.0 * scale_)
	n.draw_set_transform(p, -0.09+0.20*t)
	n.draw_texture_rect_region(SCORE, Rect2(-size_*0.5,size_),Rect2(48 if pair else 0,0,48,48), Color(1,1,1,alpha))
	n.draw_set_transform(Vector2.ZERO)
