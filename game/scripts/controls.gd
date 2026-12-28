class_name Controls
extends RefCounted
## Turns keyboard and gamepad state into one Sim.Frame per tick. Physical keys, so a Thai layout works too.

const SETS := {
	"p1": {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "l": KEY_J, "h": KEY_K, "s": KEY_L, "throw": KEY_U, "dash": KEY_I, "sup": KEY_O},
	"p2": {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "l": KEY_KP_1, "h": KEY_KP_2, "s": KEY_KP_3, "throw": KEY_KP_4, "dash": KEY_KP_5, "sup": KEY_KP_6},
	"alt": {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "l": KEY_Z, "h": KEY_X, "s": KEY_C, "throw": KEY_V, "dash": KEY_B, "sup": KEY_N},
}
const PAD := {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"l": JOY_BUTTON_X, "h": JOY_BUTTON_Y, "s": JOY_BUTTON_B, "throw": JOY_BUTTON_LEFT_SHOULDER, "dash": JOY_BUTTON_RIGHT_SHOULDER}

var sets: Array
var pad := -1
var held := {}
var dirs := {}
var last := ""  # which key set or "pad" was touched last, so the on-screen keys match it

## Key names for the on-screen key bar.
const NAMES := {
	"p1": {"move": "WASD", "left": "A", "right": "D", "down": "S", "l": "J", "h": "K", "s": "L", "throw": "U", "dash": "I", "sup": "O"},
	"p2": {"move": "←↑↓→", "left": "←", "right": "→", "down": "↓", "l": "N1", "h": "N2", "s": "N3", "throw": "N4", "dash": "N5", "sup": "N6"},
	"alt": {"move": "←↑↓→", "left": "←", "right": "→", "down": "↓", "l": "Z", "h": "X", "s": "C", "throw": "V", "dash": "B", "sup": "N"},
	"pad": {"move": "ก้าน", "left": "←", "right": "→", "down": "↓", "l": "X", "h": "Y", "s": "B", "throw": "LB", "dash": "RB", "sup": "RT"},
}


func _init(names: Array, pad_index: int) -> void:
	sets = names
	pad = pad_index
	last = names[0]


func _down(a: String) -> bool:
	for n in sets:
		if Input.is_physical_key_pressed(SETS[n][a]):
			last = n
			return true
	if pad >= 0 and pad < Input.get_connected_joypads().size():
		var dev: int = Input.get_connected_joypads()[pad]
		if _pad_down(dev, a):
			last = "pad"
			return true
	return false


func _pad_down(dev: int, a: String) -> bool:
	if PAD.has(a) and Input.is_joy_button_pressed(dev, PAD[a]):
		return true
	match a:
		"left": return Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) < -0.5
		"right": return Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) > 0.5
		"up": return Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) < -0.6
		"down": return Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) > 0.5
		"sup": return Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	return false


func frame() -> Sim.Frame:
	var f := Sim.Frame.new()
	for d in ["left", "right", "up", "down"]:
		dirs[d] = _down(d)
	f.x = int(dirs["right"]) - int(dirs["left"])
	f.y = int(dirs["up"]) - int(dirs["down"])
	for k in Sim.KEYS:
		var d := _down(k)
		if d and not held.get(k, false):
			f.press.append(k)
		held[k] = d
	return f
