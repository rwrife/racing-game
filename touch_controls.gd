extends RefCounted

enum Action { NONE, LEFT, RIGHT, BRAKE, GAS, TIMING, PAUSE, RESUME, RESTART }

const GOLD := Color("ffcc46")
const INK := Color("10121ccc")
const DRIVING := [Action.LEFT, Action.RIGHT, Action.BRAKE, Action.GAS]
var buttons: Dictionary[Action, Rect2] = {}
var fingers: Dictionary[int, Action] = {}
var plate := StyleBoxFlat.new()


func clear() -> void:
	fingers.clear()
	buttons.clear()


func held(action: Action) -> bool:
	return fingers.find_key(action) != null


func _at(point: Vector2) -> Action:
	for action in buttons:
		if buttons[action].has_point(point):
			return action
	return Action.NONE


func handle(event: InputEvent) -> Action:
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			fingers.erase(event.index)
			return Action.NONE
		var action := _at(event.position)
		if action in DRIVING:
			fingers[event.index] = action
		else:
			return action
	elif event is InputEventScreenDrag and fingers.has(event.index):
		# Slide between pedals or directions, but never drag into a menu command.
		var action := _at(event.position)
		fingers[event.index] = action if action in DRIVING else Action.NONE
	return Action.NONE


func draw_driving(hud: Control, racing: bool, timing: bool) -> void:
	var unit := minf(hud.size.x / 5.8, hud.size.y / 4.9)
	var margin := unit * 0.24
	var bottom := hud.size.y - unit - margin
	var right := hud.size.x - margin - unit
	_button(hud, Action.LEFT, Rect2(margin, bottom, unit, unit))
	_button(hud, Action.RIGHT, Rect2(margin + unit * 1.1, bottom, unit, unit))
	_button(hud, Action.BRAKE, Rect2(right - unit * 1.1, bottom, unit, unit), "BRAKE", Color("ff907d"))
	_button(hud, Action.GAS, Rect2(right, bottom, unit, unit), "GAS", GOLD)
	if racing:
		var side := unit * 0.8
		_button(hud, Action.TIMING, Rect2(margin, margin, side, side), "TIME", GOLD if timing else Color.WHITE)
		_button(hud, Action.PAUSE, Rect2(hud.size.x - margin - side, margin, side, side))


func draw_menu(hud: Control, paused: bool) -> void:
	var unit := minf(hud.size.x / 5.8, hud.size.y / 4.9)
	var center := hud.size * Vector2(0.5, 0.68)
	var size := Vector2(2.1, 0.88) * unit
	if paused:
		_button(hud, Action.RESTART, Rect2(center + Vector2(-2.2, 0) * unit, size), "RESTART")
		_button(hud, Action.RESUME, Rect2(center + Vector2(0.1, 0) * unit, size), "RESUME", GOLD)
	else:
		_button(hud, Action.RESTART, Rect2(center - size * 0.5, size), "RACE AGAIN", GOLD)


func fit_overlay(hud: Control) -> void:
	var scale_factor := minf(hud.size.x / 625.0, hud.size.y / 480.0)
	var top := 0.0
	if buttons.has(Action.TIMING):
		var timer := buttons[Action.TIMING]
		var space := hud.size.x - 2.0 * (timer.end.x + timer.position.x * 0.4)
		scale_factor = minf(scale_factor, space / 436.0)
		top = timer.get_center().y - 37.0 * scale_factor
	var left := hud.size.x * 0.5 * (1.0 - scale_factor)
	hud.draw_set_transform(Vector2(left, top), 0, Vector2.ONE * scale_factor)


func _button(hud: Control, action: Action, rect: Rect2, label := "", accent := Color.WHITE) -> void:
	buttons[action] = rect
	var down := held(action)
	var color := Color("10121c") if down else accent
	var h := rect.size.y
	var center := rect.get_center()
	plate.bg_color = accent if down else INK
	plate.border_color = Color(accent, 0.66)
	plate.set_border_width_all(roundi(h * 0.023))
	plate.set_corner_radius_all(roundi(h * 0.18))
	hud.draw_style_box(plate, rect)
	if action == Action.LEFT or action == Action.RIGHT:
		var offset := Vector2(h * (0.11 if action == Action.LEFT else -0.11), 0)
		var rise := Vector2(0, h * 0.21)
		hud.draw_polyline([center + offset - rise, center - offset, center + offset + rise], color, h * 0.08, true)
	elif action == Action.PAUSE:
		for side in [-1, 1]:
			hud.draw_rect(Rect2(center + Vector2(side * 0.105 - 0.055, -0.2) * h, Vector2(0.11, 0.4) * h), color)
	else:
		var font_size := roundi(h * (0.21 if action == Action.BRAKE else 0.25))
		hud.draw_string(ThemeDB.fallback_font, Vector2(rect.position.x, center.y + font_size * 0.35),
				label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
