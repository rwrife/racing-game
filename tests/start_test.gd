extends SceneTree

const TICK := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game := preload("res://race.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)

	# The menu runs the same live onboard camera as the countdown, not the race clock.
	assert(game.state == game.State.TITLE and game.menu_index == 0 and game.cockpit.visible)
	var items: Array = game._menu()
	assert(items[0] == "START" and items.size() == (1 if OS.has_feature("web") else 2))
	var clock: float = game.cockpit.lens.get_shader_parameter("clock")
	var grid: float = game.distance
	for i in 5 * 60:
		game._physics_process(TICK)
	assert(game.cockpit.lens.get_shader_parameter("clock") > clock)
	assert(game.distance == grid and game.countdown == game.READY_TIME + game.COUNT_TIME)
	var onboard: Transform3D = game.camera.global_transform
	assert(game.cockpit.head.lens.global_transform.is_equal_approx(onboard))
	assert(game.track.lamps[0].albedo_color.r > 0.8 and game.state == game.State.TITLE)
	if items.size() == 2:
		var down := InputEventKey.new()
		down.keycode = KEY_DOWN
		down.pressed = true
		game._input(down)
		assert(game.menu_index == 1)
		game._input(down)
		assert(game.menu_index == 0)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	game._input(enter)
	assert(game.state == game.State.COUNTDOWN and game.cockpit.visible and game.place == 10)
	assert(game.camera.global_transform.is_equal_approx(onboard))

	# Ten cars sit in two staggered columns behind the line, the player last.
	assert(game.LAPS == 3 and game.rivals.size() == 9 and game.traffic.is_empty())
	var slots := {}
	var cars: Array = [[game.distance, game.lane]]
	for r in game.rivals:
		assert(r.distance > game.distance)
		cars.append([r.distance, r.lane])
	for car in cars:
		assert(car[0] < -3.0 and car[0] > -50.0 and absf(car[1]) == 2.1)
		slots[Vector2(car[0], car[1])] = true
	assert(slots.size() == 10)

	# Nobody moves while the lights count down.
	var green_at := -1.0
	for i in 6 * 60:
		game._physics_process(TICK)
		if game.state == game.State.RACING:
			green_at = (i + 1) * TICK
			break
		assert(game.speed == 0 and game.traffic.is_empty())
		for r in game.rivals:
			assert(r.speed == 0 and r.distance == cars[r.index + 1][0])
	assert(absf(green_at - (game.READY_TIME + game.COUNT_TIME)) < 0.05)
	assert(game.go_flash > 0)
	# The gantry lamps turn green with the start and the beep sounded.
	assert(game.track.lamps.size() == 3 and game.track.lamps[2].albedo_color.g > 0.8 and game.track.lamps[2].albedo_color.r < 0.4)
	assert(game.beep.stream.data.size() > 10000)

	# Drive the whole race with the player's autopilot as a stand-in for a human.
	seed(0) # Keep backmarker packs reproducible.
	game._reset()
	game.countdown = 0.0
	game._count_down(TICK)
	assert(game.state == game.State.RACING)
	# Even a perfect launch leaves all nine rivals pulling away at first.
	for i in 60:
		game._advance(TICK, 1.0, 0.0)
	assert(game.speed > 0 and game.traffic.is_empty())
	for r in game.rivals:
		assert(r.distance - cars[r.index + 1][0] > game.distance - grid + 2.0)
	var ticks := 0
	var saw_traffic := false
	while game.state == game.State.RACING and ticks < 30 * 60 * 10:
		game._advance(TICK, 1.0, game._autopilot_axis())
		if not saw_traffic and not game.traffic.is_empty():
			assert(game.distance >= game.TRAFFIC_AFTER and game.place > 1)
			assert(game.traffic.front().distance > game.distance and game.standings().size() == 10)
			saw_traffic = true
		ticks += 1
	assert(saw_traffic and game.state == game.State.FINISHED)
	assert(game.distance >= game.LAPS * game.track.length)
	assert(game.finish_time > 120.0 and game.finish_time < 600.0)
	assert(game.place >= 1 and game.place <= 10)
	var final_place: int = game.place
	var rows: Array = game.standings()
	assert(rows.size() == 10 and rows[final_place - 1].you)

	# After the flag the car keeps driving itself and the result stays put.
	var finish_distance: float = game.distance
	for i in 20 * 60:
		game._physics_process(TICK)
	assert(game.state == game.State.FINISHED and game.place == final_place)
	assert(game.distance > finish_distance + 500.0 and game.speed > 20.0)
	assert(game.finish_time < game.elapsed)

	# Restart returns everyone to the grid for another countdown.
	game._reset()
	assert(game.state == game.State.COUNTDOWN and game.finish_time == 0.0 and game.place == 10)
	assert(game.traffic.is_empty())
	assert(game.distance == game.slot_distance(game.PLAYER_SLOT))
	for r in game.rivals:
		assert(not r.finished and r.speed == 0.0)
	print("Grid of ten, countdown, three laps, finish, autopilot and restart passed (finished P%d in %.1fs)." % [final_place, rows[final_place - 1].time])
	game.queue_free()
	await create_timer(0.4).timeout
	quit()
