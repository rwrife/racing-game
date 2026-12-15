extends MeshInstance3D

const SHELL_LAYER := 2
var lens := Camera3D.new()
var pass_3d := SubViewport.new()
var load := Vector2.ZERO
var previous_speed := 0.0
var ambient_shadow := 0.0


func attach(camera: Camera3D, overlay: CanvasLayer) -> void:
	var shell := SphereMesh.new()
	shell.radius = 0.142
	shell.height = 0.292
	shell.radial_segments = 96
	shell.rings = 48
	mesh = shell
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://crown.gdshader")
	finish.set_shader_parameter("coating", preload("res://art/crown.png"))
	finish.set_shader_parameter("weathering", preload("res://art/weathering.png"))
	material_override = finish
	layers = SHELL_LAYER
	camera.cull_mask &= ~SHELL_LAYER
	camera.add_child(self)

	# Share the race world, but focus the near shell separately from the road.
	pass_3d.world_3d = camera.get_world_3d()
	pass_3d.transparent_bg = true
	pass_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pass_3d.msaa_3d = Viewport.MSAA_2X
	overlay.add_child(pass_3d)
	lens.cull_mask = SHELL_LAYER
	lens.fov = camera.fov
	lens.near = 0.04
	lens.far = 0.8
	lens.environment = camera.environment
	pass_3d.add_child(lens)
	lens.current = true
	var image := TextureRect.new()
	image.texture = pass_3d.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var focus := ShaderMaterial.new()
	focus.shader = preload("res://near_focus.gdshader")
	image.material = focus
	overlay.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_resize)
	_resize()


func _resize() -> void:
	pass_3d.size = Vector2i(get_viewport().get_texture().get_size() * 0.75)


func ride(camera: Camera3D, dt: float, speed: float, turn: float, bump: Vector2, jolt: float,
		shade: float) -> void:
	var deceleration := 0.0
	if dt > 0 and previous_speed > 0:
		deceleration = clampf((previous_speed - speed) / (dt * 32), -0.5, 1.0)
	previous_speed = speed
	if dt == 0:
		load = Vector2.ZERO
		ambient_shadow = shade
	load = load.lerp(Vector2(turn, deceleration), 1.0 - exp(-dt * 5.4))
	ambient_shadow = lerpf(ambient_shadow, shade, 1.0 - exp(-dt * 12.0))
	var lean := clampf(load.x, -1.0, 1.0)
	var spring := Vector3(bump.x, -bump.y, 0) * 0.00035
	position = Vector3(-0.004 - 0.011 * lean + 0.009 * jolt, -0.226 + load.y * 0.005,
			-0.374 - load.y * 0.009) + spring
	basis = Basis(Vector3.RIGHT, -0.61 - 0.054 * load.y) * Basis(Vector3.BACK, -0.21 * lean - jolt * 0.046)
	lens.global_transform = camera.global_transform
	material_override.set_shader_parameter("shade", ambient_shadow)
