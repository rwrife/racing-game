extends MeshInstance3D

const SHELL_LAYER := 2
const GLANCES := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
var lens := Camera3D.new()
var pass_3d := SubViewport.new()
var load := Vector2.ZERO
var previous_speed := 0.0
var ambient_shadow := 0.0
var glance_index := 0
var glance_time := 0.0


func _shell() -> ArrayMesh:
	var shell := SphereMesh.new()
	shell.radius = 1
	shell.height = 2
	shell.radial_segments = 96
	shell.rings = 48
	var data := shell.get_mesh_arrays()
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var coating: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		var p := vertices[i]
		# Keep the webbing on the shell, independent of the new surface normals.
		coating[i] = Vector2(p.x, -p.y) * (2.88 / (3.10 - p.z))
		var width := 0.131 + 0.006 * p.y * p.y
		var depth := 0.131 + 0.014 * p.x * p.x
		vertices[i] = p * Vector3(width, 0.152, depth)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = coating
	data[Mesh.ARRAY_TANGENT] = null
	var surface := SurfaceTool.new()
	surface.create_from_arrays(data)
	surface.generate_normals()
	return surface.commit()


func attach(camera: Camera3D, overlay: CanvasLayer) -> void:
	mesh = _shell()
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


func _glance(dt: float, steady: bool) -> Vector2:
	# Count only settled driving between checks, but always finish the return.
	if steady or glance_time >= 0.0:
		glance_time += dt
	if glance_time >= 0.72:
		glance_index = (glance_index + 1) % GLANCES.size()
		glance_time = -4.0 if GLANCES[glance_index] == Vector2.DOWN else -7.3
	var weight := smoothstep(0.0, 0.24, glance_time) * (1.0 - smoothstep(0.34, 0.72, glance_time))
	return GLANCES[glance_index] * weight


func ride(camera: Camera3D, dt: float, speed: float, turn: float, bump: Vector2, jolt: float,
		shade: float, steady: bool) -> void:
	var deceleration := 0.0
	if dt > 0 and previous_speed > 0:
		deceleration = clampf((previous_speed - speed) / (dt * 32), -0.5, 1.0)
	previous_speed = speed
	if dt == 0:
		load = Vector2.ZERO
		ambient_shadow = shade
		glance_index = 0
		glance_time = -3.25
	load = load.lerp(Vector2(turn, deceleration), 1.0 - exp(-dt * 5.4))
	ambient_shadow = lerpf(ambient_shadow, shade, 1.0 - exp(-dt * 12.0))
	var glance := _glance(dt, steady and deceleration < 0.25)
	var lean := clampf(load.x, -1.0, 1.0)
	var tuck := clampf(load.y + 0.63 * lean * lean, -0.10, 1.0) + 0.20 * glance.y
	var spring := Vector3(bump.x, -bump.y, 0) * 0.00035
	position = Vector3(-0.006 - 0.013 * lean + 0.005 * jolt - 0.0028 * glance.x, -0.225 + tuck * 0.010,
			-0.374 - tuck * 0.018) + spring
	var pitch := Basis(Vector3.RIGHT, -0.61 - 0.066 * tuck - 0.020 * glance.y)
	var roll := Basis(Vector3.BACK, -0.19 * lean - jolt * 0.029 - 0.016 * glance.x)
	basis = pitch * roll * Basis(Vector3.UP, -0.22 * lean - 0.070 * glance.x)
	lens.global_transform = camera.global_transform
	material_override.set_shader_parameter("shade", ambient_shadow)
