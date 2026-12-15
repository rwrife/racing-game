extends RefCounted

const Geometry = preload("res://geometry.gd")
const CARBON := Color("17141d")
const ALLOY := Color("958983")
const BLACK := Color("090814")
const WHITE := Color("ece9dc")
const PAINT := ["e0bb51", "2e9ab4", "d5432d", "edece1", "425080", "419579", "b63147", "e58c25"]
var g := Geometry.new()


func build(index: int) -> ArrayMesh:
	var paint := Color(PAINT[index % PAINT.size()])
	var wing := Color("242035") if index % 2 == 0 else paint.darkened(0.56)
	_shadow(0, 0, 2.23, 4.65, 0.82)
	_shadow(0, 1.52, 1.51, 1.36, 0.9)
	g.box(Vector3(0, 0.126, 0.1), Vector3(1.48, 0.09, 2.65), BLACK)
	# Cross sections of nose, sidepods and tapered engine cover.
	_shell([[-2.22, 0.11, 0.19], [-1.56, 0.16, 0.33], [-0.66, 0.31, 0.51],
			[0.12, 0.36, 0.56], [1.44, 0.21, 0.43]], paint)
	_shell([[-0.48, 0.59, 0.32], [-0.32, 0.75, 0.42], [0.53, 0.73, 0.38],
			[1.29, 0.32, 0.24]], WHITE if index % 2 == 0 else paint)
	_shell([[0.07, 0.25, 0.51], [0.28, 0.19, 1.01], [0.52, 0.21, 0.96],
			[1.62, 0.13, 0.39]], WHITE if index % 3 == 0 else paint)
	g.box(Vector3(0, 0.87, 0.245), Vector3(0.21, 0.145, 0.08), BLACK)
	g.box(Vector3(0, 1.021, 0.34), Vector3(0.11, 0.062, 0.15), CARBON)
	g.box(Vector3(0, 0.627, -0.12), Vector3(0.275, 0.245, 0.3), Color("e6af40"))
	g.box(Vector3(0, 0.65, -0.245), Vector3(0.286, 0.096, 0.083), CARBON)
	g.box(Vector3(0, 0.16, -2.075), Vector3(1.88, 0.06, 0.32), CARBON)
	g.box(Vector3(0, 0.223, -1.932), Vector3(1.86, 0.04, 0.125), paint)
	g.box(Vector3(0, 0.195, -2.198), Vector3(1.86, 0.017, 0.042), WHITE)
	g.box(Vector3(0, 0.31, 1.53), Vector3(0.29, 0.32, 0.63), CARBON)
	g.box(Vector3(0, 0.147, 1.79), Vector3(1.14, 0.062, 0.39), BLACK)
	g.box(Vector3(0, 0.065, 1.93), Vector3(1.11, 0.022, 0.044), CARBON)
	g.box(Vector3(0, 0.927, 1.81), Vector3(1.23, 0.159, 0.29), wing)
	g.box(Vector3(0, 0.77, 1.685), Vector3(1.23, 0.052, 0.32), ALLOY)
	g.box(Vector3(0, 0.454, 1.821), Vector3(1.19, 0.054, 0.24), wing)
	g.box(Vector3(0, 0.515, 1.777), Vector3(1.17, 0.024, 0.14), paint)
	g.box(Vector3(0, 1.015, 1.953), Vector3(1.235, 0.022, 0.017), WHITE)
	g.quad(Vector3(-0.599, 1.007, 1.96), Vector3(0.599, 1.007, 1.96),
			Vector3(0.599, 0.856, 1.96), Vector3(-0.599, 0.856, 1.96),
			Color.WHITE, "mark%d" % ((index + 3) % 6))
	for side: float in [-1.0, 1.0]:
		g.box(Vector3(side * 0.59, 0.718, 1.78), Vector3(0.041, 0.585, 0.41), wing)
		g.box(Vector3(side * 0.911, 0.22, -2.086), Vector3(0.049, 0.22, 0.46), CARBON)
		g.box(Vector3(side * 0.911, 0.304, -2.086), Vector3(0.054, 0.024, 0.45), paint)
		for dx in [0.16, 0.36, 0.54]:
			g.box(Vector3(side * dx, 0.135, 1.79), Vector3(0.025, 0.13, 0.32), CARBON)
		g.box(Vector3(side * 0.156, 0.305, 1.795), Vector3(0.038, 0.22, 0.12), ALLOY)
		g.box(Vector3(side * 0.215, 0.34, 1.864), Vector3(0.1, 0.082, 0.11), ALLOY)
		g.box(Vector3(side * 0.215, 0.34, 1.925), Vector3(0.065, 0.048, 0.024), BLACK)
		g.beam(Vector3(0.08 * side, 0.39, 1.91), Vector3(0.662 * side, 0.177, 1.535), 0.022, ALLOY)
		g.beam(Vector3(0.08 * side, 0.22, 1.926), Vector3(0.68 * side, 0.389, 1.585), 0.019, CARBON)
		g.beam(Vector3(0.12 * side, 0.177, 1.93), Vector3(0.64 * side, 0.194, 1.59), 0.019, ALLOY)
		var x := 0.751 * side
		g.quad(Vector3(x, 0.337, 0.429), Vector3(x, 0.337, -0.321), Vector3(x, 0.21, -0.321),
				Vector3(x, 0.21, 0.429), Color.WHITE, "mark%d" % ((index + 1) % 6))
		g.beam(Vector3(side*0.31, 0.41, -0.38), Vector3(side*0.41, 0.56, -0.42), 0.021, ALLOY)
		g.box(Vector3(side*0.632,0.385,0.019),Vector3(0.079,0.029,0.787),wing)
		g.box(Vector3(side*0.568,0.424,0.013),Vector3(0.034,0.019,0.822),WHITE)
		g.box(Vector3(side*0.455,0.30,1.06),Vector3(0.127,0.055,0.59),CARBON)
		g.box(Vector3(side*0.636,0.32,0.71),Vector3(0.042,0.078,0.245),wing)
		g.beam(Vector3(0.611*side,0.55,1.64),Vector3(0.611*side,0.814,1.886),0.046,paint)
		g.box(Vector3(side * 0.426, 0.555, -0.424), Vector3(0.142, 0.091, 0.105), paint)
		for z in [-1.418, 1.427]:
			var hub := Vector3(side * 0.819, 0.331, z)
			_tire(hub, 0.394 if z > 0 else 0.319)
			_shadow(hub.x, hub.z, 0.65, 0.91, 1.0)
			_shadow(hub.x, hub.z, 0.34, 0.42, 1.0)
			for height in [0.176, 0.394]:
				var end := hub + Vector3(-side * 0.12, height - 0.319, 0)
				for offset in [-0.34, 0.31]:
					g.beam(Vector3(side * 0.13, height, z + offset), end, 0.023, CARBON)
			g.beam(Vector3(side * 0.151, 0.527, z + 0.22), hub + Vector3.DOWN * 0.133, 0.021, ALLOY)
	g.box(Vector3(0, 0.346, 1.957), Vector3(0.078, 0.067, 0.058), Color("fa5138"))
	g.quad(Vector3(-0.233, 0.585, 2.01), Vector3(0.233, 0.585, 2.01),
			Vector3(0.233, 0.101, 2.01), Vector3(-0.233, 0.101, 2.01), Color(1,1,1,0.46), "glint")
	return g.bake()


func _shadow(x: float, z: float, w: float, h: float, strength: float) -> void:
	var p := Vector3(x, 0.046, z)
	g.quad(p + Vector3(-w, 0, -h), p + Vector3(w, 0, -h), p + Vector3(w, 0, h),
			p + Vector3(-w, 0, h), Color(1, 1, 1, strength), "shade")


func _shell(sections: Array, color: Color) -> void:
	var last := PackedVector3Array()
	for s in sections:
		var ring := PackedVector3Array()
		for i in 21:
			var angle := PI * i / 20.0
			ring.append(Vector3(cos(angle) * s[1], 0.138 + (s[2] - 0.138) * sqrt(sin(angle)), s[0]))
			if not last.is_empty() and i > 0:
				var light := clampf(sin(angle - 0.35), 0.0, 1.0)
				var paint := color.darkened(0.67 - 0.67 * light).lightened(0.57 * pow(light, 13))
				if i <= 3 or i > 17:
					paint = paint.darkened(0.23)
				g.quad(last[i - 1], last[i], ring[i], ring[i - 1], paint)
		last = ring


func _tire(hub: Vector3, width: float) -> void:
	var last := PackedVector3Array()
	var side := signf(hub.x)
	for section in [[-0.5, 0.04], [-0.5, 0.29], [-0.44, 0.327], [-0.32, 0.333],
			[-0.11,0.335], [0.09,0.335], [0.32, 0.333], [0.46, 0.324], [0.5, 0.293],
			[0.51,0.274], [0.51,0.265], [0.5, 0.212], [0.496, 0.187], [0.42, 0.174],
			[0.413, 0.148], [0.37,0.121], [0.4,0.061], [0.53,0.04], [0.53, 0.0]]:
		var ring := PackedVector3Array()
		for i in 25:
			var angle := TAU * i / 24.0
			var radial := Vector3(0, cos(angle), sin(angle))
			var point: Vector3 = hub + Vector3.RIGHT * section[0] * side * width + radial * section[1]
			point.y = maxf(0.002, point.y - 0.013)
			ring.append(point)
			if i > 0 and not last.is_empty():
				var c := BLACK.lightened(0.19 * pow(maxf(0, radial.y), 3.0))
				if section[1] <= 0.212:
					c = ALLOY if section[1] in [0.187,0.148,0.04] else CARBON
				elif section[1] == 0.265:
					c = Color("958267")
				elif section[0] == 0.09:
					c = c.lightened(0.031)
				elif absf(section[0]) > 0.4:
					c = c.lightened(0.045)
				g.quad(last[i - 1], last[i], ring[i], ring[i - 1], c)
		last = ring
