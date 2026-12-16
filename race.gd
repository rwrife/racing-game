extends Node3D

const Circuit = preload("res://circuit.gd")
const Formula = preload("res://formula.gd")
const Cockpit = preload("res://cockpit.gd")
const Touch = preload("res://touch_controls.gd")
const LAPS := 3
const MAX_SPEED := 84.0
# Ten cars start in two staggered columns behind the line: the player and nine rivals.
const RIVALS := 9
const PLAYER_SLOT := 8
const READY_TIME := 1.0
const COUNT_TIME := 3.0
const LANES := [-0.42, 2.4, -2.5, 0.8, -1.45, 3.12, 0.5, -3.0, 1.6]
enum State { TITLE, COUNTDOWN, RACING, PAUSED, FINISHED }

class Rival:
	var car := MeshInstance3D.new()
	var index: int
	var cruise: float
	var grip: float
	var distance: float
	var lane: float
	var speed: float
	var lateral := 0.0
	var finished := false
	var finish_time := 0.0

	func _init(livery: int, mesh: Mesh, top_speed: float, corner_grip: float) -> void:
		index = livery
		car.mesh = mesh
		cruise = top_speed
		grip = corner_grip

var track := Circuit.new()
var camera := Camera3D.new()
var cockpit := Cockpit.new()
var rivals: Array[Rival] = []
var traffic: Array[Rival] = []
var clouds: Array[CPUParticles3D] = []
var hud := Control.new()
var touch: Touch
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var skid := AudioStreamPlayer.new()
var gravel := AudioStreamPlayer.new()
var hit := AudioStreamPlayer.new()
var beep := AudioStreamPlayer.new()
var beat := 0
var state := State.TITLE
var menu_index := 0
var menu_rects: Array[Rect2] = []
var title_clock := 0.0
var show_times := false
var distance := 0.0
var lane := 0.0
var speed := 0.0
var lateral := 0.0
var steering := 0.0
var elapsed := 0.0
var impact := 0.0
var jolt := 0.0
var camera_offset := 0.0
var slip_angle := 0.0
var squeal := 0.0
var rumble := 0.0
var brake := 0.0
var rough := 0.0
var surfaces := Vector2.ZERO
var place := 1
var countdown := 0.0
var go_flash := 0.0
var lap_flash := 0.0
var last_lap := 1
var finish_time := 0.0
var finish_clock := 0.0


# Distance of a grid slot from the start/finish line, which is negative behind it.
# Slot 0 is pole; the right-hand column sits half a row further back.
static func slot_distance(slot: int) -> float:
	return -(3.6 + 8.0 * (slot >> 1) + 4.0 * (slot & 1))


static func slot_lane(slot: int) -> float:
	return 2.1 if slot & 1 else -2.1


static func rival_slot(index: int) -> int:
	return index if index < PLAYER_SLOT else index + 1


func _ready() -> void:
	add_child(track)
	track.build()
	_environment()
	var builder := Formula.new()
	for i in RIVALS:
		var rival := Rival.new(i, builder.build(i), 71.0 + 1.3 * (i % 5), 31.0 + i)
		add_child(rival.car)
		rivals.append(rival)
	_dust()
	add_child(cockpit)
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	overlay.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		touch = Touch.new()
		hud.resized.connect(touch.clear)
	_audio(motor, preload("res://audio/motor.wav"))
	_audio(wind, preload("res://audio/air.wav"))
	_audio(skid, preload("res://audio/slide.wav"))
	_audio(gravel, preload("res://audio/gravel.wav"))
	_audio(hit, preload("res://audio/hit.wav"))
	beep.stream = _tone(520.0, 0.16)
	add_child(beep)
	_reset()
	_title()


func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://sky.gdshader")
	material.set_shader_parameter("clouds", preload("res://art/aggregate.png"))
	sky.sky_material = material
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_light_color = Color("d8d3c9")
	env.fog_density = 0.00052
	env.fog_sky_affect = 0.0
	camera.environment = env
	camera.near = 0.075
	camera.far = 680
	add_child(camera)
	camera.current = true


func _dust() -> void:
	var sprite := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = preload("res://art/dust.png")
	sprite.material = mat
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.48), Color(1, 1, 1, 0)])
	for i in 2:
		var cloud := CPUParticles3D.new()
		cloud.mesh = sprite
		cloud.amount = 38
		cloud.lifetime = 0.38
		cloud.spread = 7
		cloud.gravity = Vector3(0, -6, 0)
		cloud.scale_amount_min = 0.25
		cloud.scale_amount_max = 0.94
		cloud.local_coords = false
		cloud.emitting = false
		cloud.color_ramp = fade
		clouds.append(cloud)
		add_child(cloud)


func _audio(player: AudioStreamPlayer, clip: AudioStreamWAV) -> void:
	add_child(player)
	player.stream = clip


# A short synthesised sine beep, for the countdown.
static func _tone(hz: float, seconds: float) -> AudioStreamWAV:
	var count := int(22050 * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var fade := minf(1.0, (count - i) / 800.0) * minf(1.0, i / 120.0)
		bytes.encode_s16(i * 2, int(sin(TAU * hz * i / 22050.0) * 9000.0 * fade))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = bytes
	return wav


func _exit_tree() -> void:
	for sound in [motor, wind, skid, gravel, hit, beep]:
		sound.stop()


func _reset() -> void:
	if touch:
		touch.clear()
	state = State.COUNTDOWN
	cockpit.visible = true
	countdown = READY_TIME + COUNT_TIME
	beat = 0
	track.set_lamps(0, Color.RED)
	go_flash = 0
	lap_flash = 0
	last_lap = 1
	finish_time = 0
	finish_clock = 0
	distance = slot_distance(PLAYER_SLOT)
	lane = slot_lane(PLAYER_SLOT)
	speed = 0
	lateral = 0
	steering = 0
	elapsed = 0
	impact = 0
	jolt = 0
	camera_offset = 0
	slip_angle = 0
	squeal = 0
	rumble = 0
	rough = 0
	surfaces = Vector2.ZERO
	brake = 0
	place = PLAYER_SLOT + 1
	cockpit.turn = 0
	cockpit.lean = 0
	cockpit.dirt = Vector2.ZERO
	cockpit.lens_dirt = Vector2.ZERO
	cockpit.lens_shed = Vector2.ZERO
	for i in 2:
		clouds[i].speed_scale = 1.0
		clouds[i].restart()
		cockpit.spray[i].speed_scale = 1.0
		cockpit.spray[i].restart()
	hit.stop()
	hit.stream_paused = false
	for r in traffic:
		r.car.queue_free()
	traffic.clear()
	for i in rivals.size():
		var r := rivals[i]
		r.distance = slot_distance(rival_slot(i))
		r.lane = slot_lane(rival_slot(i))
		r.speed = 0.0
		r.lateral = 0.0
		r.finished = false
		r.finish_time = 0.0
		_position_rival(r)
	_view(0.0)
	_sound()
	hud.queue_redraw()


# The title screen: the grid and gantry from behind the pack, with Start and (off the web) Exit.
func _title() -> void:
	state = State.TITLE
	menu_index = 0
	title_clock = 0.0
	cockpit.visible = false
	track.set_lamps(3, Color("e8322e"))
	_title_view(0.0)
	_sound()
	hud.queue_redraw()


func _menu() -> Array[String]:
	var items: Array[String] = ["START"]
	if not OS.has_feature("web"):
		items.append("EXIT")
	return items


func _pick(index: int) -> void:
	if _menu()[index] == "START":
		_reset()
	else:
		get_tree().quit()


func _title_view(dt: float) -> void:
	title_clock += dt
	var t := title_clock
	var at := Vector3(-4.6 + 2.2 * sin(t * 0.21), 2.6 + 0.35 * sin(t * 0.13), 40.0 - 3.0 * sin(t * 0.17))
	var look := Vector3(0.0, 1.0, 0.0)
	camera.transform = track.pose(0.0) * Transform3D(Basis.looking_at(look - at), at)


func _title_input(event: InputEvent) -> void:
	var count := _menu().size()
	if event is InputEventMouseMotion:
		for i in menu_rects.size():
			if menu_rects[i].has_point(event.position):
				menu_index = i
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed() and (not event is InputEventMouseButton or event.button_index == MOUSE_BUTTON_LEFT):
			for i in menu_rects.size():
				if menu_rects[i].has_point(event.position):
					menu_index = i
					_pick(i)
					break
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match event.keycode:
			KEY_UP, KEY_W:
				menu_index = posmod(menu_index - 1, count)
			KEY_DOWN, KEY_S:
				menu_index = posmod(menu_index + 1, count)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_pick(menu_index)
			KEY_F, KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event is InputEventJoypadButton and event.is_pressed():
		match event.button_index:
			JOY_BUTTON_DPAD_UP:
				menu_index = posmod(menu_index - 1, count)
			JOY_BUTTON_DPAD_DOWN:
				menu_index = posmod(menu_index + 1, count)
			JOY_BUTTON_A, JOY_BUTTON_START:
				_pick(menu_index)
	hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if state == State.TITLE:
		_title_input(event)
		return
	if touch and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		match touch.handle(event):
			Touch.Action.PAUSE, Touch.Action.RESUME:
				_pause()
			Touch.Action.RESTART:
				_reset()
			Touch.Action.TIMING:
				show_times = not show_times
		hud.queue_redraw()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		match event.keycode:
			KEY_R:
				_reset()
			KEY_ESCAPE, KEY_P:
				_pause()
			KEY_F, KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_TAB:
				show_times = not show_times
	elif event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_START:
				_pause()
			JOY_BUTTON_Y:
				_reset()
			JOY_BUTTON_BACK:
				show_times = not show_times
	hud.queue_redraw()


func _pause() -> void:
	if touch:
		touch.clear()
	if state == State.RACING:
		state = State.PAUSED
	elif state == State.PAUSED:
		state = State.RACING
	hit.stream_paused = state == State.PAUSED
	for i in 2:
		clouds[i].speed_scale = 0.0 if state == State.PAUSED else 1.0
		cockpit.spray[i].speed_scale = clouds[i].speed_scale
	_sound()
	hud.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (touch and what == NOTIFICATION_WM_WINDOW_FOCUS_OUT):
		if state == State.RACING:
			_pause()
		elif touch:
			touch.clear()
			hud.queue_redraw()


func _physics_process(dt: float) -> void:
	if state == State.PAUSED:
		return
	if state == State.TITLE:
		_title_view(dt)
		return
	if state == State.COUNTDOWN:
		_count_down(dt)
	if go_flash > 0.0 or lap_flash > 0.0:
		go_flash = maxf(0.0, go_flash - dt)
		if go_flash == 0.0 and state == State.RACING:
			track.set_lamps(0, Color.RED)
		lap_flash = maxf(0.0, lap_flash - dt)
		hud.queue_redraw()
	var gas := float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	brake = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE))
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	if touch:
		gas = maxf(gas, float(touch.held(Touch.Action.GAS)))
		brake = maxf(brake, float(touch.held(Touch.Action.BRAKE)))
		right = right or touch.held(Touch.Action.RIGHT)
		left = left or touch.held(Touch.Action.LEFT)
	var axis := float(right) - float(left)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad := pads[0]
		var stick := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.12:
			axis = signf(stick) * (absf(stick) - 0.12) / 0.88
		gas = maxf(gas, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT))
	if state == State.FINISHED:
		# After the flag the car drives itself until the player restarts.
		finish_clock += dt
		gas = 1.0
		brake = 0.0
		axis = _autopilot_axis()
		hud.queue_redraw()
	if state == State.RACING or state == State.FINISHED:
		_advance(dt, gas, axis)
	_view(dt)
	_sound()


# Holds the grid until the lights go out, then releases every car at once.
func _count_down(dt: float) -> void:
	countdown = maxf(0.0, countdown - dt)
	var number := ceili(countdown)
	if countdown > 0.0 and countdown <= COUNT_TIME:
		track.set_lamps(4 - number, Color("e8322e"))
		if number != beat:
			beat = number
			beep.stream = _tone(520.0, 0.16)
			beep.play()
	if countdown == 0.0:
		state = State.RACING
		go_flash = 1.5
		elapsed = 0.0
		track.set_lamps(3, Color("3be26b"))
		beep.stream = _tone(1040.0, 0.55)
		beep.play()
	hud.queue_redraw()


# Steers the player's car along the racing line, passing slower cars, once the race is over.
func _autopilot_axis() -> float:
	var curve := track.bend(distance)
	var path := clampf(curve * 50.0, -0.95, 0.95)
	for r in rivals + traffic:
		var gap := wrapf(r.distance - distance, -track.length / 2, track.length / 2)
		if gap > 0 and gap < 16.0 and absf(r.lane - lane) < 2.4:
			path = r.lane + (2.6 if r.lane < 0 else -2.6)
	var aim := clampf((clampf(path, -4.45, 4.45) - lane) * 1.7, -3.1, 3.1)
	var drift := clampf(curve * speed * speed * 0.085, -6.4, 6.4)
	var grip := maxf(minf(1.0, speed / 25.0), 0.2)
	return clampf(((aim + drift) / grip + lane * 0.28) / 10.5, -1.0, 1.0)


# Finished cars first by time, then the rest by how far they have driven.
func standings() -> Array:
	var rows := [{"name": "YOU", "you": true, "done": state == State.FINISHED,
			"time": finish_time, "distance": distance}]
	for r in rivals:
		rows.append({"name": "CAR %02d" % (r.index + 1), "you": false, "done": r.finished,
				"time": r.finish_time, "distance": r.distance})
	rows.sort_custom(func(a, b) -> bool:
		if a.done != b.done:
			return a.done
		return a.time < b.time if a.done else a.distance > b.distance)
	return rows


func _target_speed(s: float, grip: float) -> float:
	var curve := maxf(absf(track.bend(s)), absf(track.bend(s + 32)))
	return minf(MAX_SPEED, sqrt(grip / maxf(curve, 0.001)))


func _advance(dt: float, gas: float, axis: float) -> void:
	elapsed += dt
	impact = move_toward(impact, 0, dt * 2.6)
	var curve := track.bend(distance)
	steering = move_toward(steering, axis, dt * (4.5 if axis else 7.0))
	var axle := fposmod(distance + 2.24, track.length)
	surfaces = Vector2(track.surface(axle, lane - 0.91), track.surface(axle, lane + 0.91))
	rough = (absf(surfaces.x) + absf(surfaces.y)) * 0.5
	var limit := _target_speed(distance + 12, 41.0)
	var acceleration := gas * (18.0 - 7.5 * speed / MAX_SPEED) - (1.0 - gas) * 6.6 - brake * 34.0
	acceleration -= maxf(rough, smoothstep(6.3, 7.8, absf(lane))) * minf(speed, 27.0)
	if speed > limit:
		acceleration = minf(acceleration, -22.0)
	speed = clampf(speed + dt * acceleration, 0, MAX_SPEED)
	# The chassis follows the tangent; the driver fights the remaining corner drift.
	var drift := clampf(curve * speed * speed * 0.085, -6.4, 6.4)
	var target := (steering * 10.5 - lane * 0.28) * minf(1, speed / 25.0) - drift
	lateral = lerpf(lateral, target, 1.0 - exp(-dt * 7.5))
	lane += lateral * dt
	var free_lane := lane
	distance += speed * dt
	var field := rivals + traffic
	for r in field:
		_drive_rival(r, field, dt)
		var gap := wrapf(r.distance - distance, -track.length / 2, track.length / 2)
		if absf(gap) < 4.12 and absf(lane - r.lane) < 1.9:
			var side := signf(lane - r.lane) if lane != r.lane else 1.0
			var closing := absf(speed - r.speed) if absf(gap) > 3.2 else absf(lateral - r.lateral)
			if absf(gap) > 3.2:
				if gap > 0:
					speed = minf(speed, r.speed * 0.74)
					distance -= 4.13 - gap
				else:
					r.speed = speed * 0.82
					r.distance -= 4.13 + gap
			else:
				lane = r.lane + side * 1.92
				lateral = side * 5
			_crash(side, closing)
		_position_rival(r)
	for r in rivals:
		if not r.finished and r.distance >= LAPS * track.length:
			r.finished = true
			r.finish_time = elapsed
	if state == State.RACING:
		place = 1
		for r in rivals:
			if r.distance > distance:
				place += 1
		var lap := clampi(1 + floori(distance / track.length), 1, LAPS)
		if lap > last_lap:
			last_lap = lap
			lap_flash = 2.5
	_update_traffic()
	var edge := track.wall(distance) - 1.07
	if absf(lane) > edge:
		var side := signf(lane)
		_crash(-side, absf(lateral))
		lane = side * (edge - 0.2)
		lateral = -side * 9
		speed *= 0.55
	# Let the camera absorb position corrections without delaying the car's rebound.
	camera_offset = camera_offset * exp(-dt * 14.0) + (free_lane - lane)
	_tire_sound(dt, curve)
	if state == State.RACING and distance >= LAPS * track.length:
		state = State.FINISHED
		finish_time = elapsed
		finish_clock = 0.0
		lap_flash = 0.0
		if touch:
			touch.clear()
		hud.queue_redraw()
	elif show_times:
		hud.queue_redraw()


func _update_traffic() -> void:
	# Reuse the field's meshes, not its race positions. Retire backmarkers out of view.
	for i in range(traffic.size() - 1, -1, -1):
		var gap := traffic[i].distance - distance
		if gap < -24.0 or gap > camera.far + 50.0:
			traffic[i].car.queue_free()
			traffic.remove_at(i)
	if not traffic.is_empty() or place != 1 or distance + 500.0 >= LAPS * track.length:
		return
	var start := distance + randf_range(235.0, 325.0)
	var cruise := randf_range(46.0, 57.0)
	var liveries := range(rivals.size())
	liveries.shuffle()
	for i in randi_range(1, 3):
		var index: int = liveries[i]
		var r := Rival.new(index, rivals[index].car.mesh, cruise, 23.0)
		r.distance = start
		r.lane = LANES[index]
		r.speed = minf(cruise, _target_speed(start + 17, r.grip))
		_position_rival(r)
		add_child(r.car)
		traffic.append(r)
		start += randf_range(14.0, 26.0)


func _drive_rival(r: Rival, field: Array[Rival], dt: float) -> void:
	var goal := minf(r.cruise, _target_speed(r.distance + 17, r.grip))
	var path: float = LANES[r.index] * 0.87 + sin(0.009 * r.distance + r.index * 3.0) * 1.41
	path += clampf(track.bend(r.distance) * 50.0, -0.95, 0.95)
	for other in field:
		var gap := other.distance - r.distance
		if elapsed > 4.0 and gap > 0 and gap < 13.0 and absf(other.lane - r.lane) < 2.2:
			path = other.lane + (2.54 if other.lane < 0 else -2.54)
			if gap < 7:
				goal = minf(goal, other.speed - 3.0)
	# A standing start launches harder than the cruise acceleration that follows.
	var launch := 8.0 * clampf(1.0 - r.speed / maxf(goal, 1.0), 0.0, 1.0)
	r.speed = move_toward(r.speed, maxf(goal, 0), dt * (24 if goal < r.speed else 8.9 + launch))
	r.lateral = clampf((clampf(path, -4.45, 4.45) - r.lane) * 1.7, -3.1, 3.1)
	r.lane += r.lateral * dt
	r.distance += r.speed * dt


func _position_rival(r: Rival) -> void:
	var frame := track.pose(r.distance)
	r.car.transform = frame.translated_local(Vector3.RIGHT * r.lane).rotated_local(
			Vector3.UP, -r.lateral / maxf(r.speed, 22.0))


func _crash(side: float, closing: float) -> void:
	if impact < 0.35:
		var strength := smoothstep(0.0, 12.0, closing)
		jolt = side * lerpf(0.35, 1.0, strength)
		impact = 1.0
		hit.volume_db = lerpf(-14.0, -8.5, strength)
		hit.play()


func _view(dt: float) -> void:
	var frame := track.pose(distance)
	var pace := speed / MAX_SPEED
	var curve := track.bend(distance + 7.0)
	var load := clampf(curve * speed * speed / 42.0, -1.0, 1.0)
	var steer := clampf(steering * 0.47 + curve * 37.0, -1.0, 1.0)
	var shade := track.shadow_at(fposmod(distance, track.length))
	var kick := jolt * impact * smoothstep(0.0, 0.18, 1.0 - impact)
	cockpit.update_view(dt, pace, steer, load + 0.32 * steering, brake, rough * pace, absf(kick), shade * 0.48,
			distance, surfaces)
	var bump := cockpit.bump
	var slip := clampf(-lateral / maxf(38.0, speed) * 0.67, -0.12, 0.12)
	slip_angle = lerpf(slip_angle, slip, 1.0 - exp(-dt * (18.0 - 11.0 * impact)))
	var yaw := slip_angle - curve * 3.6 + kick * 0.032
	var tilt := -0.186 - 0.018 * brake + bump.y * 0.0017 - absf(kick) * 0.009
	var roll := cockpit.lean * 0.026 + bump.x * 0.0014 - kick * 0.023
	camera.transform = frame * Transform3D(Basis.from_euler(Vector3(tilt, yaw, roll)),
			Vector3(lane + camera_offset + 0.012 * bump.x, 1.16 + 0.005 * bump.y, 0))
	var steady := (speed > 28.0 and absf(steer) < 0.25 and absf(load) < 0.25
			and brake < 0.1 and impact == 0 and rough == 0)
	cockpit.head.ride(camera, dt, speed, load + 0.18 * steering * pace, bump, kick, shade, steady)
	_spray(frame, pace)


func _spray(frame: Transform3D, pace: float) -> void:
	for i in 2:
		var side := 2 * i - 1
		var live := state == State.RACING or state == State.FINISHED
		var loose := live and surfaces[i] > 0.15 and speed > 6
		cockpit.spray[i].emitting = loose
		var cloud := clouds[i]
		cloud.emitting = loose or (live and impact > 0.7 and side * jolt < 0)
		if cloud.emitting:
			# Dust carries some of the car's speed before falling behind the axle.
			cloud.position = frame * Vector3(lane + side * 1.06, 0.16, -2.55)
			var velocity := frame.basis * Vector3(side * 2.4, 1.6 + 2.7 * pace, -speed * 0.64)
			cloud.direction = velocity.normalized()
			cloud.initial_velocity_min = velocity.length() * 0.8
			cloud.initial_velocity_max = velocity.length() * 1.2


func _tire_sound(dt: float, curve: float) -> void:
	var rolling := smoothstep(4.0, 26.0, speed)
	var loose := (maxf(0, surfaces.x) + maxf(0, surfaces.y)) * 0.5
	var chatter := sqrt(loose)
	var corner := smoothstep(18.0, 43.0, absf(curve) * speed * speed)
	var scrub := smoothstep(3.0, 10.0, absf(lateral))
	var slip := maxf(brake, maxf(corner * 0.83, scrub * 0.85))
	var target := rolling * maxf(slip * (1.0 - 0.65 * loose), maxf(0.4 * chatter, impact * 0.85))
	squeal = move_toward(squeal, target, dt * (8.0 if target > squeal else 3.6))
	rumble = move_toward(rumble, rolling * chatter, dt * 7.0)


func _sound() -> void:
	var live := state == State.RACING or state == State.FINISHED
	for sound in [motor, wind, skid, gravel]:
		if live and not sound.playing:
			sound.play()
		elif not live and sound.playing:
			sound.stop()
	var gear := clampi(int((speed - 16.0) / 12.0), 0, 5)
	var revs := speed / (29.0 + 11.4 * gear)
	motor.pitch_scale = 0.41 + 1.57 * revs + 0.006 * sin(elapsed * 48)
	motor.volume_db = -14.0 - 4.5 * brake if live else -60.0
	wind.volume_db = -40.0 + 20.0 * speed / MAX_SPEED if live else -60.0
	skid.volume_linear = 0.36 * squeal if live else 0.0
	skid.pitch_scale = 0.72 + 0.27 * speed / MAX_SPEED + 0.17 * squeal
	gravel.volume_linear = 0.34 * rumble if live else 0.0
	gravel.pitch_scale = 0.7 + 0.53 * speed / MAX_SPEED


func _time(t := -1.0) -> String:
	if t < 0.0:
		t = finish_time if state == State.FINISHED else elapsed
	return "%d:%05.2f" % [int(t / 60), fmod(t, 60)]


func _ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dTH" % n
	return "%d%s" % [n, ["TH", "ST", "ND", "RD"][n % 10] if n % 10 < 4 else "TH"]


func _draw_hud() -> void:
	var font := ThemeDB.fallback_font
	var mid := hud.size.x * 0.5
	var ink := Color("10121ce8")
	var gold := Color("ffcc46")
	if state == State.TITLE:
		_draw_title(font, mid, gold)
		return
	if touch:
		if state == State.COUNTDOWN or state == State.RACING:
			touch.draw_driving(hud, state == State.RACING, show_times)
		else:
			touch.draw_menu(hud, state == State.PAUSED)
		touch.fit_overlay(hud)
	if state == State.COUNTDOWN:
		_draw_start_lights(font, mid, ink, gold)
		return
	if state == State.RACING:
		if go_flash > 0.0:
			_draw_lights(mid, 3, Color("3be26b"))
			_draw_banner(font, "GO!", Color("3be26b"), 96, 190)
		elif lap_flash > 0.0:
			var lap := mini(LAPS, 1 + int(distance / track.length))
			_draw_banner(font, "FINAL LAP" if lap == LAPS else "LAP %d" % lap, gold, 56, 150)
		if show_times:
			var lap := mini(LAPS, 1 + int(maxf(distance, 0.0) / track.length))
			var format := "P%d / %d     LAP %d / %d     %03d km/h     %s"
			if touch:
				format = "P%d/%d   LAP %d/%d   %03d km/h   %s"
			var text := format % [place, rivals.size() + 1, lap, LAPS, roundi(speed * 3.6), _time()]
			hud.draw_rect(Rect2(mid - 218, 19, 436, 36), ink)
			hud.draw_string(font, Vector2(mid - 218, 44), text, HORIZONTAL_ALIGNMENT_CENTER,
					436, 22 if touch else 18, gold)
		return
	if state == State.FINISHED:
		_draw_finish(font, mid, ink, gold)
		return
	var title := "SLIPSTREAM   /   96"
	var tip := "W  THROTTLE      A / D  STEER      S  BRAKE      TAB  TIMING"
	if touch:
		tip = "HOLD GAS TO START      /      ARROWS TO STEER"
	if state == State.PAUSED:
		title = "PAUSED    /    " + _time()
		tip = "TAP RESUME TO CONTINUE" if touch else "ESC  RESUME      R  RESTART      F  FULLSCREEN"
	hud.draw_rect(Rect2(mid - 274, 39, 548, 94), ink)
	hud.draw_rect(Rect2(mid - 274, 39, 5, 94), gold)
	hud.draw_string(font, Vector2(mid - 270, 84), title, HORIZONTAL_ALIGNMENT_CENTER, 540, 31, gold)
	hud.draw_string(font, Vector2(mid - 270, 114), tip, HORIZONTAL_ALIGNMENT_CENTER, 540, 16)
	if state == State.PAUSED and OS.has_feature("web"):
		var revision: String = ProjectSettings.get_setting("application/config/version", "")
		if not revision.is_empty():
			hud.draw_rect(Rect2(mid - 85, 133, 170, 30), ink)
			hud.draw_string(font, Vector2(mid - 85, 154), "BUILD  " + revision.left(8),
					HORIZONTAL_ALIGNMENT_CENTER, 170, 16, gold)


# Three lights fill red one by one, then turn green with the start.
func _draw_lights(mid: float, lit: int, colour: Color) -> void:
	var y := hud.size.y * 0.2
	hud.draw_rect(Rect2(mid - 112, y - 44, 224, 88), Color("10121ce8"))
	for i in 3:
		var on := i < lit
		hud.draw_circle(Vector2(mid + (i - 1) * 68, y), 24, colour if on else Color("2a2230"))
		if on:
			hud.draw_circle(Vector2(mid + (i - 1) * 68, y), 11, colour.lightened(0.5))


func _draw_title(font: Font, mid: float, gold: Color) -> void:
	var h := hud.size.y
	var unit := minf(hud.size.x / 900.0, h / 560.0)
	var shade := Color("0a0b12cc")
	var clear := Color("0a0b1200")
	var w := hud.size.x
	hud.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.36), Vector2(0, h * 0.36)]),
			PackedColorArray([shade, shade, clear, clear]))
	hud.draw_polygon(PackedVector2Array([Vector2(0, h * 0.5), Vector2(w, h * 0.5), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([clear, clear, shade, shade]))
	var big := roundi(84 * unit)
	hud.draw_string(font, Vector2(3, h * 0.15 + big * 0.35 + 3), "SLIPSTREAM 96", HORIZONTAL_ALIGNMENT_CENTER, w, big, Color("000000b0"))
	hud.draw_string(font, Vector2(0, h * 0.15 + big * 0.35), "SLIPSTREAM 96", HORIZONTAL_ALIGNMENT_CENTER, w, big, gold)
	var sub_size := roundi(24 * unit)
	hud.draw_string(font, Vector2(mid - 400, h * 0.15 + big * 0.35 + sub_size * 1.9), "TEN CARS  -  THREE LAPS  -  ONE START LINE",
			HORIZONTAL_ALIGNMENT_CENTER, 800, sub_size, Color("ffffffd8"))
	var items := _menu()
	var size := Vector2(300, 64) * unit
	menu_rects.clear()
	for i in items.size():
		var rect := Rect2(Vector2(mid - size.x * 0.5, h * 0.6 + i * size.y * 1.25), size)
		menu_rects.append(rect)
		var chosen := i == menu_index
		hud.draw_rect(rect, gold if chosen else Color("10121ccc"))
		hud.draw_rect(rect, Color(gold, 0.7), false, maxf(2.0, 3.0 * unit))
		var font_size := roundi(34 * unit)
		hud.draw_string(font, Vector2(rect.position.x, rect.get_center().y + font_size * 0.35), items[i],
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Color("10121c") if chosen else Color.WHITE)
	var hint := "TAP START" if touch else "UP / DOWN to choose  -  ENTER to select"
	hud.draw_string(font, Vector2(mid - 400, h - 14 * unit), hint, HORIZONTAL_ALIGNMENT_CENTER, 800,
			roundi(18 * unit), Color("ffffffa0"))


func _draw_banner(font: Font, text: String, colour: Color, size: int, y: float) -> void:
	var mid := hud.size.x * 0.5
	hud.draw_string(font, Vector2(mid - 400 + 3, y + 3), text, HORIZONTAL_ALIGNMENT_CENTER, 800, size, Color("000000b0"))
	hud.draw_string(font, Vector2(mid - 400, y), text, HORIZONTAL_ALIGNMENT_CENTER, 800, size, colour)


func _draw_start_lights(font: Font, mid: float, ink: Color, gold: Color) -> void:
	var number := ceili(countdown)
	if countdown > COUNT_TIME:
		_draw_lights(mid, 0, Color("e8322e"))
		_draw_banner(font, "GET READY", gold, 56, 190)
		return
	_draw_lights(mid, 4 - number, Color("e8322e"))
	_draw_banner(font, str(number), Color("ffffff"), 120, 210)


# Arcade finish: a flashing flag banner, then the classification while the car drives on.
func _draw_finish(font: Font, mid: float, ink: Color, gold: Color) -> void:
	var flash := Color.WHITE if int(finish_clock * 4.0) % 2 == 0 else gold
	_draw_banner(font, "FINISH!", flash, 110, 170)
	if finish_clock < 1.2:
		return
	var top := hud.size.y * 0.3
	hud.draw_rect(Rect2(mid - 230, top, 460, 56 + 28 * (rivals.size() + 1) + 34), ink)
	hud.draw_rect(Rect2(mid - 230, top, 5, 56 + 28 * (rivals.size() + 1) + 34), gold)
	hud.draw_string(font, Vector2(mid - 220, top + 40), "%s PLACE    /    %s" % [_ordinal(place), _time()],
			HORIZONTAL_ALIGNMENT_CENTER, 440, 28, gold)
	var row := 0
	for entry in standings():
		row += 1
		var y := top + 56 + 28 * row
		var colour := gold if entry.you else Color("e9e6df")
		var stamp: String = _time(entry.time) if entry.done else "RACING"
		hud.draw_string(font, Vector2(mid - 210, y), "%2d   %s" % [row, entry.name], HORIZONTAL_ALIGNMENT_LEFT, 240, 18, colour)
		hud.draw_string(font, Vector2(mid - 20, y), stamp, HORIZONTAL_ALIGNMENT_RIGHT, 220, 18, colour)
	hud.draw_string(font, Vector2(mid - 220, top + 56 + 28 * (rivals.size() + 1) + 28),
			"TAP RACE AGAIN TO RESTART" if touch else "R  RACE AGAIN",
			HORIZONTAL_ALIGNMENT_CENTER, 440, 16)
