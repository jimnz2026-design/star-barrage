extends Control

signal closed
const Ui = preload("res://scripts/ui_style.gd")
# Campaign order. Chrysalis and Veilwing share a world but fight differently.
const PAGES := {
	"warden": ["Warden", "Shoot the large eye when it opens.", "Leave the marked path before the tentacle stretches.", "Each tentacle aims again. Dodge one whip at a time."],
	"bloat": ["Bloatmaw", "Shoot the glowing horn above its eye.", "When the horn points at you, fly up or down to dodge the charge.", "Stay back. Slip between the spirals of spikes."],
	"orrery": ["Orrery", "Shoot the eye in the middle of the rings.", "When a dark circle forms around you, fly out and keep ahead of it.", "Find a gap between the beams. Follow it when the beams turn back."],
	"harvester": ["Harvester", "Shoot the light inside the claw. A stuck claw makes an easy target.", "Move away from the spot under the claw before it slams down.", "Let the drills follow you to one side, then turn past them."],
	"chrysalis": ["Chrysalis", "Shoot the glowing spot on the cocoon.", "Move out of the marked lane before the web crosses it.", "Fly through the hole in each net. The next hole moves."],
	"veilwing": ["Veilwing", "Shoot the glowing eyespot on its front wing.", "When the moth lines up a dive, move above or below it.", "Each wingbeat sends a tornado at your height. Change height between beats."],
	"mirror": ["Mirror Swarm", "Shoot the crystal in its forehead.", "Fly through the opening in the wall of drones.", "The copy follows you a moment late. Change height after it lines up a shot."],
	"golem": ["Golem", "Shoot the glowing heart in its chest.", "Watch the bouncing rock. Pass under it when it rises.", "Keep moving away from the landing marks as the meteors fall."],
	"snowman": ["Grimfrost", "Shoot the glowing core when it opens.", "Move away from a marked spot before the snowball lands.", "Get behind the ice slab. Stay in its green outline as the slab moves."],
	"leviathan": ["Leviathan", "Break a plate on its back, then shoot the glowing spot underneath.", "Move across its marked path before the head reaches you.", "Watch the edges. Get out of each new path before the snake lunges."],
	"phoenix": ["Phoenix", "Shoot the glowing heart between its wings.", "Move between the feathers when they spread apart.", "Fly through the gap in the fire. Look for a new gap on each wingbeat."],
	"colossus": ["Colossus", "Break a knee to bring it down, then shoot the core.", "Fly above the wave that rolls along the ground.", "Move into the row with no missile marks. Check again before the next volley."],
	"mammoth": ["Rimetusk", "Shoot the ice crystal on its forehead.", "Stay above the ground spikes and back away from its trunk.", "Fly above the first herd. Drop into the lane it leaves behind."],
	"mantis": ["Thornmantis", "Shoot the gem in its chest.", "Move away from its landing mark before it pounces.", "Find the gap between the slashes. Move to the new gap each time."],
	"crab": ["Keelsaw", "Shoot the amber gills just behind the saw.", "When the saw lines up with you, fly up or down.", "When the wreck rises, get above or below it before Keelsaw drives it across."],
	"cantor": ["Cantor", "Shoot the frog’s glowing eye.", "Move above or below its tongue before it snaps forward.", "Find a pale green band. Follow it as it moves between the beats."],
	"kilnray": ["Kilnray", "Shoot the glowing furnace behind its head.", "Fly up or down when its jaw snaps shut.", "Leave a trail of glass. When it turns blue-green, lure the boss through it to break its crown."],
	"strix": ["Glacial Strix", "Shoot the crystal in the owl’s chest.", "When its eyes fix on you, hide behind an ice wall.", "Each hoot sends a ring. Fly through its marked opening."],
	"djinn": ["Pyre Djinn", "Shoot the red gem in its chest.", "Move away from the ground marks before the flames rise.", "Wait for a solid gold ring, then shoot the orb. If it comes back, watch its ring again."],
}

var encounter_id: String
var encounter_title: String
var sector: int
var species: String
var super_names: Dictionary
var heading: Label
var super_caption: Label
var instructions: Array[Label] = []

func _ready() -> void:
	size = Vector2(1280,720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	make_label(Rect2(122,62,720,34), "BOSS TIPS", 23, Ui.MINT, true)
	heading = make_label(Rect2(120,99,790,74), "", 46, Ui.TEXT, true)
	make_button(Rect2(938,71,220,62), "Back", closed.emit)
	for i in 3:
		var y := 201+i*110
		make_label(Rect2(143,y,216,54 if i==2 else 82), ["Where to aim","How to dodge","Super attack"][i], 23, Ui.MINT, true)
		instructions.append(make_label(Rect2(375,y,756,82), "", 26, Ui.TEXT))
	super_caption = make_label(Rect2(144,466,222,29), "", 16, Ui.SUB, true)
	make_button(Rect2(120,565,282,70), "Previous boss", browse.bind(-1))
	make_button(Rect2(877,565,280,70), "Next boss", browse.bind(1))

func make_label(r: Rect2, caption: String, font_size: int, ink: Color, heavy := false) -> Label:
	var label := Label.new()
	label.position = r.position
	label.size = r.size
	label.text = caption
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Ui.bold() if heavy else Ui.font())
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	add_child(label)
	return label

func make_button(r: Rect2, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.position = r.position
	button.size = r.size
	button.focus_mode = Control.FOCUS_NONE
	Ui.style_button(button,"secondary",24)
	button.pressed.connect(action)
	add_child(button)

func open_for(id: String, title: String, stage: int, names: Dictionary) -> void:
	encounter_id = id
	encounter_title = title
	sector = stage
	super_names = names
	show_page(id)
	show()

func show_page(id: String) -> void:
	species = id
	var data: Array = PAGES[id]
	heading.text = encounter_title if id == encounter_id else String(data[0]).to_upper()
	super_caption.text = super_names.get(id,"TENTACLE FRENZY")
	for i in 3: instructions[i].text = data[i+1]
	if id == "snowman" and id == encounter_id and sector == 5:
		instructions[2].text = "Follow the green shelter. After the third blast, shoot the amber core for double damage."
	queue_redraw()

func browse(direction: int) -> void:
	var ids := PAGES.keys()
	show_page(ids[wrapi(ids.find(species)+direction,0,ids.size())])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Ui.BG)
	for i in 3:
		Ui.panel(self,Rect2(120,199+i*110,1038,86),Ui.CARD,Ui.LINE)
