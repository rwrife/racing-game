extends SceneTree

const TICK := 1.0 / 60.0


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
	game.state = game.State.RACING
	game.speed = 64
	for i in 24:
		game._advance(TICK, 1, -1)
		game._view(TICK)
	assert(game.lane < -1.5 and game.speed > 64)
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
	game.state = game.State.RACING
	game.distance = bend - 2.24
	game.speed = 45
	game.lane = 5.54
	game._advance(TICK, 1, 0)
	game._view(TICK)
	assert(game.surfaces.y < 0 and not game.cockpit.spray[1].emitting)
	assert(game.cockpit.lens_dirt.x == game.cockpit.lens_dirt.y)

	game._reset()
	game.state = game.State.RACING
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

	game._reset()
	assert(game.cockpit.lens_dirt == Vector2.ZERO)
	game.state = game.State.RACING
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
	game.distance = lead.distance - 4.15
	game.lane = lead.lane
	game._advance(TICK, 1, 0)
	assert(game.impact > 0 and game.speed < lead.speed)
	assert(lead.distance - game.distance > 4.1)
	await process_frame

	game.distance = game.track.length * game.LAPS - 0.1
	game._advance(TICK, 1, 0)
	assert(game.state == game.State.FINISHED)
	game._reset()
	assert(game.state == game.State.READY and game.distance == 0 and game.impact == 0)
	assert(game.place == game.rivals.size() + 1)
	game.queue_free()
	await create_timer(0.4).timeout
	print("Steering, braking, tire feedback, lens dirt, impacts, finish and restart passed.")
	quit()
