extends RefCounted

# Assemble all solid parts of an object into one indexed surface. For leaves
# the same buffers hold branch UVs and smooth canopy normals.
const MATTE := Vector2(0.89, 0.0)
const STEEL := Vector2(0.40, 0.63)
const CHROME := Vector2(0.21, 0.78)
const PAINT := Vector2(0.235, 0.35)
const GLASS := Vector2(0.115, 0.24)
const RUBBER := Vector2(0.74, 0.0)

var positions := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var attributes := PackedVector2Array()
var edges := PackedVector2Array()
var indices := PackedInt32Array()
var lods := {}


func append_to(mesh: ArrayMesh, material: Material) -> void:
	if indices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = attributes
	if not edges.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = edges
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func point(p: Vector3, normal: Vector3, c: Color, finish: Vector2 = MATTE, emission := 0.0) -> int:
	positions.append(p)
	normals.append(normal)
	colors.append(Color(c, emission * 0.25))
	attributes.append(finish)
	return positions.size() - 1


func join(a: int, b: int, c: int, d: int = -1) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)
	if d >= 0:
		indices.append(c)
		indices.append(d)
		indices.append(a)


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color,
	normal: Vector3, finish := MATTE, emission := 0.0) -> void:
	var i := point(a, normal, col, finish, emission)
	point(b, normal, col, finish, emission)
	point(c, normal, col, finish, emission)
	point(d, normal, col, finish, emission)
	join(i, i+1, i+2, i+3)


func box(center: Vector3, size: Vector3, color: Color, finish := MATTE, emission := 0.0) -> void:
	var axes := [Vector3.RIGHT,Vector3.UP,Vector3.BACK]
	for j in 3:
		var n: Vector3 = axes[j]
		var u: Vector3 = axes[(j+1)%3] * size * 0.5
		var v: Vector3 = axes[(j+2)%3] * size * 0.5
		for side in [-1.0, 1.0]:
			var f: Vector3 = center + size * n * side * 0.5
			face(f-u-v, f-u+v, f+u+v, f+u-v, color, n * side, finish, emission)


func tube(a: Vector3, b: Vector3, r0: float, r1: float, color: Color,
	sides := 7, finish := MATTE, caps := false, tint := 0.0) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var first := positions.size()
	for i in sides:
		var angle := TAU * i / sides
		var n := u * cos(angle) + v * sin(angle)
		var c := color * (1.0 + sin(i * 7.6) * tint)
		point(a + n*r0, n, c, finish)
		point(b + n*r1, n, c, finish)
		var j := first + i * 2
		var k := first + ((i+1)%sides)*2
		join(j, j+1, k+1, k)
	if caps:
		disk(a, -axis, r0, color, sides, finish)
		disk(b, axis, r1, color, sides, finish)


func disk(center: Vector3, axis: Vector3, radius: float, color: Color,
	sides := 12, finish := MATTE, emission := 0.0) -> void:
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var mid := point(center, axis, color, finish, emission)
	for i in sides:
		var angle := TAU * i / sides
		point(center + (u*cos(angle) + v*sin(angle))*radius, axis, color, finish, emission)
		join(mid, mid+1+(i+1)%sides, mid+1+i)
