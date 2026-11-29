class_name Controls
extends RefCounted
## Registers keyboard / gamepad actions at runtime so the project works
## without hand-editing the Input Map.

const MAP := {
	"accelerate": [KEY_UP, KEY_W, KEY_Z],
	"brake": [KEY_DOWN, KEY_S, KEY_X],
	"steer_left": [KEY_LEFT, KEY_A],
	"steer_right": [KEY_RIGHT, KEY_D],
	"gear": [KEY_SPACE, KEY_SHIFT],
	"confirm": [KEY_ENTER, KEY_KP_ENTER],
	"back": [KEY_ESCAPE],
	"restart": [KEY_R],
	"mute": [KEY_M],
}
const SETTINGS_PATH := "user://settings.cfg"
static var _loaded := false

const PAD := {
	"accelerate": JOY_BUTTON_A,
	"brake": JOY_BUTTON_B,
	"gear": JOY_BUTTON_X,
	"confirm": JOY_BUTTON_START,
	"back": JOY_BUTTON_BACK,
}


static func sound_on() -> bool:
	return not AudioServer.is_bus_mute(0)


static var _mobile := false


static func set_sound(on: bool) -> void:
	AudioServer.set_bus_mute(0, not on)
	_save("audio", "sound", on)


## True on phones / tablets (native or mobile web), where touch controls default on.
static func is_mobile_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func mobile_controls_on() -> bool:
	return _mobile


static func set_mobile_controls(on: bool) -> void:
	_mobile = on
	_save("controls", "mobile", on)


static func toggle_mobile_controls() -> bool:
	set_mobile_controls(not _mobile)
	return _mobile


## Writes one key to the settings file, keeping the other sections intact.
static func _save(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(section, key, value)
	cfg.save(SETTINGS_PATH)


static func toggle_sound() -> bool:
	set_sound(not sound_on())
	return sound_on()


static func ensure() -> void:
	if not _loaded:
		_loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(SETTINGS_PATH) == OK:
			AudioServer.set_bus_mute(0, not bool(cfg.get_value("audio", "sound", true)))
		_mobile = bool(cfg.get_value("controls", "mobile", is_mobile_device()))
	for action in MAP:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key in MAP[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		if PAD.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = PAD[action]
			InputMap.action_add_event(action, jb)
		if action == "steer_left" or action == "steer_right":
			var dir := -1.0 if action == "steer_left" else 1.0
			var ax := InputEventJoypadMotion.new()
			ax.axis = JOY_AXIS_LEFT_X
			ax.axis_value = dir
			InputMap.action_add_event(action, ax)
			var dp := InputEventJoypadButton.new()
			dp.button_index = JOY_BUTTON_DPAD_LEFT if dir < 0 else JOY_BUTTON_DPAD_RIGHT
			InputMap.action_add_event(action, dp)
