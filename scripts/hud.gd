class_name Hud
extends CanvasLayer

var dash: Array = []   # speedo, km/h and gear labels, moved up when touch controls are shown
## 80s arcade-style overlay: score, big countdown timer, stage name,
## speedometer + gear, course progress strip and centre messages.

const YELLOW := Color(1.0, 0.86, 0.22)
const PINK := Color(1.0, 0.35, 0.62)
const CYAN := Color(0.35, 0.95, 1.0)
const KMH := 0.9   # arcade speedo: world speed is doubled, the readout stays car-like
const INK := Color(0.12, 0.03, 0.18)

var score_lbl: Label
var time_lbl: Label
var time_cap: Label
var speed_lbl: Label
var gear_lbl: Label
var rev_bar: ColorRect
var rev_back: ColorRect
var msg_lbl: Label
var stage_lbl: Label
var sound_lbl: Label
var sub_lbl: Label
var progress_back: ColorRect
var progress_marks: Array = []
var progress_car: ColorRect
var msg_timer := -1.0
var gear_flash := 0.0
var _len := 1.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_label(root, "SCORE", 14, PINK, Vector2(28, 18))
	score_lbl = _label(root, "0", 30, Color.WHITE, Vector2(28, 36))

	time_cap = _label(root, "TIME", 16, PINK, Vector2.ZERO)
	time_cap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	time_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_cap.position.y = 10
	time_lbl = _label(root, "60", 64, YELLOW, Vector2.ZERO)
	time_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	time_cap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	time_lbl.position.y = 26

	stage_lbl = _label(root, "STAGE 1\nPALM COAST", 16, CYAN, Vector2.ZERO)
	stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stage_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	stage_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stage_lbl.position += Vector2(-28, 18)
	sound_lbl = _label(root, "", 13, Color.WHITE, Vector2(28, 76))
	set_sound(Controls.sound_on())

	# speedometer bottom-right
	speed_lbl = _label(root, "0", 52, Color.WHITE, Vector2.ZERO)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	speed_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	speed_lbl.position += Vector2(-92, -96)
	var kmh := _label(root, "km/h", 16, PINK, Vector2.ZERO)
	kmh.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	kmh.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	kmh.grow_vertical = Control.GROW_DIRECTION_BEGIN
	kmh.position += Vector2(-40, -62)
	gear_lbl = _label(root, "LO", 26, YELLOW, Vector2.ZERO)
	gear_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	gear_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	gear_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	gear_lbl.position += Vector2(-40, -100)
	dash = [speed_lbl, kmh, gear_lbl]

	rev_back = ColorRect.new()
	rev_back.color = Color(0, 0, 0, 0.45)
	rev_back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	rev_back.size = Vector2(220, 12)
	rev_back.position += Vector2(-248, -34)
	root.add_child(rev_back)
	rev_bar = ColorRect.new()
	rev_bar.color = YELLOW
	rev_bar.size = Vector2(0, 8)
	rev_bar.position = Vector2(2, 2)
	rev_back.add_child(rev_bar)

	# course progress strip bottom-left
	progress_back = ColorRect.new()
	progress_back.color = Color(0, 0, 0, 0.45)
	progress_back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	progress_back.size = Vector2(300, 10)
	progress_back.position += Vector2(28, -34)
	root.add_child(progress_back)
	progress_car = ColorRect.new()
	progress_car.color = CYAN
	progress_car.size = Vector2(8, 16)
	progress_car.position = Vector2(0, -3)
	progress_back.add_child(progress_car)
	var start_lbl := _label(progress_back, "START", 11, Color.WHITE, Vector2(0, -20))
	start_lbl.name = "start"
	var goal_lbl := _label(progress_back, "GOAL", 11, YELLOW, Vector2(272, -20))
	goal_lbl.name = "goal"

	# centre messages
	msg_lbl = _label(root, "", 72, YELLOW, Vector2.ZERO)
	msg_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	msg_lbl.position.y -= 90
	sub_lbl = _label(root, "", 22, Color.WHITE, Vector2.ZERO)
	sub_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub_lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	sub_lbl.position.y -= 20


func _label(parent: Control, text: String, size: int, col: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(4, size / 6)
	ls.outline_color = INK
	ls.shadow_size = 0
	ls.shadow_color = Color(0, 0, 0, 0.5)
	ls.shadow_offset = Vector2(3, 3)
	l.label_settings = ls
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Raises the speedometer block so the on-screen pedals do not cover it.
func lift_dashboard(px: float) -> void:
	for n in dash:
		n.position.y -= px


func set_course(goal: float, checkpoints: Array) -> void:
	_len = goal
	for cp in checkpoints:
		var mark := ColorRect.new()
		mark.color = PINK
		mark.size = Vector2(3, 14)
		mark.position = Vector2(300.0 * cp / goal - 1.5, -2)
		progress_back.add_child(mark)


func set_zone_name(zone_name: String) -> void:
	stage_lbl.text = "STAGE 1\n" + zone_name


func set_sound(on: bool) -> void:
	sound_lbl.text = "" if on else "SOUND OFF  (M)"


func show_message(text: String, col: Color, sub := "", duration := -1.0) -> void:
	msg_lbl.text = text
	msg_lbl.label_settings.font_color = col
	sub_lbl.text = sub
	msg_timer = duration


func flash_gear() -> void:
	gear_flash = 0.35


func update_hud(score: float, time_left: float, speed: float, high: bool, s: float, racing: bool) -> void:
	var dt := get_process_delta_time()
	score_lbl.text = "%d" % int(score)
	time_lbl.text = "%d" % ceili(time_left)
	var low_time := racing and time_left < 10.0
	time_lbl.label_settings.font_color = PINK if (low_time and int(time_left * 4.0) % 2 == 0) else YELLOW
	speed_lbl.text = "%d" % int(speed * KMH)
	gear_lbl.text = "HI" if high else "LO"
	gear_flash -= dt
	gear_lbl.label_settings.font_color = Color.WHITE if gear_flash > 0.0 else (CYAN if high else YELLOW)
	var top := 410.0 if high else 232.0
	var r := clampf(speed / top, 0.0, 1.0)
	rev_bar.size.x = 216.0 * r
	rev_bar.color = PINK if r > 0.92 else YELLOW
	progress_car.position.x = clampf(s / _len, 0.0, 1.0) * 292.0
	if msg_timer > 0.0:
		msg_timer -= dt
		if msg_timer <= 0.0:
			show_message("", Color.WHITE)
