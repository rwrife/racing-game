extends Node3D

const Geometry = preload("res://geometry.gd")
const UP := Vector3.UP
const WHITE := Color.WHITE
const STEEL := Color("766f6b")
const CONCRETE := Color("b9aea2")
const DARK := Color("35323b")

# x, elevation, z, heading in degrees, Bezier handle length
const ROUTE := [
	[0, 0, 0, 0, 78], [0, 2, -330, 0, 108], [0, 6, -640, 0, 84],
	[-26, 5, -820, -9, 60], [-53, 3, -1020, 0, 55], [-22, 3, -1070, 70, 21],
	[30, 2, -1103, 15, 24], [65, 1, -1190, 42, 42], [207, -1, -1250, 90, 55],
	[767, -3, -1250, 90, 172], [922, -3, -1150, 153, 66], [958, -2, -955, 180, 88],
	[878, 4, -808, 225, 63], [758, 8, -618, 188, 80], [760, 7, -368, 180, 76],
	[635, 4, -200, 245, 75], [435, 3, -25, 203, 86], [348, 1, 218, 228, 84],
	[141, 0, 324, 275, 74], [0, 0, 164, 360, 82]
]

var length: float
var markers := PackedFloat32Array()
var bridges := PackedFloat32Array()
var lamps: Array[StandardMaterial3D] = []
var frames: Array[Transform3D] = []
var step: float
var g := Geometry.new()
var rng := RandomNumberGenerator.new()


func build() -> void:
	rng.seed = 96
	var path := Curve3D.new()
	path.bake_interval = 0.8
	for p in ROUTE + [ROUTE[0]]:
		var handle: Vector3 = Vector3.FORWARD.rotated(UP, -deg_to_rad(p[3])) * p[4]
		path.add_point(Vector3(p[0], p[1], p[2]), -handle, handle)
	length = path.get_baked_length()
	for i in ROUTE.size():
		markers.append(path.get_closest_offset(path.get_point_position(i)))
	bridges = [207.0, 372.0, 966.0, markers[8]+420, markers[12]+155, markers[15]+70, length-120]
	var count := ceili(length / 2.0)
	step = length / count
	for i in count:
		var s := step * i
		var pos := path.sample_baked(s, true)
		var ahead := path.sample_baked(fposmod(s + 2, length), true)
		var behind := path.sample_baked(fposmod(s - 2, length), true)
		frames.append(Transform3D(Basis.looking_at(ahead - behind), pos))
	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://road.gdshader")
	asphalt.set_shader_parameter("aggregate", preload("res://art/aggregate.png"))
	g.materials["road"] = asphalt
	var gravel := ShaderMaterial.new()
	gravel.shader = preload("res://gravel.gdshader")
	gravel.set_shader_parameter("aggregate", preload("res://art/aggregate.png"))
	g.materials["gravel"] = gravel
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://grass.gdshader")
	grass.set_shader_parameter("aggregate", preload("res://art/aggregate.png"))
	g.materials["grass"] = grass
	for i in count:
		_segment(i, frames[i], frames[(i + 1) % count])
		if (i + 1) % 80 == 0 or i == count - 1:
			g.emit(self)
	_landmarks()


func pose(distance: float) -> Transform3D:
	var t := fposmod(distance, length) / step
	var i := int(t) % frames.size()
	return frames[i].interpolate_with(frames[(i + 1) % frames.size()], t - floorf(t))


func bend(s: float) -> float:
	return -pose(s - 12).basis.z.signed_angle_to(pose(s + 12).basis.z, UP) / 24.0


# Negative is raised kerb, positive is loose verge, zero is paved.
func surface(s: float, offset: float) -> float:
	var edge := absf(offset) - 6.0
	if edge <= -0.15:
		return 0.0
	var curve := bend(s) * signf(offset)
	if curve > 0.0035 and edge < 1.12:
		return -smoothstep(-0.15, 0.15, edge)
	var paved := curve < -0.002 or (offset > 0 and s > 684 and s < 905)
	if paved and edge < 2.85:
		return 0.0
	if offset > 0 and s > markers[8] - 55 and s < markers[9]:
		return 0.0
	return smoothstep(-0.15, 0.22, edge)


func wall(s: float) -> float:
	s = fposmod(s, length)
	var runoff := smoothstep(580, 750, s) * (1.0 - smoothstep(markers[7], markers[8], s))
	var outer := smoothstep(markers[9] - 120, markers[9], s) * (1.0 - smoothstep(length - 480, length - 150, s))
	return 9.1 + 5.0 * runoff + 4.0 * outer


func shadow_at(s: float) -> float:
	var shade := 0.0
	for bridge in bridges:
		shade = maxf(shade, 1.0 - absf(s - bridge) / 6.0)
	var forest := maxf(1.0 - smoothstep(230, 325, s), smoothstep(markers[16], markers[16]+60, s))
	forest = maxf(forest, smoothstep(markers[11], markers[11]+65, s) * (1-smoothstep(markers[13]-70, markers[13], s)))
	return maxf(shade, forest * (0.44 + 0.23 * sin(s * 0.145) + 0.14 * cos(s * 0.41)))


func _road_data(s: float) -> Color:
	var curve := bend(s)
	var line := clampf(195 * curve - 100 * bend(s + 52), -3.7, 3.7)
	var load := clampf(absf(curve) * 148 + absf(bend(s + 42)) * 68, 0.02, 1.0)
	return Color(0.5 + line * 0.1, load, shadow_at(s))


func _segment(i: int, a: Transform3D, b: Transform3D) -> void:
	var s := i * step
	g.frame = Transform3D.IDENTITY
	var x := a.basis.x
	var u := b.basis.x
	var p := a.origin
	var q := b.origin
	g.quad(p - x * 6, p + x * 6, q + u * 6, q - u * 6, _road_data(s),
			"road", Rect2(-6, s, 12, step), _road_data(s + step))
	var pit := s > markers[8] - 55 and s < markers[9]
	var stadium := s > 685 and s < markers[8] - 55
	var woods := s < 320 or s > markers[11] and s < markers[13] or s > markers[16]
	var curve := bend(s)
	var w := wall(s)
	var next := wall(s + step)
	for side: float in [-1.0, 1.0]:
		var v := x * side
		var z := u * side
		var left := side < 0
		var edge := p + v * 6
		var end := q + z * 6
		var base := p + v * w
		var tip := q + z * next
		var kerb := curve * side > 0.0035
		var apron := curve * side < -0.002 or (not left and s > 684 and s < 905)
		var gravel := (stadium and not kerb or apron) and not (pit and not left)
		if gravel:
			g.quad(edge, end, tip, base, WHITE, "gravel", Rect2(s,0,step,w-6))
		elif pit and not left:
			g.quad(edge, end, tip, base, Color("938e8b"), "turf", Rect2(s/9,0,step/9,(w-6)/9))
		else:
			g.quad(edge, end, tip, base, WHITE, "grass", Rect2(s,0,step,w-6))
		if kerb or apron:
			var top := UP * (0.077 if kerb else 0.015)
			var width := 0.89 if kerb else 2.85
			var paint := Color("d4574b") if i % 2 == 0 else Color("ffefd6")
			if not kerb:
				paint = Color("68b6a8")
			else:
				paint = paint.darkened(0.09 * absf(sin(s * 0.57)))
				g.quad(edge + v * width + top, end + z * width + top, end + z * 1.12,
						edge + v * 1.12, paint.darkened(0.24), "turf", Rect2(s/4,0,step/4,0.08))
				g.quad(edge + UP * 0.008, edge + v * width + top, edge + v * width,
						edge, paint.darkened(0.29))
				for j in 3:
					var along := fposmod(s * 0.73 + j * 0.39, 0.91)
					var across := 0.13 + 0.27 * absf(sin(s*1.83+j*0.75))
					var scuff := edge.lerp(end, along) + v * across + UP * (0.013 + 0.078 * across)
					var dust := Vector3.UP * 0.004 + v * 0.051
					var run := (end-edge) * 0.068
					g.quad(scuff, scuff+run, scuff+run+dust*0.4, scuff+dust, paint.darkened(0.41))
			g.quad(edge + UP * 0.008, end + UP * 0.008, end + z * width + top,
					edge + v * width + top, paint.lightened(0.09), "turf",
					Rect2(s / 7, 0, step / 7, width / 7), paint)
		var high := UP * (1.14 if stadium or pit else 0.91)
		if stadium or (pit and not left):
			var panel := CONCRETE
			if s < markers[4] and left:
				panel = Color("9c4237") if i % 4 < 2 else Color("c8cbbb")
			g.quad(base + high, tip + high, tip, base, panel.lightened(0.18), "cement",
					Rect2(i % 6 / 6.0, 0, 1.0/6.0, 1), panel.darkened(0.1))
		else:
			g.quad(base + high, tip + high, tip, base, WHITE, "rail", Rect2(0, 0, 0.5, 1))
		if (not woods or not left) and not (left and s > markers[9] - 140 and s < markers[10]):
			var fence := UP * (5.4 if stadium or s > 365 and s < 700 else 3.95)
			var uv := Rect2(i % 2 * 0.5, 0, 0.5, 1)
			g.quad(base + fence, tip + fence, tip + high, base + high, WHITE, "net", uv)
			g.quad(base + fence + UP * 0.6 - v * 0.38, tip + fence + UP * 0.6 - z * 0.38,
					tip + fence, base + fence, WHITE, "net", Rect2(uv.position.x, 0, 0.5, 0.19))
		var hill := _hill(s)
		var far := base + v * 22 + UP * hill
		var far_end := tip + z * 22 + UP * _hill(s + step)
		g.quad(base, tip, far_end, far, WHITE, "grass", Rect2(s,w-6,step,22))
		g.quad(far, far_end, far_end + z * 22 - UP * 7, far + v * 22 - UP * 7, Color("5e5b35"))
		if (not pit or left) and (not stadium or s > markers[6]):
			var depth := 9
			var canopy := 6.0 + 2.9 * sin(s * 0.025 + side) + 1.7 * cos(s * 0.057)
			g.quad(far + v * depth + UP * canopy, far_end + z * depth + UP * canopy,
					far_end + z * depth - UP * 2, far + v * depth - UP * 2,
					WHITE, "elm_ridge", Rect2(s / 92, 0.10, step / 92, 0.85))
		var treeline := 0.21 + 0.16 * sin(0.062 * s + side * 1.5)
		var grandstand := (side > 0 and s > markers[15]+115 and s < markers[15]+290) or (
				left and ((s > markers[9]+50 and s < markers[9]+255) or (s > markers[14]+45 and s < markers[14]+235)))
		var pit_exit := pit and left and s > markers[9] - 125
		var hedge := not pit and not stadium and not woods and not grandstand
		if hedge and sin(s * 0.096 + side) < 0.46:
			var bush := base + v * 3.2 - UP * 0.63
			var spread := a.basis.z * 3.0 + v * cos(s)
			var height := UP * (2.8 + 0.7 * sin(s * 0.27))
			g.quad(bush-spread+height, bush+spread+height, bush+spread, bush-spread, Color("c1bc97"), "elm1")
		if not grandstand and (woods or pit_exit or (hedge and rng.randf() < treeline)):
			var count := 3 if woods else rng.randi_range(1, 5)
			for k in count:
				var dist := rng.randf_range(2.9, 17.0) if woods else rng.randf_range(14, 28)
				var at := base + v * dist + UP * (hill * minf(1, dist / 22.0) - rng.randf_range(1.7, 4.0))
				var h := rng.randf_range(4.5, 15) + (5.0 if woods else 0.0)
				if woods and k == 2:
					at = base + v * 1.6 - UP
					h = rng.randf_range(2.5, 7)
				var branch := Vector3.RIGHT.rotated(UP, rng.randf_range(-PI, PI)) * h * rng.randf_range(0.28, 0.56)
				var tone := WHITE.darkened(rng.randf_range(0, 0.38))
				for axis in [branch, branch.cross(UP)]:
					g.quad(at - axis + UP * h, at + axis + UP * h, at + axis, at - axis,
							tone, "elm%d" % ((i + k) % 2))
		if (i + (7 if left else 0)) % 28 == 0 and not woods:
			var foot := base + v * 1.8
			g.beam(foot, foot + UP * 10, 0.09, STEEL)
			g.beam(foot + UP * 10, foot + UP * 10.7 - v * 2, 0.085, DARK)
			g.box(foot + UP * 10.7 - v * 2, Vector3(0.54, 0.22, 0.66), DARK)
	if i % 6 == 0 and (s < 215 or pit):
		g.frame = a
		var lane := 2.75 if i % 12 == 0 else -2.75
		var paint := WHITE.darkened(0.025 + 0.1 * absf(sin(s)))
		g.quad(Vector3(lane-1.15,0.013,-0.07), Vector3(lane+1.15,0.013,-0.07),
				Vector3(lane+1.15,0.013,0.07), Vector3(lane-1.15,0.013,0.07), paint, "turf", Rect2(0,s/3,0.5,0.04))
		for sign_x: float in [-1.1, 1.1]:
			var at := Vector3(lane + sign_x, 0.013, 0.07)
			var half := Vector3.RIGHT * 0.055
			g.quad(at-half, at+half, at+half+Vector3.BACK, at-half+Vector3.BACK, paint, "turf",
					Rect2(0,s/3,0.04,0.3))


func _hill(s: float) -> float:
	var flat := smoothstep(650, 780, s) * (1.0 - smoothstep(markers[9], markers[9] + 135, s))
	return lerpf(4.1 + 2.9 * sin(s * 0.013) + 0.8 * cos(s * 0.039), 0.4, flat)


func _bridge(s: float, ad: int) -> void:
	g.frame = pose(s)
	var x := wall(s) + 1.1
	for side in [-x, x]:
		g.box(Vector3(side, 3, 0), Vector3(0.45, 6, 1.3), STEEL)
		g.box(Vector3(side, 1, 0), Vector3(1, 2, 2), DARK)
	g.box(Vector3(0, 6.35, 0), Vector3(x * 2 + 1.2, 2.65, 1.35), STEEL)
	g.quad(Vector3(-x, 7.63, 0.69), Vector3(x, 7.63, 0.69),
			Vector3(x, 5.1, 0.69), Vector3(-x, 5.1, 0.69), WHITE, "mark%d" % ad)
	g.box(Vector3(0, 4.78, 0), Vector3(2.5, 0.48, 0.52), DARK)
	for j in range(-2, 3):
		g.box(Vector3(j * 0.46, 4.78, 0.29), Vector3(0.22, 0.24, 0.1), Color("51bc89"))
	g.emit(self)


# Painted chequered line and grid boxes behind it, plus the gantry that holds the start lights.
func _grid() -> void:
	g.frame = pose(0.0)
	for row in 2:
		for col in 20:
			var tint := WHITE if (row + col) % 2 == 0 else Color("16161c")
			g.box(Vector3(-5.7 + 0.6 * col, 0.04, -0.3 + 0.6 * row), Vector3(0.6, 0.06, 0.6), tint)
	for slot in 10:
		var z := 3.6 + 8.0 * (slot >> 1) + 4.0 * (slot & 1)  # mirrors Race.slot_distance
		var x := 2.1 if slot & 1 else -2.1
		g.box(Vector3(x, 0.04, z + 0.2), Vector3(2.6, 0.06, 0.18), WHITE)
		g.box(Vector3(x - 1.2, 0.04, z - 0.5), Vector3(0.18, 0.06, 1.4), WHITE)
		g.box(Vector3(x + 1.2, 0.04, z - 0.5), Vector3(0.18, 0.06, 1.4), WHITE)
	var x := wall(0.0) + 1.1
	for side in [-x, x]:
		g.box(Vector3(side, 3.5, 0), Vector3(0.5, 7, 0.9), STEEL)
	g.box(Vector3(0, 7.3, 0), Vector3(x * 2 + 0.6, 1.9, 1.0), STEEL)
	g.box(Vector3(0, 6.3, 0), Vector3(x * 2, 0.3, 0.8), DARK)
	for lamp_x in [-3.0, 0.0, 3.0]:
		g.box(Vector3(lamp_x, 7.3, 0.52), Vector3(1.9, 1.5, 0.12), DARK)
	g.emit(self)
	var frame := pose(0.0)
	for lamp_x in [-3.0, 0.0, 3.0]:
		var light := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.3, 1.3)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("2a2230")
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material = mat
		light.mesh = quad
		add_child(light)
		light.transform = frame * Transform3D(Basis.IDENTITY, Vector3(lamp_x, 7.3, 0.6))
		lamps.append(mat)


# Lights the gantry: `lit` lamps in `colour`, the rest dark.
func set_lamps(lit: int, colour: Color) -> void:
	for i in lamps.size():
		lamps[i].albedo_color = colour if i < lit else Color("2a2230")


func _stands(start: float, count: int, side: float, roof: bool) -> void:
	for i in count:
		var s := start + 12.0 * i
		g.frame = pose(s)
		var x := side * (wall(s) + 6)
		var back := x + side * 19
		g.box(Vector3(x, 1.25, 0), Vector3(1, 2.5, 12.2), CONCRETE)
		var crowd := WHITE.darkened(0.12 * absf(cos(s * 0.18)))
		g.quad(Vector3(back, 11, -6.25), Vector3(back, 11, 6.25), Vector3(x, 2.5, 6.25),
				Vector3(x, 2.5, -6.25), crowd, "terrace", Rect2(i*0.38, 0, 0.38, 1.25), crowd.darkened(0.1))
		g.box(Vector3(back, 5.75, 0), Vector3(0.5, 11.5, 12.6), STEEL)
		g.box(Vector3(x, 2.49, 0), Vector3(2, 0.26, 12.2), WHITE)
		g.beam(Vector3(x, 2.6, -5.8), Vector3(back, 11.15, -5.8), 0.37, CONCRETE)
		for post in [-5.5, 0, 5.5]:
			g.box(Vector3(x - side * 0.48, 3.22, post), Vector3(0.13, 1.22, 0.13), STEEL)
		g.box(Vector3(x - side * 0.48, 3.83, 0), Vector3(0.1, 0.11, 12.2), STEEL)
		if i % 4 == 1:
			g.box(Vector3(x+side*7.0,5.47,0), Vector3(3,1.3,3.5), DARK)
			g.box(Vector3(x+side*7.0,6.24,0), Vector3(3.4,0.24,3.9), CONCRETE)
		if i % 3 == 0 and not roof:
			var pole := Vector3(back, 16 + 0.8 * sin(s), -4)
			g.beam(pole - UP*6, pole, 0.08, STEEL)
			var color: Color = [Color("b44638"), WHITE, Color("334472")][(i / 3) % 3]
			var end := pole + Vector3(0.65, -0.42, -2.25)
			g.quad(pole, end, end - UP*1.25, pole - UP*1.32, color, "", Rect2(), color.darkened(0.27))
		for k in range(1, 4):
			var mid := Vector3(lerpf(x, back, k * 0.25), 2.78 + k * 2.125, 0)
			g.box(mid, Vector3(0.15, 0.35, 12.5), STEEL)
		if roof and (count < 14 or i < count - 7):
			g.box(Vector3(back, 13.15, 5.8), Vector3(0.48, 5.8, 0.52), DARK)
			g.box(Vector3(x + side * 12, 16, 0), Vector3(20, 0.72, 12.2), STEEL)
			g.beam(Vector3(back, 11.5, 5.8), Vector3(x + side * 5, 16, 5.8), 0.24, DARK)
			g.box(Vector3(x + side * 1.9, 15.97, 0), Vector3(0.3, 1.35, 12.1), CONCRETE)
			g.box(Vector3(x + side * 1.9, 15.6, 0), Vector3(1.9, 0.14, 12.1), DARK)
			for lamp in [-4, -1, 2, 5]:
				g.box(Vector3(x + side * 1.91, 15.42, lamp), Vector3(0.42, 0.22, 1.2), WHITE)
		elif i % 5 == 0:
			g.box(Vector3(back, 12.5, 0), Vector3(3.5, 2.6, 6.6), CONCRETE)
			g.box(Vector3(back - 1.77 * side, 12.9, 0), Vector3(0.09, 1.2, 6.3), DARK)
			g.box(Vector3(back, 14, 0), Vector3(5, 0.45, 7.4), STEEL)
	g.emit(self)


func _pits() -> void:
	g.frame = pose(markers[8] + 255)
	for i in range(-14, 15):
		var z := i * 15.0
		g.box(Vector3(22, 4.8, z), Vector3(15, 9.6, 15), CONCRETE)
		if i in [-11, -10, -9, 7, 8, 9, 10]:
			g.box(Vector3(19, 12.1, z), Vector3(8.1, 5.1, 15), CONCRETE)
			g.box(Vector3(14.86, 13.1, z), Vector3(0.44, 2.1, 14.8), Color("544f54"))
			g.box(Vector3(17.6, 14.65, z), Vector3(9, 0.45, 15), WHITE)
			g.box(Vector3(14.42, 12.2, z-7.3), Vector3(0.6, 4.6, 0.45), STEEL)
		var stories := [2.0, 6.2, 9.2]
		if i in range(-6, 4):
			stories.append(12.3)
			g.box(Vector3(19, 13.5, z), Vector3(11.8, 1.23, 15), CONCRETE)
		for floor_y in stories:
			g.box(Vector3(14.41, floor_y, z), Vector3(0.26, 2.3, 14.7), Color("3e3d46"))
			g.box(Vector3(13.8, floor_y + 1.45, z), Vector3(3.2, 0.53, 15), Color("dcd5cc"))
		for post in [-5, 0, 5]:
			g.box(Vector3(14, 5, z + post), Vector3(0.44, 10, 0.25), STEEL)
			g.box(Vector3(13.87, 1.14, z + post), Vector3(0.55, 2.3, 0.35), Color("9d382c"))
		g.box(Vector3(12.24, 5.65, z), Vector3(0.13, 0.15, 15.0), STEEL)
		g.box(Vector3(12.24, 6.16, z), Vector3(0.13, 0.09, 15.0), STEEL)
		for post in range(-7, 8, 2):
			g.box(Vector3(12.24, 5.64, z + post), Vector3(0.11, 1.12, 0.11), STEEL)
		g.quad(Vector3(12.12, 8.26, z - 7.35), Vector3(12.12, 8.26, z + 7.35),
				Vector3(12.12, 7.07, z + 7.35), Vector3(12.12, 7.07, z - 7.35),
				WHITE, "mark%d" % (posmod(i, 3) + 2))
		if i % 3 == 0:
			var top: float = stories.back() + 2.6
			g.box(Vector3(16.1, top, z), Vector3(0.23, 3.9, 0.23), DARK)
			g.box(Vector3(16.1, top + 1.58, z + 1.25), Vector3(0.1, 1.4, 2.5), Color("bb3734"))
		if i % 4 == 0:
			g.box(Vector3(10.66, 1.96, z), Vector3(1.93, 0.78, 7.9), DARK)
			g.box(Vector3(10.66, 2.41, z), Vector3(2, 0.15, 8.1), WHITE)
			for post in [-3.7, 0, 3.7]:
				g.box(Vector3(10.7, 1.1, z+post), Vector3(0.25, 2.2, 0.25), DARK)
		g.quad(Vector3(9, 1.07, z - 6), Vector3(9, 1.07, z + 6), Vector3(9, 0.1, z + 6),
				Vector3(9, 0.1, z - 6), WHITE, "mark%d" % (i % 3 + 3))
	g.box(Vector3(18, 16, -235), Vector3(4, 32, 5), DARK)
	for i in 19:
		g.box(Vector3(18, 8 + i * 1.15, -232.4), Vector3(2.1, 0.56, 0.2), Color("aea077"))
	g.box(Vector3(18, 33, -235), Vector3(5, 4, 6), Color("942532"))
	g.emit(self)


func _ferris() -> void:
	g.frame = Transform3D(Basis(UP, -0.46), Vector3(-23, 34, -1270))
	var red := Color("863436")
	for side in [-1.0, 1.0]:
		for x in [-13, 13]:
			g.beam(Vector3(x, -35, side * 5), Vector3(0, 0, side * 3), 0.93, red)
		var hub := Vector3(0, 0, side * 2.6)
		for i in 48:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 48)
			var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i+1) / 48)
			for radius in [24, 26]:
				g.beam(hub + a * radius, hub + b * radius, 0.17, STEEL)
			g.beam(hub, hub + a * 26, 0.088, STEEL)
			g.beam(hub + a * 26, hub + b * 24, 0.14, red)
			g.beam(hub + a * 8, hub + b * 8, 0.18, DARK)
			g.beam(hub + a * 18, hub + b * 18, 0.12, DARK)
			g.beam(hub + a * 24, hub + b * 8, 0.085, DARK)
			if side > 0:
				g.box(a * 26, Vector3(2.15, 1.9, 4.8), red if i % 3 else DARK)
	g.box(Vector3.ZERO, Vector3(6, 6, 7), red)
	g.emit(self)


func _landmarks() -> void:
	var sponsors := [6, 1, 4, 2, 5, 4, 3]
	for i in bridges.size():
		_bridge(bridges[i], sponsors[i])
	_stands(756, 21, -1, false)
	_stands(markers[5] + 12, 5, 1, false)
	_stands(markers[7] - 32, 9, -1, true)
	_stands(markers[7] + 22, 7, 1, false)
	_stands(markers[8] + 8, 36, -1, true)
	_stands(markers[9] + 68, 13, -1, false)
	_stands(markers[14] + 65, 12, -1, true)
	_stands(markers[15] + 146, 9, 1, false)
	_grid()
	_pits()
	_ferris()
	for s in [380, 647, 1232, 1889, 2105, 3372]:
		g.frame = pose(s)
		var side := -1.0 if s in [380, 1232, 1889, 3372] else 1.0
		var x := side * (wall(s) + 3.4)
		g.box(Vector3(x,1.9,0),Vector3(4.3,3.8,7.2),CONCRETE)
		g.box(Vector3(x,4.7,0),Vector3(4.25,1.9,7.1),Color("373641"))
		g.box(Vector3(x,5.78,0),Vector3(5.4,0.24,8.1),WHITE)
		for dx in [-2,0,2]:
			g.box(Vector3(x+dx,4.73,3.56),Vector3(0.15,2.0,0.13),CONCRETE)
		for j in range(-3,4):
			g.box(Vector3(x-2.18*side,4.73,j),Vector3(0.15,2.0,0.14),CONCRETE)
		g.box(Vector3(x,3.42,3.66),Vector3(4.24,0.77,0.23),Color("ac4434"))
		g.beam(Vector3(x,5.6,2.1),Vector3(x,9,2.1),0.05,DARK)
		g.emit(self)
	for s in [458, 894, 1132, 1350, 2060, 2735, 3450]:
		g.frame = pose(s)
		var side := -1.0 if s in [894,1132,2060,3450] else 1.0
		var foot := Vector3(side * (wall(s) + 9), 0, 0)
		var boom := Vector3(side * 7.5, 26, -5.0)
		var head := foot + boom
		g.box(foot + UP, Vector3(4.0, 2.65, 5), Color("b57830"))
		for offset in [-0.52, 0.52]:
			g.beam(foot + Vector3.RIGHT * offset, head + Vector3.RIGHT * offset, 0.13, STEEL)
		for k in 16:
			var r := Vector3.RIGHT * (0.52 if k%2 == 0 else -0.52)
			g.beam(foot + boom * (k / 16.0) + r, foot + boom * ((k+1) / 16.0) - r, 0.098, DARK)
		g.box(head, Vector3(2.6, 1.66, 1.9), DARK)
		g.beam(head, foot + Vector3(0, 1, 7), 0.045, DARK)
		g.emit(self)
	for s in [560, 1204, 1332, 2017, 3250, 3440, 3835]:
		g.frame = pose(s)
		var side := -1.0 if s in [560, 2017, 3440] else 1.0
		var x := side * (wall(s) + 2)
		g.box(Vector3(x, 2.2, 0), Vector3(0.6, 4.4, 13), STEEL)
		g.quad(Vector3(x-side*0.31, 4.09, -6.4*side), Vector3(x-side*0.31, 4.09, 6.4*side),
				Vector3(x-side*0.31, 1.9, 6.4*side), Vector3(x-side*0.31, 1.9, -6.4*side),
				WHITE, "mark%d" % (int(s/20)%6))
		g.emit(self)
	for s in [292, 532, 934, 1650, 2420, 3320]:
		g.frame = pose(s)
		g.box(Vector3(15, 2.4, 0), Vector3(7, 4.8, 11), CONCRETE)
		g.box(Vector3(15, 5.8, 0), Vector3(7.5, 2, 12), DARK)
		g.box(Vector3(15, 7.1, 0), Vector3(8, 0.6, 13), STEEL)
		g.emit(self)
	for i in 14:
		var s := markers[5] + i * 10
		g.frame = pose(s)
		var x := wall(s) + 0.1
		g.quad(Vector3(x, 3.8, -5), Vector3(x, 3.8, 5), Vector3(x, 1.9, 5),
				Vector3(x, 1.9, -5), WHITE, "mark%d" % (4 + i % 2))
	g.emit(self)
