extends RefCounted

# Static scenery and cars share one indexed surface per finish per batch.
var surfaces := {}
var materials := {}
var frame := Transform3D.IDENTITY


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		finish := "", uv := Rect2(0, 0, 1, 1), bottom := Color.TRANSPARENT) -> void:
	if not surfaces.has(finish):
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		data[Mesh.ARRAY_COLOR] = PackedColorArray()
		data[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		data[Mesh.ARRAY_INDEX] = PackedInt32Array()
		surfaces[finish] = data
	var s: Array = surfaces[finish]
	var i: int = s[Mesh.ARRAY_VERTEX].size()
	s[Mesh.ARRAY_VERTEX].append_array([frame * a, frame * b, frame * c, frame * d])
	if bottom.a == 0:
		bottom = tint
	s[Mesh.ARRAY_COLOR].append_array([tint, tint, bottom, bottom])
	s[Mesh.ARRAY_TEX_UV].append_array([uv.position, Vector2(uv.end.x, uv.position.y),
			uv.end, Vector2(uv.position.x, uv.end.y)])
	s[Mesh.ARRAY_INDEX].append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func box(center: Vector3, size: Vector3, tint: Color) -> void:
	var h := size * 0.5
	var a := center + Vector3(-h.x, h.y, h.z)
	var b := a + Vector3.RIGHT * size.x
	var c := b + Vector3.FORWARD * size.z
	var d := a + Vector3.FORWARD * size.z
	var v := Vector3.DOWN * size.y
	quad(d, c, b, a, tint.lightened(0.14))
	quad(a, b, b + v, a + v, tint)
	quad(c, d, d + v, c + v, tint.darkened(0.08))
	quad(b, c, c + v, b + v, tint.darkened(0.19))
	quad(d, a, a + v, d + v, tint.darkened(0.12))
	quad(a + v, b + v, c + v, d + v, tint.darkened(0.48))


func beam(a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK).normalized() * radius
	var y := axis.cross(x)
	quad(a - x, b - x, b + x, a + x, tint)
	quad(a - y, b - y, b + y, a + y, tint.darkened(0.22))


func finish_material(key: String) -> Material:
	if materials.has(key):
		return materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if key != "":
		mat.albedo_texture = load("res://art/%s.png" % key)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if key.begins_with("elm"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.39
	elif key in ["net", "shade", "glint"]:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if key == "glint":
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	materials[key] = mat
	return mat


func bake() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[key])
		mesh.surface_set_material(mesh.get_surface_count() - 1, finish_material(key))
	surfaces.clear()
	return mesh


func emit(parent: Node3D) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = bake()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
