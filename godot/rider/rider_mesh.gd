extends RefCounted
## Each suit cut has two detail levels, shared across the grid.
## Profiles run from top to bottom in the bind pose, with a seam at the front.

const HIPS := 0
const CHEST := 1
const HEAD := 2
const LEFT := 3
const RIGHT := 11
const THIGH := 0
const KNEE := 1
const SHIN := 2
const BOOT := 3
const ARM := 4
const ELBOW := 5
const FOREARM := 6
const HAND := 7
const BONES := 19
const UPPER_LEG := 0.416
const LOWER_LEG := 0.404
const UPPER_ARM := 0.303
const LOWER_ARM := 0.277
const SHOULDER := Vector3(0.190, 0.464, -0.018)
const HIP := Vector3(0.104, 0, 0)

enum Cut { HERO, CLASSIC, CIRCUIT, DENIM, PATROL }
const FIT := [
	Vector3.ONE, Vector3(1.074, 1.05, 1.09), Vector3(.946, 1.022, .94),
	Vector3(1.037, .938, 1.068), Vector3(1.045, 1.02, 1.04),
]
# Surface numbers are shared with leathers.gdshader.
enum Surface {
	LEATHER, PANEL, SHELL, GLASS, RUBBER, SEAM, SPOILER, WAIST, STEEL, GASKET,
	JACKET, SLEEVE, GAUNTLET, PANTS, GREAVE, KNIT, PAD, TRIM, VISOR_RIM,
	GLOVE, FINGER, SEAT, VENT, BACK_PAD,
	SLIDER, CARBON, INSERT, MESH, PIPING, STUD,
}

var _close: bool
var _cut := Cut.HERO
var _fit := Vector3.ONE
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _surface := PackedVector2Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _indices := PackedInt32Array()
var _fingers := PackedInt32Array()
var _open_vertices := PackedVector3Array()
var _open_normals := PackedVector3Array()

static func rest(i: int) -> Vector3:
	if i == HEAD:
		return Vector3(0, 0.642, -0.063)
	if i < LEFT:
		return Vector3.ZERO
	var sign_x := 1.0 if i >= RIGHT else -1.0
	var mirror := Vector3(sign_x, 1, 1)
	match (i - LEFT) % 8:
		THIGH: return HIP * mirror
		KNEE, SHIN: return HIP * mirror + Vector3.DOWN * UPPER_LEG
		BOOT: return HIP * mirror + Vector3.DOWN * (UPPER_LEG + LOWER_LEG)
		ARM: return SHOULDER * mirror
		ELBOW, FOREARM: return SHOULDER * mirror + Vector3.DOWN * UPPER_ARM
		HAND: return SHOULDER * mirror + Vector3.DOWN * (UPPER_ARM + LOWER_ARM)
	return Vector3.ZERO


func build(close: bool, cut := Cut.HERO, fit := Vector3.ZERO) -> ArrayMesh:
	_cut = cut
	_fit = FIT[cut] if fit == Vector3.ZERO else fit
	_close = close
	_body()
	_head()
	for side in [LEFT, RIGHT]:
		_leg(side)
		_arm(side)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _surface
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	var shapes := []
	if not _fingers.is_empty():
		# The uncurled hands use the same vertex layout and skin as the closed
		# gloves. The mesh remains a single draw when both palms are raised.
		var extended := _vertices.duplicate()
		var normals := _normals.duplicate()
		for i in _fingers.size():
			var at := _fingers[i]
			extended[at] = _open_vertices[i]
			normals[at] = _open_normals[i]
		var open := []
		open.resize(Mesh.ARRAY_MAX)
		open[Mesh.ARRAY_VERTEX] = extended
		open[Mesh.ARRAY_NORMAL] = normals
		shapes.append(open)
		mesh.add_blend_shape("OpenGloves")
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh


# A row stores height, half-width, half-depth and offset along Z. Optional fifth
# value bakes local occlusion into folds and the gaps between hard shell pieces.
func _row(row: Array, x: float, z: float) -> Vector3:
	return Vector3(x * row[1], row[0], z * row[2] + row[3])


# Return the actual number of segments. Distant rings are coarser, but
# post-processing still needs to step across the seam vertex at each row.
func _loft(bone: int, finish: int, profile: Array, detail := 20, at := Vector3.ZERO,
		axis := Basis.IDENTITY, arc := PI, power := 1.0) -> int:
	var n := detail if _close else maxi(5, detail / 3)
	if _fit != Vector3.ONE and bone >= LEFT:
		var segment := (bone - LEFT) % 8
		if segment == ARM or segment == THIGH:
			for row in profile:
				var taper := smoothstep(-.29, -.065, row[0]) * .84
				row[1] *= lerpf(1., _fit.x, taper)
				row[2] *= lerpf(1., _fit.z, taper)
	var origin := rest(bone) + at
	var first := _vertices.size()
	var tangents := PackedVector2Array()
	var curve := PackedVector2Array()
	for j in n + 1:
		var a := (float(j) * 2.0 / n - 1.0) * arc
		var x := sin(a)
		var z := cos(a)
		curve.append(Vector2(signf(x) * pow(absf(x), power), signf(z) * pow(absf(z), power)))
		tangents.append(Vector2(z * pow(maxf(0.001, absf(x)), power - 1.0),
				-x * pow(maxf(0.001, absf(z)), power - 1.0)))
	for k in profile.size():
		var row: Array = profile[k]
		var upper: Array = profile[maxi(k - 1, 0)]
		var lower: Array = profile[mini(k + 1, profile.size() - 1)]
		var ao: float = row[4] if row.size() > 4 else 1.0
		var material := Vector2(float(finish), ao)
		var blend_bone := bone
		var blend := 0.0
		var y: float = row[0] + at.y
		if bone == CHEST:
			blend_bone = HIPS
			blend = 1.0 - smoothstep(-0.035, 0.165, y)
		elif bone >= LEFT:
			match (bone - LEFT) % 8:
				ARM, THIGH:
					var arm := (bone - LEFT) % 8 == ARM
					var length := UPPER_ARM if arm else UPPER_LEG
					if y < -length + 0.08:
						blend_bone = bone + 1
						blend = smoothstep(length - 0.08, length + 0.022, -y)
					else:
						blend_bone = CHEST if arm else HIPS
						blend = 0.46 * smoothstep(-0.08, 0.07, y)
				FOREARM, SHIN:
					blend_bone = bone - 1
					blend = smoothstep(-0.08, 0.020, y)
		for j in n + 1:
			var p := curve[j]
			var t := tangents[j]
			var normal := Vector3(t.x * row[1], 0, t.y * row[2]).cross(
					_row(upper, p.x, p.y) - _row(lower, p.x, p.y)).normalized()
			_vertices.append(origin + axis * _row(row, p.x, p.y))
			_normals.append(axis * normal)
			_uv.append(Vector2((float(j) * 2.0 / n - 1.0) * arc, row[0]))
			_surface.append(material)
			_bones.append(bone)
			_bones.append(blend_bone)
			_bones.append(0)
			_bones.append(0)
			_weights.append(1.0 - blend)
			_weights.append(blend)
			_weights.append(0.0)
			_weights.append(0.0)
			if k and j:
				var q := first + (k - 1) * (n + 1) + j - 1
				_indices.append(q)
				_indices.append(q + 1)
				_indices.append(q + n + 2)
				_indices.append(q)
				_indices.append(q + n + 2)
				_indices.append(q + n + 1)

	# Close the exposed ends of guards and cuffs. Uncapped guard rims show
	# through when a joint is deeply flexed during a fall.
	if arc == PI:
		for end in [0, profile.size() - 1]:
			var row: Array = profile[end]
			if row[1] <= .004:
				continue
			var rim: int = first + end * (n + 1)
			var center := _vertices.size()
			_vertices.append(origin + axis * Vector3(0, row[0], row[3]))
			_normals.append(axis.y if end == 0 else -axis.y)
			_uv.append(Vector2(0, row[0]))
			_surface.append(Vector2(finish, .58))
			for j in 4:
				_bones.append(_bones[rim * 4 + j])
				_weights.append(_weights[rim * 4 + j])
			for j in n:
				_indices.append(center)
				_indices.append(rim + j + (1 if end == 0 else 0))
				_indices.append(rim + j + (0 if end == 0 else 1))
	return n


# The tailor's seams and the outer arm of a bend stay taut. Between them the
# hide gathers at the waist, underarm, elbow and hip crease. Shape the folds
# in bind space so their silhouettes, shading and shadows follow the skin.
func _garment(bone: int, finish: int, rows: Array, n: int, power := 1.) -> void:
	if not _close:
		_loft(bone, finish, rows, n, Vector3.ZERO, Basis.IDENTITY, PI, power)
		return
	var profile := []
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		var count := ceili((a[0] - b[0]) / .011)
		for j in count:
			var w := float(j) / count
			profile.append([lerpf(a[0], b[0], w), lerpf(a[1], b[1], w), lerpf(a[2], b[2], w),
					lerpf(a[3], b[3], w), lerpf(a[4] if a.size() == 5 else 1., b[4] if b.size() == 5 else 1., w)])
	profile.append(rows.back())
	var first := _vertices.size()
	_loft(bone, finish, profile, n, Vector3.ZERO, Basis.IDENTITY, PI, power)
	var stride := n + 1
	var side := -1. if bone < RIGHT else 1.
	for j in stride:
		var a := _uv[first + j].x
		var back := cos(a)
		var lateral := sin(a)
		var phase := 2.9 * sin(2. * a + side * .52) + 1.35 * sin(5. * a - .86)
		for k in range(1, profile.size() - 1):
			var at := first + k * stride + j
			var y := _uv[at].y
			var weight: float
			var slope: float
			if finish == Surface.JACKET:
				var waist := smoothstep(.065, .139, y) * (1. - smoothstep(.16, .307, y))
				var shoulder := smoothstep(.302, .401, y) * (1. - smoothstep(.432, .515, y))
				weight = (waist + shoulder * .64) * (.22 + .78 * absf(lateral))
				slope = 112. * y + 3.4 * back + phase + 1.45 * sin(18. * y + a)
			elif finish == Surface.PANTS:
				weight = smoothstep(-.423, -.338, y) * (1. - smoothstep(-.121, .011, y))
				weight *= (.22 + .78 * smoothstep(.0, .34, absf(y + .222) * 2.4)) * (.74 + .26 * back)
				slope = 107. * y + 4.2 * sin(a + y * 8.) - phase
			else:
				var elbow := -y if finish == Surface.SLEEVE else .303 - y
				weight = smoothstep(.052, .176, elbow) * (1. - smoothstep(.38, .494, elbow))
				weight *= .68 - .31 * back
				slope = 132. * y + 2.8 * sin(a + 9. * y) + phase
			# The thin skin follows the broad masses under it. Keep a valley
			# down the spine and separate the extensor and flexor groups.
			var form := 0.
			if finish == Surface.JACKET:
				var rib := smoothstep(.19, .344, y) * (1. - smoothstep(.435, .514, y))
				var channel := exp(-lateral * lateral * 19.)
				form = (.009 - .017 * channel) * rib * back * back
				form += .009 * sin(2. * a + .16) * sin(2. * a + .16) * rib
			elif finish == Surface.PANTS:
				var thigh := smoothstep(-.392, -.265, y) * (1. - smoothstep(-.154, .015, y))
				form = (.007 * cos(2. * a - side * (1.1 + y)) + .003 * cos(4. * a - 1.4 * side)) * thigh
			else:
				var length := -y if finish == Surface.SLEEVE else .303 - y
				var bicep := smoothstep(.035, .115, length) * (1. - smoothstep(.175, .268, length))
				var radial := smoothstep(.285, .365, length) * (1. - smoothstep(.395, .552, length))
				form = (.008 * bicep + .005 * radial) * cos(2. * a + .7 * side)
			var crest := sin(slope) + .38 * sin(2. * slope + .72)
			var crease := (.0058 * crest + .002 * cos(45. * y - 3. * a)) * weight
			_vertices[at] += _normals[at] * (crease + form)
			_surface[at].y *= 1. - .21 * maxf(0., -crest) * weight
	# Reconstruct the deformed normals, joining the two copies of the seam.
	for k in range(1, profile.size() - 1):
		var start := first + k * stride
		for j in stride:
			var at := start + j
			var across := _vertices[start + (j + 1) % n] - _vertices[start + (j + n - 1) % n]
			var up := _vertices[at - stride] - _vertices[at + stride]
			_normals[at] = across.cross(up).normalized()


func _shape_torso() -> void:
	# Scapulae are broad planes below the leather. Ease towards the pelvis
	# below the ribs; each body build then meets the same seat and hip anchors.
	for i in _vertices.size():
		if _bones[i * 4] != CHEST:
			if _bones[i * 4] == HIPS and _vertices[i].z > .022:
				var seat := _vertices[i]
				var groove := exp(-seat.x * seat.x / .0013)
				var width := .014 * (1. - smoothstep(.04, .112, absf(seat.y)))
				_vertices[i].z -= width * groove
				_normals[i] = (_normals[i] - Vector3.RIGHT * width * 1538. * seat.x * groove).normalized()
			continue
		var p := _vertices[i]
		var n := _normals[i]
		if _surface[i].x == Surface.JACKET and p.z > .0:
			var dx := (absf(p.x) - .091) / .061
			var dy := (p.y - .392) / .093
			var lobe := .012 * exp(-dx * dx - dy * dy)
			p.z += lobe
			n += Vector3(2. * signf(p.x) * dx / .061, 2. * dy / .093, 0.) * lobe
		if p.y < .29 and _bones[i * 4 + 1] == HIPS:
			# Flex the lumbar panel across both joints instead of folding
			# the entire jacket at one horizontal seam above the belt.
			var bend := smoothstep(.008, .252, p.y)
			_weights[i * 4] = bend
			_weights[i * 4 + 1] = 1. - bend
		var size := Vector3.ONE.lerp(_fit, smoothstep(.067, .22, p.y))
		_vertices[i] = p * size
		_normals[i] = (n / size).normalized()


# Local Y faces out of each inset or raised shell. The radius changes across
# the depth so even small protective pieces have a bevel in silhouette.
func _plate(bone: int, finish: int, center: Vector3, axis: Basis,
		width: float, depth: float, height: float, power := .74, rings := 16) -> void:
	var first := _vertices.size()
	_loft(bone, finish, [
		[height, width * .28, depth * .28, 0.], [height * .89, width * .71, depth * .72, 0.],
		[height * .54, width * .935, depth * .93, 0.], [height * .17, width, depth, 0.],
		[-height * .29, width * .96, depth * .95, 0., .57]], rings, center, axis, PI, power)
	if finish == Surface.MESH:
		# Grille pitch is uniform across the face and its bevels.
		var origin := rest(bone) + center
		var inverse := axis.transposed()
		for i in range(first, _vertices.size()):
			var p := inverse * (_vertices[i] - origin)
			_uv[i] = Vector2(p.x, p.z)


func _shoulder_cap(s: float) -> void:
	var at := Vector3(s * .197, .463, -.014)
	var axis := Basis(Vector3.FORWARD, s * .938) * Basis(Vector3.RIGHT, .135)
	# A padded yoke bridges clavicle and upper arm as the sleeve twists.
	_loft(CHEST, Surface.PANEL, [
		[.085, .013, .027, -.002], [.077, .044, .065, -.002],
		[.059, .072, .088, 0.], [.028, .085, .096, 0.],
		[-.012, .078, .091, .002], [-.049, .047, .074, .002, .82]],
		24, at, axis, PI, .87)
	if not _close:
		return
	# The curved slider sits on a carbon cup with a separate rubber lip.
	_plate(CHEST, Surface.GASKET, at + axis.y * .057, axis, .074, .086, .035)
	_plate(CHEST, Surface.CARBON, at + axis.y * .062, axis, .070, .082, .034)
	_plate(CHEST, Surface.SLIDER, at + axis.y * .081, axis, .046, .059, .017, .77, 20)
	for i in [-1., 1.]:
		var bolt := at + axis * Vector3(.012 * s, .094, .046 * i)
		_plate(CHEST, Surface.STUD, bolt, axis, .0052, .0052, .005, 1., 10)
	for i in 3:
		var slit := at + axis * Vector3(-s * .015, .097, (i - 1.) * .014)
		_plate(CHEST, Surface.CARBON, slit, axis, .014, .0028, .0025, .68, 8)


func _aero_hump() -> void:
	# The neck end is broad and low. The tallest section is between the
	# scapulae and tapers into the leather above the lumbar stretch panel.
	_loft(CHEST, Surface.BACK_PAD, [
		[.531, .035, .024, .031, .66], [.512, .065, .044, .064, .86],
		[.485, .084, .058, .103], [.452, .095, .066, .129],
		[.417, .097, .073, .143], [.379, .095, .072, .149],
		[.341, .090, .064, .147], [.295, .081, .052, .143],
		[.245, .068, .040, .136], [.211, .050, .03, .128],
		[.19, .035, .022, .122, .88], [.177, .009, .014, .116, .58]],
		36, Vector3.ZERO, Basis.IDENTITY, PI, .8)
	if not _close:
		return
	# Narrow air outlet under the nape, shielded by a raised leather lip.
	var neck := Basis(Vector3.RIGHT, .72)
	_plate(CHEST, Surface.CARBON, Vector3(0, .474, .172), neck, .055, .018, .007)
	_plate(CHEST, Surface.MESH, Vector3(0, .478, .176), neck, .046, .011, .003)
	for j in [-1., 0., 1.]:
		_plate(CHEST, Surface.RUBBER, Vector3(j * .024, .48, .178), neck, .002, .011, .002, .7, 8)


func _body() -> void:
	_loft(HIPS, Surface.SEAT, [
		[.110, .133, .092, .004], [.069, .158, .114, .009], [.032, .174, .128, .013],
		[.002, .181, .136, .017], [-.043, .182, .137, .015], [-.074, .164, .115, .014],
		[-.098, .110, .078, .018, .82], [-.110, .054, .04, .020, .58],
		[-.112, .002, .002, .021, .6]], 36, Vector3.ZERO, Basis.IDENTITY, PI, .84)
	_garment(CHEST, Surface.JACKET, [
		[.552, .069, .065, -.041, .5], [.541, .102, .078, -.035, .84],
		[.519, .169, .105, -.023], [.496, .195, .129, -.009],
		[.462, .214, .147, .001], [.428, .22, .158, .005],
		[.391, .22, .166, .007], [.36, .217, .169, .007],
		[.327, .213, .164, .009], [.286, .202, .155, .01],
		[.248, .192, .149, .009], [.206, .178, .141, .008],
		[.169, .168, .132, .007], [.135, .166, .131, .006],
		[.098, .168, .133, .006], [.062, .172, .135, .009],
		[.032, .176, .134, .012], [.012, .155, .119, .012, .6]],
		52, .86)
	_loft(CHEST, Surface.KNIT, [
		[.653, .058, .064, -.058, .5], [.618, .069, .072, -.056],
		[.567, .078, .084, -.049], [.525, .096, .096, -.029, .67],
		[.5, .104, .107, -.017, .6]], 24)
	_loft(CHEST, Surface.GASKET, [
		[.567, .078, .083, -.044], [.564, .091, .091, -.041],
		[.552, .094, .094, -.038], [.534, .098, .098, -.029],
		[.514, .107, .106, -.02, .59]], 28)
	_loft(CHEST, Surface.WAIST, [
		[.065, .166, .124, .011, .73], [.058, .174, .136, .011],
		[.036, .178, .139, .011], [.02, .18, .14, .012], [.015, .171, .131, .011, .67]],
		36, Vector3.ZERO, Basis.IDENTITY, PI, .85)
	for s in [-1., 1.]:
		_shoulder_cap(s)
	_aero_hump()
	if _cut in [Cut.DENIM, Cut.CLASSIC]:
		_loft(CHEST, Surface.LEATHER, [[.554, .089, .086, -.035],
			[.547, .117, .109, -.033], [.531, .124, .114, -.031],
			[.515, .126, .111, -.026], [.506, .114, .103, -.024]], 24)
	if not _close:
		_shape_torso()
		return
	for i in (0 if _cut == Cut.DENIM else 7):
		var y := .166 - .014 * i
		var d := .132 + .0005 * i
		var w := .168 + .0006 * i
		_loft(CHEST, Surface.KNIT, [
			[y, w, d, .009, .54], [y - .005, w + .005, d + .006, .009],
			[y - .011, w + .004, d + .005, .009, .75], [y - .014, w, d, .009, .58]],
			22, Vector3.ZERO, Basis.IDENTITY, .82, .85)
	# The zipper follows the front contour through the rib cage and abdomen.
	_loft(CHEST, Surface.SEAM, [
		[.547, .011, .005, -.129], [.481, .01, .007, -.144],
		[.418, .01, .007, -.156], [.36, .01, .007, -.164],
		[.25, .009, .006, -.143], [.171, .009, .006, -.127],
		[.089, .009, .006, -.129], [.043, .009, .006, -.128]], 10)
	_plate(CHEST, Surface.STUD, Vector3(0, .483, -.151),
			Basis(Vector3.RIGHT, -PI * .5), .006, .017, .007, .53, 10)
	_shape_torso()


# Curve the lower edge of the visor up to its pivots, keeping the seal and
# shield in register when the head turns or tilts.
func _shield(finish: int, rows: Array, angle: float) -> void:
	var start := _vertices.size()
	var n := _loft(HEAD, finish, rows, 48, Vector3.ZERO, Basis(Vector3.UP, PI), angle)
	for j in n + 1:
		var edge := smoothstep(.42, 1.64, absf(_uv[start + j].x))
		for k in rows.size():
			var id := start + k * (n + 1) + j
			var p := _vertices[id]
			var y := _uv[id].y
			p.y += edge * (.024 - .48 * y) - .003 * (1. - edge)
			_vertices[id] = p
	for k in rows.size():
		for j in n + 1:
			var index := start + k * (n + 1) + j
			var across := _vertices[index + int(j < n)] - _vertices[index - int(j > 0)]
			var up := _vertices[index - (n + 1) * int(k > 0)] - _vertices[index + (n + 1) * int(k + 1 < rows.size())]
			_normals[index] = across.cross(up).normalized()


func _head() -> void:
	# Broad eye port, swept cheeks and a forward chin bar. The side radius
	# falls away below the cheek bones, leaving room for the collar.
	_loft(HEAD, Surface.SHELL, [
		[.158, .001, .001, .013], [.157, .019, .023, .012], [.154, .035, .042, .01],
		[.149, .05, .06, .009], [.140, .066, .082, .008],
		[.129, .08, .101, .006], [.117, .092, .116, .005],
		[.103, .102, .129, .003], [.087, .111, .14, .002],
		[.067, .118, .15, .002], [.042, .124, .156, .002],
		[.015, .126, .160, 0.], [-.013, .124, .161, -.004],
		[-.037, .121, .159, -.01], [-.055, .118, .156, -.019],
		[-.076, .113, .153, -.028], [-.092, .107, .149, -.036],
		[-.108, .099, .137, -.048], [-.119, .089, .115, -.069],
		[-.128, .074, .094, -.085, .86], [-.133, .058, .063, -.105, .6]],
		60, Vector3.ZERO, Basis.IDENTITY, PI, .96)
	_loft(HEAD, Surface.RUBBER, [
		[-.104, .099, .13, -.047], [-.112, .101, .136, -.05],
		[-.12, .094, .128, -.057], [-.131, .08, .113, -.069],
		[-.137, .066, .102, -.077], [-.139, .003, .003, -.072, .5]], 36)
	_shield(Surface.VISOR_RIM, [
		[.079, .111, .144, .003], [.071, .121, .154, .006],
		[.042, .13, .165, .006], [-.001, .13, .17, .008],
		[-.038, .129, .169, .012], [-.053, .124, .154, .018],
		[-.057, .112, .15, .02]], 1.71)
	_shield(Surface.GLASS, [
		[.065, .123, .158, .005], [.049, .129, .168, .006],
		[.025, .133, .174, .007], [-.003, .134, .177, .008],
		[-.023, .133, .176, .01], [-.039, .129, .17, .014],
		[-.045, .125, .164, .015]], 1.665)
	# The spoiler follows the helmet from the temples to a narrow trailing
	# edge. Its underside overhangs the recessed exhaust slot.
	_loft(HEAD, Surface.SPOILER, [
		[.119, .088, .110, .001], [.101, .103, .133, .006],
		[.079, .117, .158, .009], [.064, .123, .173, .013],
		[.055, .125, .182, .014], [.05, .125, .183, .014],
		[.046, .124, .18, .014, .8], [.04, .121, .151, .007, .59]],
		36, Vector3.ZERO, Basis.IDENTITY, 1.34, .9)
	_loft(HEAD, Surface.VENT, [
		[.044, .122, .164, .006, .5], [.033, .126, .174, .005],
		[.02, .126, .171, .005], [.011, .122, .159, .002, .55]],
		30, Vector3.ZERO, Basis.IDENTITY, 1.16, .93)
	if not _close:
		return
	_loft(HEAD, Surface.CARBON, [
		[.057, .124, .183, .014], [.054, .126, .184, .014],
		[.048, .126, .185, .014], [.045, .124, .18, .015, .68]],
		40, Vector3.ZERO, Basis.IDENTITY, 1.28, .90)
	# Lower air intake and its slotted, recessed cover.
	var chin := Basis(Vector3.RIGHT, -1.45)
	var tip := Vector3(0, -.093, -.181)
	_plate(HEAD, Surface.CARBON, tip, chin, .048, .021, .011, .79, 24)
	_plate(HEAD, Surface.MESH, tip + chin.y * .009, chin, .037, .013, .004, .82, 20)
	for i in [-1., 1.]:
		_plate(HEAD, Surface.RUBBER, tip + chin * Vector3(.014 * i, .014, 0.),
				chin, .0026, .013, .002, .68, 8)
	for s in [-1.0, 1.0]:
		# Flush visor catch with a stepped metal axle.
		var turn := Basis(Vector3.FORWARD, s * PI / 2.)
		var pivot := Vector3(s * .128, .023, -.007)
		_plate(HEAD, Surface.VISOR_RIM, pivot, turn, .025, .034, .008, .84, 24)
		_plate(HEAD, Surface.CARBON, pivot + turn.y * .006, turn, .018, .022, .006, .87, 20)
		_plate(HEAD, Surface.STUD, pivot + turn.y * .011, turn, .008, .008, .004, 1., 16)
		_plate(HEAD, Surface.RUBBER, pivot + turn.y * .014, turn, .0034, .0034, .001, .86, 8)
		# Crown intakes lie on the sloping shell and open toward the wind.
		var scoop := Basis(Vector3.FORWARD, s * .57) * Basis(Vector3.RIGHT, -.64)
		var peak := Vector3(s * .053, .106, -.095)
		_plate(HEAD, Surface.CARBON, peak, scoop, .021, .033, .012, .73, 20)
		_plate(HEAD, Surface.MESH, peak + scoop * Vector3(0., .009, -.013),
				scoop * Basis(Vector3.RIGHT, -.37), .015, .011, .004, .68, 14)
		var duct := Basis(Vector3.FORWARD, s * 1.35) * Basis(Vector3.RIGHT, -.71)
		var jaw := Vector3(s * .086, -.076, -.135)
		_plate(HEAD, Surface.CARBON, jaw, duct, .009, .024, .006, .75)
		_plate(HEAD, Surface.MESH, jaw + duct.y * .005, duct, .006, .018, .002, .72, 10)
		var vane := Basis(Vector3.FORWARD, s * 1.17) * Basis(Vector3.RIGHT, .73)
		_plate(HEAD, Surface.CARBON, Vector3(s * .082, .008, .12), vane, .013, .041, .007, .8)


func _knee_slider(side: int, s: float) -> void:
	var axis := Basis(Vector3.FORWARD, s * 1.53) * Basis(Vector3.RIGHT, -.72)
	var at := Vector3(s * .043, -.001, -.053)
	_plate(side + KNEE, Surface.CARBON, at, axis, .077, .067, .039, .78, 20)
	_plate(side + KNEE, Surface.INSERT, at + axis.y * .027, axis, .066, .059, .024, .69)
	if not _close:
		return
	_plate(side + KNEE, Surface.SLIDER, at + axis.y * .044, axis, .048, .044, .014, .73, 20)
	for k in [-1., 1.]:
		var p := at + axis * Vector3(s * .036 * k, .056, 0.)
		_plate(side + KNEE, Surface.GASKET, p, axis, .0068, .0068, .0026, 1., 10)
		_plate(side + KNEE, Surface.STUD, p + axis.y * .002, axis, .004, .004, .002, .89, 8)


func _leg(side: int) -> void:
	var s := 1. if side == RIGHT else -1.
	_garment(side + THIGH, Surface.PANTS, [
		[.062, .046, .065, .008, .6], [.027, .075, .098, .011],
		[-.023, .092, .111, .009], [-.069, .102, .117, .003],
		[-.116, .105, .119, -.003], [-.171, .102, .113, -.006],
		[-.218, .094, .103, -.008], [-.256, .088, .095, -.008],
		[-.302, .082, .089, -.006], [-.351, .073, .08, -.003],
		[-.394, .069, .074, 0], [-.435, .065, .068, 0, .57]], 28, .88)
	_loft(side + KNEE, Surface.KNIT, [
		[.08, .054, .066, 0, .62], [.048, .072, .076, 0], [.017, .076, .079, 0],
		[-.023, .073, .078, .001], [-.069, .064, .072, .001, .6],
		[-.081, .05, .059, .002, .53]], 20)
	_loft(side + KNEE, Surface.PAD, [
		[.07, .049, .022, -.039], [.052, .066, .042, -.047],
		[.005, .071, .054, -.055], [-.041, .057, .045, -.052],
		[-.064, .032, .028, -.047, .66]], 16, Vector3.ZERO, Basis.IDENTITY, PI, .75)
	_knee_slider(side, s)
	_loft(side + SHIN, Surface.LEATHER, [
		[.032, .057, .059, 0], [.003, .071, .074, .001], [-.063, .065, .072, 0],
		[-.131, .068, .082, .008], [-.205, .065, .074, .011], [-.32, .05, .059, .005]], 18)
	_loft(side + SHIN, Surface.GREAVE, [
		[-.113, .067, .08, .007, .6], [-.119, .074, .089, .008],
		[-.145, .076, .09, .009], [-.211, .069, .084, .01],
		[-.292, .061, .07, .003], [-.345, .057, .063, .001],
		[-.378, .059, .069, -.002], [-.428, .054, .069, -.007, .6]],
		20, Vector3.ZERO, Basis.IDENTITY, PI, .87)
	_loft(side + BOOT, Surface.LEATHER, [
		[.063, .03, .046, .002], [.038, .051, .065, -.005],
		[.001, .061, .085, -.015], [-.016, .062, .109, -.038],
		[-.033, .061, .131, -.060], [-.046, .06, .137, -.067],
		[-.07, .059, .136, -.067, .72]],
		24, Vector3.ZERO, Basis.IDENTITY, PI, .68)
	_loft(side + BOOT, Surface.RUBBER, [
		[-.057, .056, .133, -.067], [-.061, .064, .139, -.067],
		[-.079, .063, .137, -.067], [-.082, .061, .13, -.067],
		[-.083, .001, .001, -.067]], 24, Vector3.ZERO, Basis.IDENTITY, PI, .65)
	if not _close:
		return
	_loft(side + SHIN, Surface.PANEL, [
		[-.145, .069, .079, .005], [-.17, .068, .089, .001],
		[-.238, .062, .085, -.002], [-.312, .046, .07, .005]],
		12, Vector3.ZERO, Basis(Vector3.UP, PI), .86)
	_loft(side + BOOT, Surface.PAD, [
		[.018, .042, .019, .044], [-.001, .057, .03, .05], [-.032, .061, .03, .05],
		[-.054, .058, .024, .049]], 14, Vector3.ZERO, Basis.IDENTITY, PI, .7)
	# Outside ankle pivot, its steel fastener and the replaceable toe slider.
	var across := Basis(Vector3.FORWARD, s * PI * .5)
	var ankle := Vector3(.055 * s, .002, .005)
	for i in 3:
		var y := -.309 - .022 * i
		var panel := Vector3(0., y, -.05)
		_plate(side + SHIN, Surface.GASKET, panel, Basis(Vector3.RIGHT, -1.52), .047, .013, .024, .8)
	_loft(side + BOOT, Surface.CARBON, [
		[.013, .048, .022, .041], [-.004, .061, .035, .052],
		[-.031, .064, .036, .053], [-.051, .058, .029, .05]],
		20, Vector3.ZERO, Basis.IDENTITY, 1.76, .66)
	for i in 2:
		_plate(side + BOOT, Surface.PIPING, Vector3(0., -.013 - i * .014, .087),
				Basis(Vector3.RIGHT, 1.54), .035 - i * .009, .0023, .003, .74, 12)
	var outer := Basis(Vector3.FORWARD, s * 1.55) * Basis(Vector3.RIGHT, -.31)
	# Pivoting external ankle brace, calf protector and instep strap.
	_plate(side + SHIN, Surface.CARBON, Vector3(s * .061, -.227, -.012), outer,
			.098, .046, .014, .74, 20)
	_plate(side + SHIN, Surface.INSERT, Vector3(s * .07, -.218, -.014), outer,
			.071, .028, .008, .65, 18)
	_plate(side + SHIN, Surface.MESH, Vector3(s * .076, -.218, -.016), outer,
			.057, .019, .005, .62, 14)
	for i in 4:
		var clip := Vector3(s * .08, -.247 + i * .019, -.015)
		_plate(side + SHIN, Surface.RUBBER, clip, outer * Basis(Vector3.UP, s * .24),
				.004, .023, .004, .65, 8)
	_loft(side + SHIN, Surface.CARBON, [
		[-.207, .019, .016, .077], [-.226, .037, .024, .072],
		[-.274, .031, .021, .067], [-.324, .024, .017, .058],
		[-.38, .018, .014, .06]], 14, Vector3.ZERO, Basis.IDENTITY, PI, .74)
	_plate(side + BOOT, Surface.CARBON, Vector3(s * .052, -.023, -.051),
			across * Basis(Vector3.RIGHT, -.16), .022, .078, .014, .77)
	_plate(side + BOOT, Surface.SLIDER, Vector3(s * .056, -.049, -.135),
			across * Basis(Vector3.RIGHT, -.17), .015, .051, .01, .74)
	_loft(side + BOOT, Surface.PAD, [
		[.011, .019, .024, 0], [.008, .029, .036, 0], [-.004, .034, .041, 0]],
		18, ankle, across, PI, .82)
	_loft(side + BOOT, Surface.STEEL, [
		[.014, .003, .003, 0], [.013, .008, .008, 0], [.009, .009, .009, 0]], 12, ankle, across)
	_loft(side + BOOT, Surface.SEAM, [
		[.009, .008, .036, 0], [.006, .012, .055, 0], [-.004, .014, .06, 0]],
		14, Vector3(s * .055, -.051, -.119), across * Basis(Vector3.RIGHT, -.21), PI, .71)
	_loft(side + BOOT, Surface.GASKET, [
		[-.053, .058, .135, -.067], [-.058, .064, .14, -.067],
		[-.062, .063, .139, -.067]], 24, Vector3.ZERO, Basis.IDENTITY, PI, .68)
	for k in 3:
		var y := -.292 - .022 * k
		_loft(side + SHIN, Surface.KNIT, [
			[y, .057, .063, .002, .63], [y - .009, .065, .078, .002],
			[y - .018, .056, .059, .002, .65]], 12, Vector3.ZERO, Basis.IDENTITY, 1.12)


func _arm(side: int) -> void:
	var s := 1.0 if side == RIGHT else -1.0
	_garment(side + ARM, Surface.SLEEVE, [
		[.052, .009, .014, 0], [.043, .038, .042, 0], [.021, .062, .07, .002],
		[-.012, .072, .079, .001], [-.047, .08, .086, .002],
		[-.079, .085, .093, .003], [-.108, .082, .091, .001],
		[-.15, .078, .084, 0], [-.198, .069, .077, -.002], [-.239, .065, .071, 0],
		[-.283, .061, .065, 0], [-.305, .056, .061, 0], [-.327, .051, .056, 0, .62]], 28)
	_loft(side + ELBOW, Surface.KNIT, [
		[.055, .053, .055, -.003, .61], [.019, .061, .061, 0],
		[-.015, .061, .064, .002], [-.05, .051, .054, 0, .65]], 16)
	_loft(side + ELBOW, Surface.PAD, [
		[.055, .026, .017, .028], [.038, .048, .032, .038],
		[.005, .054, .036, .043], [-.029, .048, .034, .037], [-.052, .029, .016, .027]],
		16, Vector3.ZERO, Basis.IDENTITY, PI, .7)
	_garment(side + FOREARM, Surface.GAUNTLET, [
		[.029, .053, .059, 0, .6], [.007, .057, .062, .002],
		[-.052, .063, .071, .001], [-.108, .059, .066, .003],
		[-.164, .052, .057, .003], [-.213, .044, .051, .003],
		[-.27, .037, .043, .002], [-.294, .033, .039, .002, .64]], 18)
	_loft(side + FOREARM, Surface.LEATHER, [
		[-.174, .048, .057, .004], [-.18, .055, .062, .004], [-.195, .056, .061, .004],
		[-.232, .049, .054, .002], [-.256, .044, .048, .002], [-.273, .045, .048, .001],
		[-.279, .038, .043, .001, .6]], 18)
	if not _close:
		_loft(side + HAND, Surface.LEATHER, [
			[.02, .032, .036, 0], [-.026, .05, .041, -.005],
			[-.072, .052, .042, 0], [-.101, .039, .023, .006]], 18)
		return
	# Articulated elbow shell with a stepped rubber rim and a recessed centre.
	_loft(side + ELBOW, Surface.SEAM, [
		[.038, .028, .017, .048], [.024, .043, .029, .052],
		[-.004, .047, .032, .052], [-.029, .036, .026, .049],
		[-.038, .024, .016, .041]], 16, Vector3.ZERO, Basis.IDENTITY, 1.55, .81)
	_loft(side + ELBOW, Surface.GASKET, [
		[.03, .012, .012, .059], [.014, .028, .024, .06],
		[-.012, .033, .028, .059], [-.03, .018, .015, .056]],
		16, Vector3.ZERO, Basis.IDENTITY, 1.3, .77)
	var guard := Basis(Vector3.RIGHT, 1.55)
	_plate(side + ELBOW, Surface.CARBON, Vector3(0., .0, .079),
			guard, .047, .042, .014, .79, 18)
	_plate(side + ELBOW, Surface.SLIDER, Vector3(0., .0, .089),
			guard, .035, .024, .008, .72, 16)
	_loft(side + HAND, Surface.GLOVE, [
		[.023, .03, .031, 0], [.009, .041, .038, 0], [-.012, .045, .036, -.007],
		[-.028, .049, .029, -.015], [-.043, .05, .022, -.021],
		[-.056, .047, .014, -.025], [-.065, .044, .012, -.026]],
		22, Vector3.ZERO, Basis.IDENTITY, PI, .77)
	# Low-profile carbon bridge over the metacarpals. The four fingers
	# remain separate so the existing open-hand gesture can uncurl them.
	var back := Basis(Vector3.RIGHT, -PI * .5)
	_plate(side + HAND, Surface.CARBON, Vector3(0., -.028, -.041),
			back, .047, .019, .011, .74, 18)
	for j in 4:
		var knuckle := Vector3(s * (j - 1.5) * .022, -.03 + .001 * j, -.048)
		_plate(side + HAND, Surface.STUD, knuckle, back, .0096, .013, .007, .73, 10)
		_plate(side + HAND, Surface.MESH, knuckle + Vector3(0., -.003, -.006),
				back, .004, .0045, .0016, .66, 8)
	# Paired ribs close the cuff.
	for i in 2:
		var y := -.19 - .044 * i
		var r := .058 - .006 * i
		_loft(side + FOREARM, Surface.TRIM, [
			[y, r - .003, r + .003, .004], [y - .004, r + .002, r + .008, .004],
			[y - .008, r + .001, r + .007, .004], [y - .012, r - .006, r - .001, .004]], 16)
	var wrist_axis := Basis(Vector3.FORWARD, s * 1.55) * Basis(Vector3.RIGHT, -.36)
	_plate(side + FOREARM, Surface.CARBON, Vector3(s * .043, -.21, -.016),
			wrist_axis, .039, .034, .013, .78, 14)
	_plate(side + FOREARM, Surface.PIPING, Vector3(s * .054, -.21, -.018),
			wrist_axis, .01, .026, .005, .62, 12)
	# Four separate fingers and the opposing thumb wrap a 38 mm grip.
	for k in 4:
		var x := (k - 1.5) * .024 * s
		var inset := maxf(0., k - 1.) * .002
		_digit(side + HAND, x, -.5, 3.42 - .14 * k, .0128 - inset * .47)
		_loft(side + HAND, Surface.PAD, [
			[-.022, .006, .006, -.039], [-.032, .0115, .011, -.041],
			[-.045, .011, .01, -.041], [-.056, .008, .006, -.039],
			[-.061, .005, .004, -.037]], 10, Vector3(x, inset, 0), Basis.IDENTITY, PI, .7)
	_digit(side + HAND, -.0435 * s, -3.23, -.26, .0148)
	_loft(side + HAND, Surface.GLOVE, [
		[.013, .008, .012, 0], [.008, .017, .024, 0],
		[-.026, .015, .018, 0], [-.038, .005, .006, 0]],
		12, Vector3(-s * .034, -.009, .012), Basis(Vector3.FORWARD, -.31 * s))


func _digit(bone: int, x: float, first: float, last: float, r: float) -> void:
	const SIDES := 10
	const SEGMENTS := 13
	var pivot := rest(bone) + Vector3(x, -.058, .005)
	var rings := []
	for i in SEGMENTS + 1:
		var f := float(i) / SEGMENTS
		var size := r * (1. - .11 * f)
		if i in [0, SEGMENTS]:
			size = .002
		elif i in [1, SEGMENTS - 1]:
			size *= .86
		var joint := i == 5 or i == 9
		rings.append([-lerpf(first, last, f), size, size * (1.07 if joint else 1.), 0., .83 if joint else 1.])
	var start := _vertices.size()
	_loft(bone, Surface.FINGER, rings, SIDES)
	for i in SEGMENTS + 1:
		var bend := Basis(Vector3.RIGHT, rings[i][0])
		var step := float(i) / SEGMENTS
		var open := Vector3(x * (1. + .34 * step), -.046 - (.117 - absf(x) * .61) * step,
				-.024 + .016 * step * step)
		var extension := Basis(Vector3.RIGHT, -.19 * step)
		if last < 0.:
			var thumb := 1. - step
			open = Vector3(x * (1. + .87 * thumb), -.026 - thumb * .064, -.011 + .014 * thumb)
			extension = Basis(Vector3.BACK, PI + signf(x) * .58)
		for j in SIDES + 1:
			var k := start + i * (SIDES + 1) + j
			var v := _vertices[k] - rest(bone)
			_fingers.append(k)
			_open_vertices.append(rest(bone) + open + extension * Vector3(v.x, 0, v.z))
			_open_normals.append(extension * _normals[k])
			_vertices[k] = pivot + bend * Vector3(v.x, 0, v.z - .02 - r)
			_normals[k] = bend * _normals[k]
			_uv[k] = Vector2(_uv[k].x, rings[i][0] * .033)

