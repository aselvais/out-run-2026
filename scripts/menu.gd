extends Control
## Title screen: sunset horizon, a scrolling retro road drawn in 2D,
## the player's convertible cruising, and a keyboard/pad driven menu.

const YELLOW := Color(1.0, 0.86, 0.22)
const PINK := Color(1.0, 0.35, 0.62)
const CYAN := Color(0.35, 0.95, 1.0)
const INK := Color(0.12, 0.03, 0.18)
var ITEMS := ["START RACE", "HOW TO PLAY", "SOUND: ON", "MOBILE CONTROLS", "QUIT"]

var horizon: Texture2D
var car_tex: Dictionary = {}
var palm: Texture2D
var t := 0.0
var selected := 0
var show_help := false
var item_labels: Array = []
var help_panel: Control
var title_logo: TextureRect
var press_lbl: Label


func _ready() -> void:
	Controls.ensure()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	horizon = load("res://assets/bg/horizon.png")
	palm = load("res://assets/sprites/props/palm_tall.png")
	for d in ["n", "nw", "ne"]:
		car_tex[d] = load("res://assets/sprites/cars/player_%s.png" % d)

	title_logo = TextureRect.new()
	title_logo.texture = load("res://assets/ui/logo.png")
	title_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title_logo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title_logo.custom_minimum_size = Vector2(540, 213)
	title_logo.size = Vector2(540, 213)
	title_logo.position = Vector2(-270, 8)
	add_child(title_logo)
	var tag := _label("COASTAL ARCADE RACER  ·  1986 SPIRIT", 18, CYAN)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position.y = 224

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.position.y += 16
	add_child(box)
	for i in ITEMS.size():
		var l := _label(ITEMS[i], 30, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.gui_input.connect(_on_item_input.bind(i))
		l.mouse_entered.connect(func(): selected = i)
		remove_child(l)
		box.add_child(l)
		item_labels.append(l)

	press_lbl = _label("↑ ↓ to choose  ·  ENTER to start", 16, Color(1, 1, 1, 0.85))
	press_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	press_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	press_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	press_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	press_lbl.position.y -= 18

	_build_help()
	_refresh_sound()
	_refresh_mobile()


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(6, size / 5)
	ls.outline_color = INK
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _build_help() -> void:
	help_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.03, 0.16, 0.92)
	sb.border_color = PINK
	sb.set_border_width_all(4)
	sb.set_content_margin_all(28)
	help_panel.add_theme_stylebox_override("panel", sb)
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(help_panel)
	var l := _label(
		"HOW TO PLAY\n\n" +
		"↑ / W ............ accelerate\n" +
		"↓ / S ............ brake\n" +
		"← → / A D ........ steer\n" +
		"SPACE / SHIFT .... shift LO ⇄ HI gear\n" +
		"R ................ restart stage\n" +
		"M ................ sound on / off\n" +
		"1 / 2 / 3 ........ jump to coast / canyon / fields\n" +
		"ESC .............. back to menu\n\n" +
		"Start in LO, shift to HI above 130 km/h.\n" +
		"Each CHECKPOINT adds +20 seconds,\n" +
		"then cross the GOAL before time runs out.\n" +
		"Bends push you wide, palms and rocks spin you out!\n\n" +
		"ENTER / ESC to close", 20, Color.WHITE)
	remove_child(l)
	help_panel.add_child(l)
	help_panel.visible = false


func _on_item_input(ev: InputEvent, i: int) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		selected = i
		_activate()


func _refresh_sound() -> void:
	ITEMS[2] = "SOUND: ON" if Controls.sound_on() else "SOUND: OFF"


func _refresh_mobile() -> void:
	ITEMS[3] = "[X] MOBILE CONTROLS" if Controls.mobile_controls_on() else "[ ] MOBILE CONTROLS"


func _activate() -> void:
	match selected:
		0: get_tree().change_scene_to_file("res://scenes/level1.tscn")
		1:
			show_help = true
			help_panel.visible = true
		2:
			Controls.toggle_sound()
			_refresh_sound()
		3:
			Controls.toggle_mobile_controls()
			_refresh_mobile()
		4: get_tree().quit()


func _process(delta: float) -> void:
	t += delta
	if show_help:
		if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("back"):
			show_help = false
			help_panel.visible = false
	else:
		if Input.is_action_just_pressed("ui_down") or Input.is_action_just_pressed("brake"):
			selected = (selected + 1) % ITEMS.size()
		if Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("accelerate"):
			selected = (selected + ITEMS.size() - 1) % ITEMS.size()
		if Input.is_action_just_pressed("confirm"):
			_activate()
		if Input.is_action_just_pressed("mute"):
			Controls.toggle_sound()
			_refresh_sound()
	for i in item_labels.size():
		var on: bool = i == selected
		var lbl: Label = item_labels[i]
		lbl.text = ("▶ %s ◀" % ITEMS[i]) if on else ITEMS[i]
		lbl.label_settings.font_color = YELLOW if on else Color.WHITE
	press_lbl.modulate.a = 0.5 + 0.5 * sin(t * 4.0)
	title_logo.position = Vector2(size.x * 0.5 - title_logo.size.x * 0.5, 8 + sin(t * 1.6) * 4.0)
	queue_redraw()


func _draw() -> void:
	var sz := size
	var horizon_y := sz.y * 0.56
	# sky / horizon image, scaled to cover the top part
	var hs := horizon_y / (horizon.get_height() * 0.86)
	var hw := horizon.get_width() * hs
	var hx := (sz.x - hw) * 0.5
	draw_texture_rect(horizon, Rect2(hx, horizon_y - horizon.get_height() * hs, hw, horizon.get_height() * hs), false)
	if hx > 0.0:
		draw_rect(Rect2(0, 0, hx, horizon_y), Color(0.98, 0.55, 0.42))
		draw_rect(Rect2(hx + hw, 0, hx, horizon_y), Color(0.98, 0.55, 0.42))

	# pseudo-3D road: horizontal scanline bands scrolling toward the viewer
	var rows := 90
	var scroll := t * 9.0
	for r in rows:
		var p0 := float(r) / rows
		var p1 := float(r + 1) / rows
		var y0 := horizon_y + (sz.y - horizon_y) * p0 * p0
		var y1 := horizon_y + (sz.y - horizon_y) * p1 * p1 + 1.0
		var z := 1.0 / maxf(p0 * p0, 0.002)
		var band := int(z * 0.35 + scroll) % 2 == 0
		var curve := sin(t * 0.4) * 140.0 * (1.0 - p0) * (1.0 - p0)
		var cx := sz.x * 0.5 + curve
		var half := lerpf(18.0, sz.x * 0.55, p0 * p0)
		var rumble := half * 0.12
		var sand := Color(0.96, 0.80, 0.55) if band else Color(0.92, 0.74, 0.5)
		draw_rect(Rect2(0, y0, sz.x, y1 - y0), sand)
		draw_rect(Rect2(cx - half - rumble, y0, (half + rumble) * 2.0, y1 - y0), Color(0.9, 0.2, 0.26) if band else Color(0.97, 0.95, 0.92))
		draw_rect(Rect2(cx - half, y0, half * 2.0, y1 - y0), Color(0.36, 0.35, 0.42) if band else Color(0.40, 0.39, 0.46))
		if band:
			var lw := maxf(1.0, half * 0.025)
			draw_rect(Rect2(cx - lw * 0.5, y0, lw, y1 - y0), Color(0.98, 0.96, 0.9))
		# palms marching past
		if r % 6 == int(scroll * 2.0) % 6 and p0 > 0.08:
			var ph := palm.get_height() * p0 * p0 * 5.5
			var pw := palm.get_width() * p0 * p0 * 5.5
			for side in [-1.0, 1.0]:
				var px: float = cx + side * (half + rumble + pw * 0.8)
				draw_texture_rect(palm, Rect2(px - pw * 0.5, y1 - ph, pw, ph), false)

	# the car, gently weaving with the road
	var steer := cos(t * 0.4)
	var key := "n"
	if steer > 0.75:
		key = "ne"
	elif steer < -0.75:
		key = "nw"
	var ct: Texture2D = car_tex[key]
	var cs := sz.y * 0.32 / ct.get_height()
	var cw := ct.get_width() * cs
	var ch := ct.get_height() * cs
	var bob := sin(t * 18.0) * 1.5
	draw_texture_rect(ct, Rect2(sz.x * 0.5 - cw * 0.5 + steer * 30.0, sz.y - ch - 46.0 + bob, cw, ch), false)
