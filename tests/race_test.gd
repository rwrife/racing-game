extends SceneTree

const TICK := 1.0 / 60.0
const Touch = preload("res://touch_controls.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game := preload("res://race.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var bend: float = game.track.markers[4] + 26
	assert(game.track.surface(bend, 6.45) < 0)
	assert(game.track.surface(bend, -6.45) == 0)
	assert(game.track.surface(0, 6.45) > 0)
	assert(game.track.surface(0, 5.5) == 0)
	var helmet: MeshInstance3D = game.cockpit.head
	var resting_orientation := helmet.basis
	var cockpit = game.cockpit
	var hand: Sprite2D = cockpit.gloves[1]
	var grip: Polygon2D = cockpit.grips[1]
	assert(Geometry2D.is_point_in_polygon(hand.position, grip.transform * grip.polygon))
	var sleeve: Sprite2D = cockpit.sleeves[1]
	var resting_wheel: Transform2D = cockpit.wheel.transform
	var resting_grip := hand.position
	var cuff_end := Vector2(0, sleeve.region_rect.size.y)
	var resting_elbow := resting_wheel * sleeve.transform * cuff_end
	game.state = game.State.RACING
	game.distance = 0
	game.lane = 0
	game.speed = 64
	for i in 24:
		game._advance(TICK, 1, -1)
		game._view(TICK)
		assert(grip.modulate.a == 1 and hand.modulate.a == 1 and hand.self_modulate.a == 1)
	assert(game.lane < -1.5 and game.speed > 64)
	assert(helmet.basis.z.x > resting_orientation.z.x)
	assert(hand.position == resting_grip)
	assert(not Geometry2D.is_point_in_polygon(hand.position, grip.transform * grip.polygon))
	assert((cockpit.wheel.transform * hand.position).y < (resting_wheel * resting_grip).y)
	assert(hand.get_rect().has_point(hand.to_local(sleeve.global_position)))
	var elbow: Vector2 = cockpit.wheel.transform * sleeve.transform * cuff_end
	assert(elbow.is_equal_approx(resting_elbow))
	game._sound()
	assert(game.skid.volume_linear > 0.1 and game.gravel.volume_linear == 0)
	var accelerating_z := helmet.position.z
	game.brake = 1
	for i in 45:
		game._advance(TICK, 0, 0)
		game._view(TICK)
	assert(game.speed < 45)
	game._sound()
	assert(game.skid.volume_linear > 0.2)
	assert(helmet.position.z < accelerating_z)
	assert(game.cockpit.head.lens.global_transform.is_equal_approx(game.camera.global_transform))

	game._reset()
	assert(helmet.basis.is_equal_approx(resting_orientation))
	assert(cockpit.wheel.transform.is_equal_approx(resting_wheel))
	game.state = game.State.RACING
	game.distance = 100
	game.speed = 64
	game.brake = 1
	for i in 5 * 60:
		game._view(TICK)
		assert(helmet.basis.z.angle_to(resting_orientation.z) < deg_to_rad(0.25))
	var forward := helmet.basis.z
	game.brake = 0
	var checked_left := false
	var checked_right := false
	var checked_gauges := false
	var glance_frames := 0
	for i in 20 * 60:
		game._view(TICK)
		var offset := helmet.basis.z - forward
		checked_left = checked_left or offset.x > 0.03
		checked_right = checked_right or offset.x < -0.03
		checked_gauges = checked_gauges or offset.y > 0.01
		if not offset.is_zero_approx():
			glance_frames += 1
		assert(offset.length() < 0.10)
	assert(checked_left and checked_right and checked_gauges)
	assert(glance_frames < 3 * 60 and helmet.basis.z.is_equal_approx(forward))

	game._reset()
	var tire: Sprite2D = cockpit.wheels[1]
	var arm: Line2D = cockpit.links.back()
	var wheel_end := arm.get_point_position(0)
	var hub := tire.transform.affine_inverse() * wheel_end
	var chassis := arm.get_point_position(1)
	game.state = game.State.RACING
	game.distance = bend - 2.24
	game.speed = 45
	game.lane = 5.54
	game._advance(TICK, 1, 0)
	game._view(TICK)
	assert(game.surfaces.y < 0 and not game.cockpit.spray[1].emitting)
	assert(arm.get_point_position(0).y < wheel_end.y)
	assert(arm.get_point_position(0).is_equal_approx(tire.transform * hub))
	assert(arm.get_point_position(1) == chassis)
	assert(game.cockpit.lens_dirt.x == game.cockpit.lens_dirt.y)

	game._reset()
	assert(arm.get_point_position(0).is_equal_approx(wheel_end))
	game.state = game.State.RACING
	game.distance = 0
	game.lane = 0
	game.speed = 54
	game.lane = 6.3
	for i in 20:
		game._advance(TICK, 1, 0.18)
		game._view(TICK)
	game._sound()
	assert(game.gravel.volume_linear > 0.1)
	assert(game.cockpit.spray[1].emitting and not game.cockpit.spray[0].emitting)
	assert(game.clouds[1].emitting and not game.clouds[0].emitting)
	var marks: Vector2 = game.cockpit.lens_dirt
	assert(marks.y > marks.x and marks.x > 0)
	game._pause()
	assert(not game.gravel.playing and game.cockpit.spray[1].speed_scale == 0)
	game._pause()
	game.lane = 0
	for i in 20:
		game._advance(TICK, 1, 0)
		game._view(TICK)
	game._sound()
	assert(not game.cockpit.spray[1].emitting and game.gravel.volume_linear == 0)
	assert(game.cockpit.lens_dirt.y >= marks.y)

	game.surfaces = Vector2(0, 1)
	game.speed = 60
	for i in 360:
		game._view(TICK)
	var first_layer: Vector2 = cockpit.lens.get_shader_parameter("lens_dirt") - cockpit.lens_shed
	assert(first_layer.y > 1 and first_layer.x < 1)
	for i in 360:
		game._view(TICK)
	var deposited: Vector2 = cockpit.lens_dirt
	var shed: Vector2 = cockpit.lens_shed
	var buildup := deposited - shed
	assert(buildup.y > first_layer.y and buildup.x < 1)
	game.speed = 0
	game.surfaces = Vector2.ZERO
	game._view(TICK)
	assert(cockpit.lens_dirt == deposited and cockpit.lens_shed == shed)
	game.speed = game.MAX_SPEED * 0.5
	for i in 600:
		game._view(TICK)
	var at_half_speed: Vector2 = cockpit.lens_dirt - cockpit.lens_shed
	assert(at_half_speed.y < buildup.y)
	cockpit.lens_dirt = deposited
	cockpit.lens_shed = shed
	game.speed = game.MAX_SPEED
	for i in 600:
		game._view(TICK)
	var remaining: Vector2 = cockpit.lens_dirt - cockpit.lens.get_shader_parameter("lens_shed")
	assert(remaining.y > 0 and remaining.y < at_half_speed.y)

	game._reset()
	assert(cockpit.lens_dirt == Vector2.ZERO and cockpit.lens_shed == Vector2.ZERO)
	game.state = game.State.RACING
	game.distance = 0
	game.lane = 0
	game.speed = 60
	game.lane = game.track.wall(0) - 1.08
	game.lateral = 6
	game._advance(TICK, 1, 1)
	assert(game.impact > 0 and game.speed < 40 and game.lateral < 0)
	assert(game.lane < game.track.wall(game.distance) - 1.07)
	for i in 24:
		var previous: Quaternion = game.camera.quaternion
		game._view(TICK)
		assert(previous.angle_to(game.camera.quaternion) < deg_to_rad(2.0))
		game._advance(TICK, 1, 0)
	await process_frame

	game._reset()
	game.state = game.State.RACING
	game.speed = 78
	var lead = game.rivals[0]
	lead.speed = 56.0
	game.distance = lead.distance - 4.15
	game.lane = lead.lane
	game._advance(TICK, 1, 0)
	assert(game.impact > 0 and game.speed < lead.speed)
	assert(lead.distance - game.distance > 4.1)
	assert(game.traffic.is_empty())
	await process_frame

	# Clear the field just before the lap line. The next pack is on the following lap.
	game._reset()
	game.state = game.State.RACING
	game.distance = game.track.length - 100
	game.speed = 80
	for r in game.rivals:
		r.distance += game.distance - 300
	game._advance(TICK, 1, 0)
	assert(game.place == 1 and game.traffic.size() in [1, 2, 3])
	var backmarker = game.traffic.front()
	var start: float = backmarker.distance
	assert(start > game.track.length and backmarker.speed < game.speed)
	game._advance(TICK, 1, 0)
	assert(backmarker.distance > start and game.place == 1)
	game.distance = backmarker.distance - 4.15
	game.lane = backmarker.lane
	game._advance(TICK, 1, 0)
	assert(game.impact > 0 and game.speed < backmarker.speed and game.place == 1)
	game.distance = game.traffic.back().distance + 50
	game._advance(TICK, 1, 0)
	assert(backmarker.car.is_queued_for_deletion())
	assert(not game.traffic.is_empty() and game.traffic.front().distance > game.distance)

	game.distance = game.track.length * game.LAPS - 0.1
	game._advance(TICK, 1, 0)
	assert(game.state == game.State.FINISHED)
	game._reset()
	assert(game.traffic.is_empty())
	assert(game.state == game.State.COUNTDOWN and game.impact == 0)
	assert(game.distance == game.slot_distance(game.PLAYER_SLOT) and game.place == game.PLAYER_SLOT + 1)

	game.touch = Touch.new()
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	game.countdown = TICK
	var pedal := InputEventScreenTouch.new()
	pedal.index = 4
	pedal.pressed = true
	pedal.position = game.touch.buttons[Touch.Action.GAS].get_center()
	game._input(pedal)
	var steer := InputEventScreenTouch.new()
	steer.index = 7
	steer.pressed = true
	steer.position = game.touch.buttons[Touch.Action.LEFT].get_center()
	game._input(steer)
	game._physics_process(TICK)
	assert(game.state == game.State.RACING and game.speed > 0 and game.steering < 0)
	var slide := InputEventScreenDrag.new()
	slide.index = pedal.index
	slide.position = game.touch.buttons[Touch.Action.BRAKE].get_center()
	game._input(slide)
	game._physics_process(TICK)
	assert(game.brake == 1 and game.steering < 0 and not game.touch.held(Touch.Action.GAS))
	pedal.canceled = true
	game._input(pedal)
	game._physics_process(TICK)
	assert(game.brake == 0 and game.steering < 0)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(game.state == game.State.PAUSED)
	game._pause()
	game._input(slide)
	for i in 4:
		game._physics_process(TICK)
	assert(game.brake == 0 and game.steering == 0)
	game.queue_free()
	await create_timer(0.4).timeout
	print("Steering, braking, multi-touch, tire feedback, lens dirt, impacts, finish and restart passed.")
	quit()
