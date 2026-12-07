extends Node2D
signal launch_requested
## (sf168) UNLOCK on a locked look: game.gd flies to the region or challenge that wins it.
signal unlock_requested(id: String)
signal back_requested
## (sf100) The 3D close-up viewer (hangar_viewer.gd, opened by the game): "kestrel" or "companion".
## (sf107: no button opens it any more: the ship and its companion are on this screen.)
signal viewer_requested(tab: String)
const Progression = preload("res://scripts/progression.gd")
const Art = preload("res://scripts/ship_art.gd")
const MantaArt = preload("res://scripts/manta_art.gd")
const CompanionArt = preload("res://scripts/companion_art.gd")
## (sf90) The live preview of the selected part (the ship using it on a practice snowman).
const UpgradePreview = preload("res://scripts/upgrade_preview.gd")
## (sf106, Claude: presentation pass) The shared menu style, buttons with icons and thumbnails, and
## the cached renders of the ship and its parts.
## (sf107, Jim: "I want loadout to be totally for aesthetics") Everything here is a look: weapon
## skins (the pod and its bolts), radiant hulls (paint and flame) and companions (what flies in
## the Wingman skill's slot). Every Kestrel flies the same Pulse cannon on the same hull. There
## is no Utility any more, and no 3D button: the ship is shown here, its companion beside it.
## (sf109, Jim: "Remove the weapon from loadout. The bullet appearance should depend on the hull.
## Make it also radiant… Combine preview of hull and weapon") No WEAPON tab: a hull comes with its
## own shots, missiles and laser (ship_art.gd ARSENAL), and its live preview shows them all.
const Ui = preload("res://scripts/ui_style.gd")
const UiButton = preload("res://scripts/ui_button.gd")
const Portraits = preload("res://scripts/ship_portrait.gd")
## (sf131) Looks are earned by goals or the supporter pack (unlocks.gd, store.gd).
const Unlocks = preload("res://scripts/unlocks.gd")
var store: Node
const TABS := ["hull", "companion"]
## The ship with the chosen look (its part ringed), its companion beside it.
const SHIP_VIEW := Rect2(460, 184, 760, 182)
const SHIP_BOX := Rect2(650, 188, 440, 176)
const PET_AT := Vector2(570, 290)
const ROW_THUMB := Rect2(8, 5, 84, 44)
## (sf110) The looks' grid: where it sits, three tiles across.
const GRID := Rect2(60, 184, 370, 444)
const GRID_COLS := 3
const GRID_GAP := 8.0
## (sf110) The shortest a tile gets before the grid scrolls instead, and the scroll bar's width.
const TILE_MIN := 80.0
const SCROLLBAR := 8.0
var preview: Node2D
var profile: RefCounted
var mobile_mode := false
var slot := "hull"
var selection := "standard"
var controls: Array[Button] = []
var notice := "Choose a look, try it, then equip it."
var continue_saved := false
var route_check: Callable
var clock := 0.0
var font := ThemeDB.fallback_font
## The part rows (id → button), for their thumbnails; the selection's highlight pop (s).
var rows := {}
var pop := 0.0
var portraits: Node = null
const Turntable = preload("res://scripts/ship_turntable.gd")
var turn_pointer := Turntable.new()
var hull_yaw := -0.5
var hull_key := ""
var hull_sheet: Texture2D

func _ready() -> void:
 z_index = 20
 visible = false
 visibility_changed.connect(_clear_hidden_turn)

func open(pilot: RefCounted) -> void:
 profile = pilot
 hull_yaw = -0.5
 turn_pointer.reset()
 slot = "hull"
 selection = profile.equipment[slot]
 notice = profile.migration_notice if not profile.migration_notice.is_empty() else "Choose a look, try it, then equip it."
 visible = true
 if preview == null:
  preview = UpgradePreview.new()
  preview.rect = Rect2(460, 486, 760, 130)
  add_child(preview)
 preview.source = profile
 if portraits == null:
  portraits = Portraits.service(self)
  if portraits != null: portraits.changed.connect(_pictures_arrived)
 refresh()

func button(at: Vector2, size_: Vector2, caption: String, action: Callable, kind: String = "secondary", glyph: String = "", parent: Node = null) -> UiButton:
 var b := UiButton.new()
 b.position = at
 b.size = size_
 b.text = caption
 Ui.style_button(b, kind, 24 if kind == "primary" else 19)
 if glyph != "":
  b.glyph = glyph
  b.glyph_col = Ui.MINT_INK if kind == "primary" else Ui.MINT
  b.centre_glyph = true
  Ui.pad_left(b, b.glyph_size * 2.0 + 12.0)
 b.pressed.connect(action)
 if parent != null: parent.add_child(b)
 else: add_child(b)
 controls.append(b)
 return b

func select_slot(value: String) -> void:
 turn_pointer.reset()
 slot = value
 selection = current(slot)
 pop = 0.3
 refresh()

func select_part(value: String) -> void:
 turn_pointer.reset()
 selection = value
 pop = 0.3
 unlock_notice()
 refresh()

## (sf131) A locked look: how to earn it, on the notice line.
func unlock_notice() -> void:
 if profile != null and Unlocks.earned(selection) and part_state(selection) == "preview":
  notice = "To unlock: %s" % Unlocks.text_with_progress(profile, selection)
  if store != null and store.can_purchase(): notice += "  ·  or support the game"

## What the pilot has in a tab now.
func current(tab: String) -> String:
 return profile.companion if tab == "companion" else String(profile.equipment[tab])

## The ids a tab lists, in order.
func choices(tab: String) -> Array:
 if tab == "companion": return Progression.COMPANIONS.duplicate()
 var out := []
 for id in Progression.GEAR:
  if Progression.GEAR[id].slot == tab: out.append(id)
 return out

func item_name(id: String) -> String:
 return String(Progression.COMPANION_INFO[id].name) if Progression.COMPANION_INFO.has(id) and slot_of(id) == "companion" else String(Progression.GEAR[id].name)

func item_cost(id: String) -> int:
 return int(Progression.COMPANION_INFO[id].cost) if slot_of(id) == "companion" else int(Progression.GEAR[id].cost)

func item_detail(id: String) -> String:
 return String(Progression.COMPANION_INFO[id].detail) if slot_of(id) == "companion" else String(Progression.GEAR[id].detail)

func slot_of(id: String) -> String:
 if Progression.GEAR.has(id): return String(Progression.GEAR[id].slot)
 return "companion" if Progression.COMPANIONS.has(id) else ""

## Where a look stands for this pilot: equipped, owned, or only being previewed.
func part_state(id: String) -> String:
 var s := slot_of(id)
 if current(s) == id: return "equipped"
 if s == "companion": return "owned" if profile.companion_owned(id) else "preview"
 return "owned" if profile.gear_owned.has(id) else "preview"

func refresh() -> void:
 var paint := Art.paint_key({"hull": selection if slot == "hull" else profile.equipment.hull})
 if hull_key != paint or hull_sheet == null:
  hull_key = paint
  hull_sheet = load("res://assets/turn-%s.png" % paint)
 for b in controls:
  b.hide()
  b.queue_free()
 controls.clear()
 rows.clear()
 # The two tabs: what is in each now; the open one is marked.
 for i in range(TABS.size()):
  var key: String = TABS[i]
  var tab := button(Vector2(60 + i * 590,104), Vector2(570,62), key.to_upper(), select_slot.bind(key), "selected" if key == slot else "secondary", key if key != "companion" else "companion")
  tab.centre_glyph = false
  tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
  Ui.pad_left(tab, 54)
  for state in ["normal", "hover", "pressed", "focus", "disabled"]: tab.get_theme_stylebox(state).content_margin_bottom = 22
  tab.add_theme_font_size_override("font_size", 17)
  var cur := current(key)
  tab.sub = String(Progression.COMPANION_INFO[cur].name) if key == "companion" else String(Progression.GEAR[cur].name)
  tab.sub_col = Ui.TEXT
 # The tab's looks. (sf110: 13 hulls and 12 companions) A grid of tiles, three across: a
 # picture, the name, and where it stands (equipped, owned, or the price).
 # (Jim: "You can scroll if all of them dont fit") Tiles shrink to fit down to TILE_MIN tall;
 # past that the grid scrolls (drag or wheel) inside its area.
 var list := choices(slot)
 var per_col := ceili(list.size() / float(GRID_COLS))
 var step := clampf(GRID.size.y / maxf(1.0, per_col), TILE_MIN, 96.0)
 var tw := (GRID.size.x - (GRID_COLS - 1) * GRID_GAP - (SCROLLBAR if per_col * step > GRID.size.y + 0.5 else 0.0)) / GRID_COLS
 ensure_grid()
 grid_content.custom_minimum_size = Vector2(GRID.size.x - SCROLLBAR, per_col * step - GRID_GAP)
 if slot != grid_slot:
  grid.scroll_vertical = 0
  grid_slot = slot
 for i in range(list.size()):
  var id: String = list[i]
  var at := Vector2((i % GRID_COLS) * (tw + GRID_GAP), (i / GRID_COLS) * step)
  var b := button(at, Vector2(tw, step - GRID_GAP), "", select_part.bind(id), "selected" if id == selection else "quiet", "", grid_content)
  b.thumb_box = Rect2(4, 4, tw - 8, step - GRID_GAP - 40)
  b.draw.connect(draw_tile.bind(b, id))
  rows[id] = b
 _pictures_arrived()
 if grid != null and rows.has(selection): grid.ensure_control_visible.call_deferred(rows[selection])
 var st := part_state(selection)
 var cost := item_cost(selection)
 var owned := st != "preview"
 var locked := not owned and Unlocks.earned(selection)
 var can: bool = st != "equipped" and (owned or (not locked and profile.credits >= cost)) and profile.save_error.is_empty()
 var label := "EQUIPPED" if st == "equipped" else ("EQUIP" if owned else ("LOCKED" if locked else "BUY  ·  %d SHARDS" % cost))
 # (sf168, Jim: "change the disabled lock button to unlock and it will lead the player to the
 # region/challenge") A locked look a run can win: UNLOCK flies there (game.gd look_route).
 var route: Dictionary = route_check.call(selection) if locked and route_check.is_valid() else {}
 if not route.is_empty():
  var ub := button(Vector2(900,384), Vector2(320,62), "UNLOCK", func(): unlock_requested.emit(selection), "primary", "play")
  ub.disabled = false
 else:
  var act := button(Vector2(900,384), Vector2(320,62), label, apply, "primary" if can else "secondary", "check" if owned else ("lock" if locked else "shard"))
  act.disabled = not can
 # (sf131) SUPPORT THE GAME: the supporter pack unlocks every look.
 var supporter := Unlocks.Store.is_supporter()
 if supporter or (store != null and store.can_purchase()):
  var label_text := "SUPPORTER  ·  THANK YOU" if supporter else "SUPPORT  ·  %s" % store.price
  var sb := button(Vector2(690,26), Vector2(340,52), label_text, support, "secondary", "star")
  sb.disabled = supporter
 button(Vector2(60,640), Vector2(200,58), "BACK", func(): back_requested.emit(), "secondary", "back")
 # (sf170, Jim: "just remove the launch button") No LAUNCH / CONTINUE here: flights start from Home.
 if preview != null: preview.show_part(slot, selection)
 queue_redraw()

## (sf110) The scrolling area the tiles live in (made once, kept across refreshes).
var grid: ScrollContainer
var grid_content: Control
var grid_slot := ""
func ensure_grid() -> void:
 if grid != null: return
 grid = ScrollContainer.new()
 grid.position = GRID.position
 grid.size = GRID.size
 grid.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 grid.scroll_deadzone = 8
 add_child(grid)
 grid_content = Control.new()
 grid_content.mouse_filter = Control.MOUSE_FILTER_PASS
 grid.add_child(grid_content)
 var bar := grid.get_v_scroll_bar()
 var track := StyleBoxFlat.new()
 track.bg_color = Color(Ui.OUTLINE, 0.25)
 track.set_corner_radius_all(3)
 track.content_margin_left = 3
 track.content_margin_right = 3
 var thumb := StyleBoxFlat.new()
 thumb.bg_color = Ui.MINT
 thumb.set_corner_radius_all(3)
 thumb.content_margin_left = 3
 thumb.content_margin_right = 3
 bar.add_theme_stylebox_override("scroll", track)
 bar.add_theme_stylebox_override("grabber", thumb)
 bar.add_theme_stylebox_override("grabber_highlight", thumb)
 bar.add_theme_stylebox_override("grabber_pressed", thumb)

## (sf110) A tile's name and where the look stands, under its picture: EQUIPPED (mint, ticked),
## OWNED, or the price in shards (gold).
func draw_tile(b: UiButton, id: String) -> void:
 var st := part_state(id)
 var nm := item_name(id)
 var size := 15
 while size > 12 and Ui.width(nm, size, true) > b.size.x - 8.0: size -= 1
 var cx := b.size.x * 0.5
 Ui.centered(b, cx, b.size.y - 22.0, nm, size, Ui.TEXT, true)
 var locked := st == "preview" and Unlocks.earned(id)
 var label := "EQUIPPED" if st == "equipped" else ("OWNED" if st == "owned" else (Unlocks.tag(id) if locked else price_label(id)))
 var col := Ui.MINT if st == "equipped" else (Ui.SUB if st == "owned" or locked else Ui.GOLD)
 var w := Ui.width(label, 13, true)
 var glyph := "check" if st == "equipped" else ("" if st == "owned" else ("lock" if locked else "shard"))
 var gx := cx - (w + (14.0 if glyph != "" else 0.0)) * 0.5
 if glyph != "": Ui.icon(b, glyph, Vector2(gx + 5.0, b.size.y - 10.0), 5.5, col)
 Ui.text(b, Vector2(gx + (14.0 if glyph != "" else 0.0), b.size.y - 5.0), label, 13, col, true)

func price_label(id: String) -> String:
 return "%d" % item_cost(id)

## The rows' pictures: weapon and hull looks are cached renders of the ship (the flight sprite
## stands in headless); companions are drawn from their own art.
func _pictures_arrived() -> void:
 if profile == null or not visible: return
 var k := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.0) if is_inside_tree() else 1.0
 for id in rows:
  var b: UiButton = rows[id]
  if not is_instance_valid(b): continue
  if slot == "companion":
   b.thumb_draw = func(n: CanvasItem, box: Rect2): draw_pet(n, id, box.get_center(), box.size.y / 48.0, 0.0)
  else:
   var pic: Dictionary = portraits.part_pic(profile.equipment, id, Vector2i((b.thumb_box.size * k).round())) if portraits != null else {}
   if pic.has("tex"): b.thumb = pic.tex
   elif not Portraits.can_render():
    var g: Dictionary = profile.equipment.duplicate()
    g[slot] = id
    b.thumb_draw = func(n: CanvasItem, box: Rect2): Portraits.stand_in(n, box, g)
  b.queue_redraw()
 queue_redraw()

## A companion at `c`, `k` times its flight size.
func draw_pet(n: CanvasItem, id: String, c: Vector2, k: float, age: float) -> void:
 CompanionArt.draw_any(n, id, c, k, age, profile.equipment, profile.manta_markings())

func apply() -> void:
 if slot == "companion":
  if not profile.companion_owned(selection):
   notice = ("Locked: " + Unlocks.text(selection)) if Unlocks.earned(selection) else ("Unlocked. Select EQUIP to fly with it." if profile.buy_companion(selection) else "Purchase unavailable.")
  else:
   notice = ("The %s flies with you." % item_name(selection)) if profile.set_companion(selection) else "Could not save the companion."
  refresh()
  return
 if not profile.gear_owned.has(selection):
  notice = ("Locked: " + Unlocks.text(selection)) if Unlocks.earned(selection) else ("Bought. Select EQUIP to fit it." if profile.buy_gear(selection) else "Purchase unavailable.")
 else:
  notice = "Equipped." if profile.equip_gear(selection) else "Could not save equipment."
 refresh()

func support() -> void:
 if store == null or not store.can_purchase(): return
 notice = "Opening Google Play…" if store.buy() else "Google Play is not ready yet. Try again in a moment."
 refresh()

# Legacy keyboard shortcuts no longer purchase ship upgrades.
func buy(_track: String) -> void:
 pass
func buy_ship() -> void:
 apply()

func _clear_hidden_turn() -> void:
 if not is_visible_in_tree():
  turn_pointer.reset()
  hull_sheet = null

func turn_input(event: InputEvent) -> bool:
 if hull_sheet == null or not is_visible_in_tree(): return false
 if not turn_pointer.read(event, get_global_transform_with_canvas().affine_inverse(), SHIP_BOX): return false
 var previous := Turntable.view(hull_yaw)
 hull_yaw = wrapf(hull_yaw + turn_pointer.turn, -PI, PI)
 if previous != Turntable.view(hull_yaw): queue_redraw()
 return true

func _process(delta: float) -> void:
 if visible:
  clock += delta
  # (sf106) Still unless something changes; only the selection's ring animates, briefly.
  if pop > 0.0:
   pop = maxf(0.0, pop - delta)
   queue_redraw()

func text(at: Vector2, message: String, size_: int = 20, color: Color = Color("c8e6e5")) -> void:
 draw_string(font, at, message, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)

func _draw() -> void:
 if profile == null: return
 draw_rect(Rect2(0,0,1280,720), Ui.BG)
 Ui.text(self, Vector2(60,40), "STAR BARRAGE", 15, Ui.SUB, true)
 Ui.text(self, Vector2(60,76), "SHIP", 30, Ui.TEXT, true)
 var shards: String = "%d" % profile.credits
 var sw := Ui.width(shards, 24, true)
 var pill := Rect2(Vector2(1220 - sw - 64, 30), Vector2(sw + 64, 48))
 Ui.panel(self, pill, Color(0.03, 0.08, 0.12, 0.85), Color(Ui.GOLD, 0.45), 24)
 Ui.icon(self, "shard", pill.position + Vector2(26, 24), 10.0, Ui.GOLD)
 Ui.text(self, pill.position + Vector2(46, 33), shards, 24, Ui.GOLD, true)
 var proposed: Dictionary = profile.equipment.duplicate()
 var pet: String = profile.companion
 if slot == "companion": pet = selection
 else: proposed[slot] = selection
 # The ship with this look, its companion beside it, the chosen part ringed.
 Ui.panel(self, SHIP_VIEW, Color(0.03, 0.07, 0.1, 0.95), Color(Ui.OUTLINE, 0.5), 12)
 var anchor := Vector2.ZERO
 if hull_sheet != null:
  var cell := hull_sheet.get_size() / Vector2(Turntable.HULL_GRID)
  Turntable.draw_view(self, hull_sheet, hull_yaw, SHIP_BOX.get_center(), minf(SHIP_BOX.size.x / cell.x, SHIP_BOX.size.y / cell.y))
  Ui.text(self, SHIP_VIEW.end - Vector2(128, 12), "DRAG TO TURN", 15, Ui.SUB, true)
 else:
  Portraits.stand_in(self, SHIP_BOX, proposed)
 draw_pet(self, pet, PET_AT, 1.6, clock)
 if slot == "companion": anchor = PET_AT
 if anchor != Vector2.ZERO:
  var grow := 1.0 + 0.5 * pop / 0.3
  var rad := (34.0 if slot == "weapon" else (52.0 if slot == "companion" else 80.0)) * grow
  draw_arc(anchor, rad, 0, TAU, 48, Color(Ui.MINT, 0.25), 7.0, true)
  draw_arc(anchor, rad, 0, TAU, 48, Ui.MINT, 2.0, true)
 Ui.badge(self, SHIP_VIEW.position + Vector2(14, 14), "FLIES WITH THE WINGMAN SKILL  ·  LOOKS ONLY" if slot == "companion" else "LOOKS ONLY  ·  SAME POWER", Ui.SUB, 15, "", false)
 # The look: its name, where it stands (equipped / owned / preview only), what it is.
 var x := 460.0
 var title := item_name(selection).to_upper()
 Ui.text(self, Vector2(x, 406), title, 24, Ui.TEXT, true)
 var bx := x + Ui.width(title, 24, true) + 16.0
 var st := part_state(selection)
 if st == "equipped": Ui.badge(self, Vector2(bx, 384), "EQUIPPED", Ui.MINT, 15, "check")
 elif st == "owned": Ui.badge(self, Vector2(bx, 384), "OWNED  ·  PREVIEW", Ui.SUB, 15, "", false)
 else: Ui.badge(self, Vector2(bx, 384), "PREVIEW  ·  LOCKED" if Unlocks.earned(selection) else "PREVIEW  ·  NOT OWNED", Ui.GOLD, 15, "", false)
 var sub := item_detail(selection)
 var dx := x
 if slot == "companion":
  # (sf174, Jim: "remove scary and cute descriptions") Just what it is.
  pass
 elif slot == "hull" and Progression.GEAR[selection].has("kind"):
  # (sf108) Human or alien design, in its colour.
  var hk := String(Progression.GEAR[selection].kind)
  var hword := hk.to_upper() + "  "
  Ui.text(self, Vector2(dx, 438), hword, 17, Color("9ad8ff") if hk == "human" else Color("b6ff6a"), true)
  dx += Ui.width(hword, 17, true)
 draw_multiline_string(Ui.font(), Vector2(dx, 438), sub, HORIZONTAL_ALIGNMENT_LEFT, 880 - dx, 17, 2, Ui.MINT)
 Ui.text(self, Vector2(280,676), notice if profile.save_error.is_empty() else profile.save_error, 17, Ui.GOLD)
