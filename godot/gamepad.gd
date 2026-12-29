extends RefCounted
## Convert discrete buttons to the same actions as the keyboard. Keep the
## left stick analogue; a light touch makes small corrections at speed.
const KEYS := {
	JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_J,JOY_BUTTON_Y:KEY_SPACE,
	JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_LEFT_SHOULDER:KEY_C,JOY_BUTTON_RIGHT_STICK:KEY_G,
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
	JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN
}
var device := -1
var steering := 0.
var throttle := 0.
var brake := 0.
var boost := false
var left := false
var right := false
var _held := Vector2i.ZERO

func reset() -> void:
	device = -1
	steering = 0.
	throttle = 0.
	brake = 0.
	boost = false
	left = false
	right = false
	_held = Vector2i.ZERO

func turn() -> float:
	return float(right)-float(left) if right or left else steering

func read(event: InputEvent, racing: bool, paused := false) -> Key:
	if event.device!=device:
		if event is InputEventJoypadMotion and absf(event.axis_value)<.18:
			return KEY_NONE
		reset()
		device = event.device
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_RIGHT_SHOULDER: boost = event.pressed
			JOY_BUTTON_DPAD_LEFT: left = event.pressed
			JOY_BUTTON_DPAD_RIGHT: right = event.pressed
			JOY_BUTTON_START:
				if event.pressed and not racing and not paused:
					return KEY_ENTER
		return KEYS.get(event.button_index,KEY_NONE) if event.pressed else KEY_NONE
	if not event is InputEventJoypadMotion:
		return KEY_NONE
	var value: float = event.axis_value
	match event.axis:
		JOY_AXIS_TRIGGER_LEFT: brake = clampf((value-.08)/.92,0.,1.)
		JOY_AXIS_TRIGGER_RIGHT: throttle = clampf((value-.08)/.92,0.,1.)
		JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y:
			var axis: int = event.axis
			if axis==JOY_AXIS_LEFT_X:
				steering = signf(value)*pow(clampf((absf(value)-.14)/.86,0.,1.),1.32)
			if absf(value)<.32:
				_held[axis] = 0
			elif absf(value)>.61 and _held[axis]!=signi(roundi(value)):
				_held[axis] = signi(roundi(value))
				if not racing:
					if axis==JOY_AXIS_LEFT_X:
						return KEY_LEFT if value<0. else KEY_RIGHT
					return KEY_UP if value<0. else KEY_DOWN
	return KEY_NONE
