extends CanvasLayer

const SHADE := preload("res://art/shade.png")
const SLICK := preload("res://art/slick.png")
const BODY := preload("res://art/monocoque.png")
const RIM := preload("res://art/steering.png")
const GLOVE := preload("res://art/glove.png")
const VERTICAL_FOV := 65.0

var mount := Node2D.new()
var wheels: Array[Sprite2D] = []
var rubber: Array[ShaderMaterial] = []
var spray: Array[CPUParticles2D] = []
var dirt := Vector2.ZERO
var lens_dirt := Vector2.ZERO
var wheel := Node2D.new()
var gloves: Array[Sprite2D] = []
var sleeves: Array[Sprite2D] = []
var grips: Array[Sprite2D] = []
var head := preload("res://helmet.gd").new()
var motion: ShaderMaterial
var lens: ShaderMaterial
var t := 0.0
var lean := 0.0
var turn := 0.0
var bump := Vector2.ZERO
var shake := 0.0


func _ready() -> void:
	motion = _effect(preload("res://speed.gdshader"))
	add_child(mount)
	# Tall screens can see below the lower edge of the cockpit artwork.
	mount.draw.connect(func(): mount.draw_rect(Rect2(-15, 919, 762, 220), Color("0e0b16")))
	_sprite(mount, SHADE, Vector2(366, 805), Vector2(3.75, 3.2)).modulate.a = 0.84
	for side in [-1, 1]:
		var center := Vector2(366 + side * 293, 512 - side * 7)
		var slick := _sprite(mount, SLICK, center)
		slick.flip_h = side > 0
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://rubber.gdshader")
		mat.set_shader_parameter("grain", preload("res://art/aggregate.png"))
		slick.material = mat
		rubber.append(mat)
		wheels.append(slick)
	_sprite(mount, BODY, Vector2(366, 660))
	for side in [-1, 1]:
		spray.append(_tire_spray(side))
	mount.add_child(wheel)
	wheel.position = Vector2(366, 580)
	_sprite(wheel, RIM, Vector2.ZERO, Vector2(0.5, 0.5))
	for side in [-1, 1]:
		var sleeve := _sprite(wheel, GLOVE, Vector2.ZERO)
		sleeve.region_enabled = true
		sleeve.region_rect = Rect2(0, 62, 112, 97)
		sleeve.flip_h = side == 1
		sleeve.offset = Vector2(-side * 11, 48.5)
		sleeves.append(sleeve)
		var glove := _sprite(wheel, GLOVE, Vector2(side * 76, -31))
		glove.region_enabled = true
		glove.region_rect = Rect2(0, 0, 112, 74)
		glove.flip_h = side == 1
		glove.offset = Vector2(side * 6, 1)
		gloves.append(glove)
		# The upper rim passes in front of the curled fingertips at nine and three.
		var grip := _sprite(wheel, RIM, Vector2(side * 72, -50), Vector2(0.5, 0.5))
		grip.region_enabled = true
		grip.region_rect = Rect2((grip.position + Vector2(84, 86)) * 2.0, Vector2(88, 80))
		grips.append(grip)
	head.attach(get_viewport().get_camera_3d(), self)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	lens = _effect(preload("res://lens.gdshader"))
	lens.set_shader_parameter("spatter", preload("res://art/spatter.png"))
	get_viewport().size_changed.connect(_resize)
	_resize()


func _effect(shader: Shader) -> ShaderMaterial:
	var panel := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	panel.material = mat
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return mat


func _sprite(parent: Node2D, texture: Texture2D, center: Vector2, size := Vector2.ONE) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = texture
	part.position = center
	part.scale = size
	parent.add_child(part)
	return part


func _tire_spray(side: int) -> CPUParticles2D:
	var grit := CPUParticles2D.new()
	grit.texture = preload("res://art/grit.png")
	grit.emitting = false
	grit.local_coords = true
	grit.amount = 54
	grit.lifetime = 0.42
	grit.lifetime_randomness = 0.45
	grit.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	grit.emission_rect_extents = Vector2(74, 9)
	grit.direction = Vector2(side * 0.42, -1.0)
	grit.spread = 49
	grit.particle_flag_align_y = true
	grit.gravity = Vector2(0, 2450)
	grit.scale_amount_min = 0.24
	grit.scale_amount_max = 1.05
	grit.color_initial_ramp = Gradient.new()
	grit.color_initial_ramp.colors = PackedColorArray([Color("231d1a"), Color("c6ae82")])
	grit.color_ramp = Gradient.new()
	grit.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	mount.add_child(grit)
	return grit


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	# Widen the road, helmet and cockpit together to keep the tires in portrait.
	var zoom := clampf(size.aspect() / 0.72, 0.65, 1.0)
	var camera := get_viewport().get_camera_3d()
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(VERTICAL_FOV * 0.5)) / zoom))
	head.lens.fov = camera.fov
	mount.scale = Vector2.ONE * size.y / 820.0 * 0.943 * zoom
	_position_mount()


func _position_mount() -> void:
	var center := get_viewport().get_visible_rect().size * 0.5 + bump * 0.65
	mount.transform = Transform2D(-0.006 * lean + bump.x * 0.0009, mount.scale, 0.0,
			center) * Transform2D(0.0, Vector2(-366, -410))


func _steer(shade: float) -> void:
	wheel.rotation = turn * 1.45
	wheel.modulate = Color.WHITE.darkened(0.48 * shade)
	for i in 2:
		var side := 2 * i - 1
		# The knuckles follow the rim. The cuffs hinge toward elbows fixed in the tub.
		var glove := gloves[i]
		glove.rotation = side * 0.24 - wheel.rotation * 0.69
		var raised := clampf(-side * turn, 0.0, 1.0)
		grips[i].modulate.a = 1.0 - smoothstep(0.08, 0.55, raised)
		glove.scale.y = 0.65 + 0.31 * raised
		var sleeve := sleeves[i]
		sleeve.position = glove.transform * Vector2(side * 16, 29)
		var elbow := Vector2(side * 122, 103).rotated(-wheel.rotation)
		var reach := elbow - sleeve.position
		sleeve.rotation = reach.angle() - PI * 0.5
		sleeve.scale = Vector2(1.05, reach.length() / sleeve.region_rect.size.y)


func update_view(dt: float, pace: float, steering: float, force: float, braking: float,
		rough: float, impact: float, shade: float, distance: float, surfaces: Vector2) -> void:
	t += dt
	lean = lerpf(lean, force, 1.0 - exp(-dt * 4.2))
	turn = lerpf(turn, steering, 1.0 - exp(-dt * 10.0))
	shake = 0.14 + pace * 0.47 + rough * 1.4 + impact * 1.1
	bump = Vector2(sin(t * 64.2) + 0.57 * sin(t * 117.0), cos(t * 78.1) + sin(t * 52.7)) * shake
	_position_mount()
	for i in 2:
		var side := 2 * i - 1
		var tire := wheels[i]
		var load := clampf(0.28 + 0.52 * braking - 0.32 * lean * side, 0, 1)
		var kerb := maxf(0, -surfaces[i])
		var travel := 1.8 * shake * sin(distance * 1.1 + side)
		travel -= kerb * (11 + 4 * sin(distance * PI * 0.5))
		load = minf(1, load + 0.58 * kerb)
		tire.rotation = turn * 0.083 - side * 0.012
		tire.position.y = 512 - side * 7 + travel
		tire.scale = Vector2(1.0 - turn * side * 0.047 + load * 0.024, 1.0 - load * 0.039)
		var loose := maxf(0, surfaces[i])
		dirt[i] = move_toward(dirt[i], loose, dt * pace * (3 if loose > 0 else 0.64))
		lens_dirt[i] = minf(1.0, lens_dirt[i] + dt * pace * (0.0038 + 0.26 * loose))
		spray[i].position = tire.position + Vector2(side * 34, 86 - load * 6)
		spray[i].initial_velocity_min = 240 + 430 * pace
		spray[i].initial_velocity_max = 700 + 1170 * pace
		spray[i].modulate.a = smoothstep(0.02, 0.39, pace)
		rubber[i].set_shader_parameter("travel", fposmod(distance / 7.0, 1.0))
		rubber[i].set_shader_parameter("load", load)
		rubber[i].set_shader_parameter("dirt", dirt[i])
		var foot := tire.to_global(Vector2(side * 20, 98 - load * 6))
		motion.set_shader_parameter("left_patch" if i == 0 else "right_patch", foot / get_viewport().get_visible_rect().size)
		motion.set_shader_parameter("left_load" if i == 0 else "right_load", load)
	_steer(shade)
	motion.set_shader_parameter("speed", pace)
	motion.set_shader_parameter("steer", turn)
	motion.set_shader_parameter("braking", braking)
	lens.set_shader_parameter("clock", t)
	lens.set_shader_parameter("lens_dirt", lens_dirt)
	lens.set_shader_parameter("exposure", 0.975 + 0.007 * sin(t * 9.4) - shade * 0.13 + 0.025 * impact)
