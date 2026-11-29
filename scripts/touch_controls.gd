class_name TouchControls
extends CanvasLayer
## On-screen driving buttons for phones and tablets. Each button holds the same
## input action the keyboard / pad uses, so gameplay code does not change.
## Multi-touch works: steer and gas/brake can be held at the same time.

const YELLOW := Color(1.0, 0.86, 0.22)
const PINK := Color(1.0, 0.35, 0.62)
const CYAN := Color(0.35, 0.95, 1.0)
const MARGIN := 24.0
const BTN_H := 110.0
const BOTTOM_GAP := 60.0   # keeps the buttons clear of the course progress strip

# action, label, colour. Rects are computed in _rect().
const BUTTONS := [
	{"action": "steer_left", "label": "LEFT", "col": CYAN},
	{"action": "steer_right", "label": "RIGHT", "col": CYAN},
	{"action": "gear", "label": "GEAR", "col": YELLOW},
	{"action": "brake", "label": "BRAKE", "col": PINK},
	{"action": "accelerate", "label": "GAS", "col": YELLOW},
	{"action": "back", "label": "MENU", "col": PINK},
	{"action": "restart", "label": "RETRY", "col": PINK},
]

var _canvas: Control
var _down: Array[bool] = []
var _pointers := {}   # touch index (or "mouse") -> button index it is resting on


func _ready() -> void:
	layer = 5
	_down.resize(BUTTONS.size())
	_down.fill(false)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_buttons)
	_canvas.resized.connect(_canvas.queue_redraw)
	add_child(_canvas)


func _exit_tree() -> void:
	# never leave an action stuck down when the level is left
	for i in BUTTONS.size():
		if _down[i]:
			Input.action_release(BUTTONS[i]["action"])


func _rect(i: int) -> Rect2:
	var sz := _canvas.size
	var y := sz.y - BOTTOM_GAP - BTN_H
	match i:
		0: return Rect2(MARGIN, y, 150, BTN_H)                       # steer left
		1: return Rect2(MARGIN + 160, y, 150, BTN_H)                 # steer right
		2: return Rect2(MARGIN, y - 120, 150, 104)                   # gear (tap)
		3: return Rect2(sz.x - 340, y, 150, BTN_H)                   # brake
		4: return Rect2(sz.x - 180, y, 156, BTN_H)                   # gas
		5: return Rect2(16, 16, 120, 50)                             # menu
		6: return Rect2(146, 16, 120, 50)                            # retry
	return Rect2()


func _hit(pos: Vector2) -> int:
	for i in BUTTONS.size():
		if _rect(i).has_point(pos):
			return i
	return -1


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press("mouse", event.position)
		else:
			_release("mouse")
	elif event is InputEventMouseMotion and _pointers.has("mouse"):
		_move("mouse", event.position)


func _press(key: Variant, pos: Vector2) -> void:
	var i := _hit(pos)
	if i >= 0:
		_pointers[key] = i
	else:
		_pointers.erase(key)
	_sync()


func _move(key: Variant, pos: Vector2) -> void:
	if _pointers.has(key):
		_press(key, pos)


func _release(key: Variant) -> void:
	_pointers.erase(key)
	_sync()


## Presses or releases each button's action when its held state changes.
func _sync() -> void:
	for i in BUTTONS.size():
		var held := false
		for key in _pointers:
			if _pointers[key] == i:
				held = true
				break
		if held != _down[i]:
			_down[i] = held
			var action: String = BUTTONS[i]["action"]
			if held:
				Input.action_press(action)
			else:
				Input.action_release(action)
	_canvas.queue_redraw()


func _draw_buttons() -> void:
	var font := ThemeDB.fallback_font
	for i in BUTTONS.size():
		var r := _rect(i)
		var col: Color = BUTTONS[i]["col"]
		_canvas.draw_rect(r, Color(col, 0.6 if _down[i] else 0.22))
		_canvas.draw_rect(r, col, false, 3.0)
		var fs := 22
		var tpos := Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.35)
		_canvas.draw_string(font, tpos, BUTTONS[i]["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color.WHITE)
