extends "rider_mesh.gd"
## Street clothes use the same joints and mesh builder as racing leathers.

const FLAG_CENTER := Vector3(0, -.077, -.017)
enum Look { TEE, JACKET, DENIM, RUNNER, STARTER }
enum Cloth { SKIN, FACE, HAIR, TOP, TROUSERS, TRIM, SOLE, SHOE, EYEWEAR, ZIP, EAR, CAP, BILL, FRAME, SLEEVE, PALM, FINGER, RADIO, RUBBER, POCKET, BAND, BELT }
var look: int

func _init(style: int) -> void:
	look = style


func _body() -> void:
	var slim := look == Look.RUNNER or look == Look.JACKET
	var waist := .133 if slim else .166
	var ribs := .168 if slim else .194
	var shoulders := .178 if slim else .204
	_loft(HIPS, Cloth.TROUSERS, [
		[.07, .146, .096, .003], [.041, .16, .101, .003], [-.022, .171, .114, .006],
		[-.061, .16, .11, .008], [-.088, .125, .095, .008],
		[-.104, .075, .065, .005, .68], [-.108, .022, .024, .005, .45]], 20)
	var shirt := _vertices.size()
	_loft(CHEST, Cloth.TOP, [
		[.519, .077, .066, -.013, .57], [.509, .117, .081, -.012, .85],
		[.492, shoulders * .9, .091, -.008], [.469, shoulders, .105, -.007],
		[.432, shoulders, .116, -.009], [.39, ribs, .127, -.009],
		[.349, ribs, .127, -.013], [.31, ribs - .006, .116, -.007],
		[.269, ribs - .014, .11, .002, .92], [.214, waist + .012, .11, .003],
		[.177, waist, .104, .003], [.147, waist + .006, .106, .004],
		[.128, waist + .002, .102, .004, .86], [.113, waist + .012, .11, .004],
		[.087, .17, .116, .004], [.074, .167, .113, .004, .82],
		[.058, .179, .121, .004], [.024, .183, .127, .003],
		[.006, .188, .129, .003], [-.004, .187, .129, .002, .87],
		[-.012, .176, .119, .003, .63]], 24, Vector3.ZERO, Basis.IDENTITY, PI, .89)
	if _close:
		for i in range(shirt, shirt + 21 * 25):
			var p := _vertices[i]
			var a := _uv[i].x
			# Fabric bunches above the hip. Keep the zip line straight.
			var gather := smoothstep(.012, .077, p.y) * (1. - smoothstep(.134, .32, p.y))
			gather *= smoothstep(.008, .119, absf(p.x))
			p.y += gather * (.014 * sin(3. * a + 12. * p.y) - .01 * cos(6. * a - 7. * p.y))
			p.z += (.006 if p.z > 0. else -.004) * _feature(absf(p.x) - .09, p.y - .39, .066, .064)
			_vertices[i] = p
		_smooth_rows(shirt, 24, 21)
	_loft(CHEST, Cloth.SKIN, [
		[.614, .053, .059, -.019, .57], [.55, .055, .059, -.018, .94],
		[.493, .074, .069, -.014, .64]], 16)
	if not _close:
		return
	_loft(CHEST, Cloth.TRIM, [
		[.531, .064, .066, -.014], [.526, .076, .073, -.014],
		[.51, .087, .079, -.012], [.498, .087, .077, -.011, .57]], 22)
	if look == Look.DENIM or look == Look.JACKET or look == Look.STARTER:
		_loft(CHEST, Cloth.ZIP, [
			[.51, .004, .005, -.092], [.469, .004, .005, -.112],
			[.432, .004, .005, -.125], [.39, .004, .005, -.136],
			[.349, .004, .005, -.14], [.31, .004, .005, -.123],
			[.269, .004, .005, -.108], [.214, .004, .005, -.107],
			[.177, .004, .005, -.101], [.147, .004, .005, -.102],
			[.128, .004, .005, -.098], [.113, .004, .005, -.106],
			[.087, .004, .005, -.112], [.074, .004, .005, -.109],
			[.058, .004, .005, -.117], [.024, .004, .005, -.124],
			[.006, .004, .005, -.126]], 6)
		_loft(CHEST, Cloth.ZIP, [
			[.505, .006, .004, -.102], [.5, .008, .005, -.106],
			[.471, .006, .003, -.123], [.467, .004, .002, -.124]], 8)
	if look == Look.STARTER:
		_loft(HIPS, Cloth.BELT, [
			[.001, .179, .119, .002], [-.012, .185, .128, .002],
			[-.04, .182, .127, .004], [-.045, .173, .119, .005, .65]],
			28, Vector3.ZERO, Basis.IDENTITY, PI, .86)
		# Two-way radio clipped over the left chest strap.
		var clip := Basis(Vector3.UP, .31) * Basis(Vector3.RIGHT, .13)
		var place := Vector3(-.09, .346, -.14)
		_loft(CHEST, Cloth.RADIO, [
			[.055, .023, .011, .003], [.05, .028, .017, 0],
			[-.043, .028, .017, 0], [-.052, .023, .012, 0]], 16, place, clip, PI, .41)
		_loft(CHEST, Cloth.RUBBER, [
			[.135, .003, .003, .014], [.073, .004, .004, .002],
			[.062, .006, .006, 0], [.05, .006, .006, 0]], 8, place + Vector3(-.015, 0, .006), clip)

		_loft(CHEST, Cloth.RUBBER, [
			[.063, .007, .007, 0], [.059, .008, .008, 0],
			[.05, .008, .008, 0]], 12, place + clip * Vector3(.012, 0, .002), clip)
		# The top of the breast pocket rests against the pectoral, the
		# gusset follows the fall of the vest towards the waist.
		_loft(CHEST, Cloth.POCKET, [
			[.06, .046, .008, .006], [.057, .049, .012, .002],
			[.034, .05, .015, -.002], [.03, .048, .013, -.003, .64],
			[.026, .049, .017, .004], [-.036, .048, .017, .015],
			[-.048, .043, .015, .018], [-.052, .041, .008, .02, .63]],
			24, Vector3(.081, .324, -.129), Basis(Vector3.UP, -.28), PI, .43)


func _feature(x: float, y: float, width: float, height: float) -> float:
	var u := x / width
	var v := y / height
	return exp(-u * u - v * v)


func _face() -> void:
	var tapered := look == Look.RUNNER or look == Look.JACKET
	var contour := [
		[.128, .03, .047, .009], [.112, .067, .077, .008], [.084, .082, .094, .006],
		[.047, .085, .1, .002], [.013, .083, .1, -.001],
		[-.008, .082, .103, -.003], [-.041, .075, .095, -.008],
		[-.071, .059 if tapered else .069, .079, -.021],
		[-.09, .044 if tapered else .055, .056, -.039],
		[-.101, .033 if tapered else .041, .04, -.05], [-.106, .021, .024, -.052]]
	if not _close:
		_loft(HEAD, Cloth.FACE, contour, 26)
		return
	# Concentrate samples on the nose and eyes. Evaluate each pair of
	# mirrored vertices together so close heads stay cheap to build.
	const N := 60
	var rows := []
	for i in contour.size() - 1:
		var upper: Array = contour[i]
		var lower: Array = contour[i + 1]
		var count := ceili((upper[0] - lower[0]) * 211.) if upper[0] < .08 else 1
		for k in count:
			var row := []
			for channel in 4:
				row.append(cubic_interpolate(upper[channel], lower[channel],
						contour[maxi(0, i - 1)][channel], contour[mini(i + 2, contour.size() - 1)][channel],
						float(k) / count))
			rows.append(row)
	rows.append(contour.back())
	var start := _vertices.size()
	_loft(HEAD, Cloth.FACE, rows, N)
	var center := rest(HEAD)
	for j in N / 2 + 1:
		var a := _uv[start + j].x
		a += .53 * sin(a)
		var horizontal := sin(a)
		var depth := cos(a)
		for k in rows.size():
			var row: Array = rows[k]
			var left := start + k * (N + 1) + j
			var right := left + N - j * 2
			var p := _row(row, horizontal, depth)
			var x := absf(p.x)
			var y := p.y
			# Put the eye and mouth paint in metres, including the curved temples.
			if p.z < -.034:
				var eye := x - .032
				var lid := y - .012 - eye * .084
				var relief := .006 * _feature(eye, y - .033, .025, .011)
				relief -= .009 * _feature(eye, lid, .022, .015)
				relief += .007 * _feature(eye, lid, .013, .007)
				relief += .002 * _feature(eye, lid + .008, .016, .003)
				relief += .008 * _feature(x - .045, y + .009, .019, .024)
				relief -= .003 * _feature(x - .05, y + .041, .015, .023)
				relief += .011 * _feature(x, y, .009, .032)
				relief += (.015 if tapered else .019) * _feature(x, y + .016, .011, .011)
				relief += .009 * _feature(x - .012, y + .021, .007, .008)
				relief -= .0018 * _feature(x, y + .034, .003, .009)
				relief += .005 * _feature(x, y + .042, .025, .013)
				relief -= .002 * _feature(x + .38 * (y + .025) - .019, y + .036, .004, .014)
				relief += .003 * _feature(x, y + .044, .019, .004)
				relief += .005 * _feature(x, y + .054, .019, .005)
				relief -= .002 * _feature(x, y + .062, .018, .004)
				relief += .007 * _feature(x, y + .082, .027, .016)
				if look == Look.STARTER:
					relief += .004 * _feature(x, y + .013, .012, .018)
					relief += .003 * _feature(x - .013, y + .02, .006, .007)
					relief -= .003 * _feature(x - .027, y + .048, .009, .011)
					relief += .004 * _feature(x, y + .078, .023, .015)
				p.z -= relief * smoothstep(.034, .077, -p.z)
			_vertices[left] = center + p
			_vertices[right] = center + Vector3(-p.x, p.y, p.z)
			_uv[left].x = a
			_uv[right].x = -a
	_smooth_rows(start, N, rows.size())


func _smooth_rows(start: int, n: int, rows: int) -> void:
	for k in range(1, rows - 1):
		var row := start + k * (n + 1)
		for j in n + 1:
			var id := row + j
			var dx := _vertices[row + (j + 1) % n] - _vertices[row + posmod(j - 1, n)]
			var dy := _vertices[id - n - 1] - _vertices[id + n + 1]
			_normals[id] = dx.cross(dy).normalized()


func _hair(cap: bool) -> void:
	var first := _vertices.size()
	var count := _loft(HEAD, Cloth.HAIR, [
		[.146, .012, .021, .009], [.141, .037, .055, .009],
		[.124, .066, .081, .006], [.096, .083, .102, .004],
		[.076, .09, .109, .003], [.049, .091, .109, .003],
		[.019, .089, .108, .003], [-.012, .086, .104, .003],
		[-.034, .082, .098, .002, .78], [-.041, .074, .086, .003, .55]], 40)
	# The lower rings curve around the ears and dip towards the nape.
	for j in count + 1:
		var a := _uv[first + j].x
		var front := smoothstep(1.61, 2.28, absf(a))
		var rear := 1. - smoothstep(.7, 1.51, absf(a))
		var line := -.011 + front * (.074 + .007 * sin(a * 4.) + .004 * cos(a * 9.)) - rear * .054
		if cap:
			line -= front * .012
		for k in range(1, 10):
			var at := first + k * (count + 1) + j
			var y := _uv[at].y
			var layer := clampf((.115 - y) / .15, 0., 1.)
			var wave := sin(6. * a + 29. * y) + .35 * cos(11. * a - 39. * y)
			var p := _vertices[at]
			p.y += layer * layer * (line + .034)
			if not cap:
				p += _normals[at] * (.0019 * wave + .0022 * sin(a * 3. - 22. * y))
				p.x -= .014 * smoothstep(.078, .136, y)
			_vertices[at] = p
	if not _close:
		return
	_smooth_rows(first, count, 10)
	if cap:
		return
	# Round the swept fringe into the crown and tuck its ends under the side part.
	var reverse := -1. if look == Look.RUNNER else 1.
	_loft(HEAD, Cloth.HAIR, [
		[.077, .005, .006, .05], [.067, .014, .016, .028],
		[.045, .025, .033, .003], [.014, .033, .038, -.004],
		[-.026, .034, .036, .001], [-.052, .028, .024, .011],
		[-.069, .017, .017, .029], [-.083, .003, .004, .053]], 22,
		Vector3(-.0005, .099, -.064), Basis(Vector3.FORWARD, reverse * 1.27))
	if look == Look.RUNNER or look == Look.JACKET:
		for s in [-1.,1.]:
			_loft(HEAD, Cloth.HAIR, [
				[.071, .005, .007, 0.], [.044, .013, .014, -.004],
				[.013, .009, .012, -.007], [-.025, .004, .009, -.003],
				[-.067, .001, .002, .013]], 9, Vector3(.081 * s, .002, -.034))


func _head() -> void:
	var cap := look == Look.STARTER or look == Look.DENIM
	_face()
	_hair(cap)
	if cap:
		_loft(HEAD, Cloth.CAP, [
			[.157, .006, .008, .006], [.151, .042, .053, .006],
			[.134, .071, .088, .002], [.107, .09, .112, -.002],
			[.075, .097, .119, -.001], [.054, .098, .118, -.001],
			[.048, .097, .117, -.001], [.045, .09, .113, 0., .6]], 48 if look == Look.STARTER else 32)
		var brim := _vertices.size()
		_loft(HEAD, Cloth.BILL, [
			[.006, .022, .021, 0], [.004, .073, .066, 0],
			[.001, .086, .078, 0], [-.003, .086, .078, 0],
			[-.005, .081, .076, 0, .63]], 28, Vector3(0, .052, -.116), Basis(Vector3.RIGHT, -.085), PI, .77)
		for i in range(brim, _vertices.size()):
			var x := _vertices[i].x
			_vertices[i].y -= 2.3 * x * x
			_normals[i] = (_normals[i] + Vector3(4.6 * x * _normals[i].y, 0, 0)).normalized()
		if _close:
			_loft(HEAD, Cloth.BILL, [[.162, .006, .007, .006], [.156, .009, .01, .006]], 12)
	elif look == Look.JACKET:
		_loft(HEAD, Cloth.HAIR, [
			[.082, .032, .037, .093], [.043, .053, .056, .109],
			[.014, .056, .062, .13], [-.036, .051, .052, .149],
			[-.128, .047, .043, .148], [-.194, .029, .027, .139],
			[-.226, .007, .014, .123]], 20)
		if _close:
			_loft(HEAD, Cloth.TRIM, [[-.005, .054, .058, .141], [-.021, .055, .058, .145]], 18)
	elif look == Look.RUNNER:
		_loft(HEAD, Cloth.HAIR, [
			[.132, .021, .028, .095], [.112, .049, .056, .105],
			[.08, .059, .061, .107], [.047, .047, .045, .103],
			[.032, .021, .018, .094]], 20)
		if _close:
			_loft(HEAD, Cloth.TRIM, [[.091, .059, .062, .107], [.083, .06, .063, .107]], 20)
	if not _close:
		return
	for s in [-1., 1.]:
		_loft(HEAD, Cloth.EAR, [
			[.027, .005, .01, .004], [.02, .01, .016, 0],
			[.003, .012, .018, 0], [-.016, .01, .014, -.002],
			[-.029, .006, .009, -.004], [-.031, .003, .005, -.004]], 14,
			Vector3(.081 * s, -.001, .002), Basis(Vector3.BACK, -.116 * s))
		if cap:
			var hinge := Basis(Vector3.UP, -.38 * s)
			if look == Look.STARTER:
				_loft(HEAD, Cloth.FRAME, [
					[.03, .039, .005, .002], [.023, .043, .007, .003],
					[.009, .042, .008, .004], [-.005, .034, .008, .004],
					[-.011, .022, .005, .004], [-.0115, .015, .002, .004]],
					24, Vector3(.04 * s, 0, -.108), hinge, PI, .73)
			_loft(HEAD, Cloth.EYEWEAR, [
				[.032, .024, .004, .001], [.030, .039, .008, .001],
				[.025, .041, .009, .001], [.01, .04, .009, .002],
				[-.003, .032, .009, .002], [-.008, .023, .005, .002],
				[-.009, .015, .003, .002]], 22, Vector3(.04 * s, 0, -.108), hinge, PI, .73)
			_loft(HEAD, Cloth.FRAME, [
				[.034, .03, .005, 0], [.032, .042, .008, 0],
				[.027, .041, .008, 0]], 14, Vector3(.04 * s, 0, -.109), hinge, PI, .7)
			_loft(HEAD, Cloth.FRAME, [
				[.028, .004, .071, 0], [.025, .005, .072, 0],
				[.02, .004, .064, 0]], 10, Vector3(.082 * s, 0, -.036), Basis(Vector3.UP, .083 * s))
			_loft(HEAD, Cloth.ZIP, [
				[.028, .005, .006, 0], [.023, .005, .006, 0]], 8, Vector3(.078 * s, 0, -.093))
	if cap:
		_loft(HEAD, Cloth.FRAME, [
			[.029, .018, .005, -.116], [.023, .017, .005, -.116]], 10)


func _arm(side: int) -> void:
	var longsleeve := look == Look.DENIM or look == Look.JACKET
	var exposed := Cloth.SLEEVE if longsleeve else Cloth.SKIN
	var s := 1. if side == RIGHT else -1.
	var slim := look == Look.RUNNER or look == Look.JACKET
	var cap := _vertices.size()
	var arm := [
		[.047, .0001, .0001, -.003], [.041, .029, .038, -.003],
		[.019, .057, .064, 0], [-.018, .067, .069, .004], [-.074, .065, .073, .004]
	] if look == Look.RUNNER else []
	arm.append_array([
		[-.127, .059, .067, .003, .79],
		[-.163, .057, .069, .001], [-.192, .058, .066, .001],
		[-.231, .051, .058, .007], [-.273, .046, .05, .006],
		[-.307, .045, .05, .003]])
	if look == Look.STARTER:
		# Cap the shoulder seam under the sleeve when the arm is above
		# horizontal. The flag arm carries its fabric higher.
		var lift := .018 if side == RIGHT else -.007
		_loft(CHEST, Cloth.SLEEVE, [
			[.066, .02, .027, 0], [.058, .05, .057, 0],
			[.042, .073, .075, 0], [.016, .086, .082, .002],
			[-.022, .082, .087, .004], [-.052, .058, .076, .002],
			[-.074, .032, .052, 0]], 20, Vector3(.177 * s, .445 + lift, -.006))
	_loft(side + ARM, exposed, arm, 16)
	if look != Look.RUNNER:
		_loft(side + ARM, Cloth.SLEEVE, [
			[.055, .0001, .0001, .001], [.05, .032, .037, .002], [.036, .056, .059, .002],
			[.015, .073, .076, .002], [-.033, .075, .08, .003],
			[-.09, .075, .081, .002], [-.133, .07, .077, .001, .92],
			[-.142, .073, .078, .001], [-.153, .071, .077, .001],
			[-.156, .064, .069, .001, .63]], 18)
	_loft(side + ELBOW, exposed, [
		[.047, .021, .024, 0], [.027, .042, .047, .004], [.007, .05, .055, .004],
		[-.013, .05, .055, .003], [-.031, .043, .048, .001], [-.048, .027, .03, .001]], 14)
	_loft(side + FOREARM, exposed, [
		[.008, .046, .052, .003], [-.033, .052, .059, .003],
		[-.069, .052, .062, 0], [-.108, .048, .057, -.002],
		[-.156, .041, .048, -.001], [-.196, .036, .04, .001],
		[-.251, .03, .032, 0], [-.283, .028, .03, 0]], 16)
	if look == Look.STARTER and side == LEFT:
		_loft(side + FOREARM, Cloth.BAND, [
			[-.205, .036, .04, 0], [-.21, .04, .044, 0],
			[-.241, .037, .041, 0], [-.245, .033, .037, 0]], 18)
	if longsleeve:
		_loft(side + FOREARM, Cloth.TRIM, [
			[-.212, .038, .042, 0], [-.217, .041, .045, 0],
			[-.246, .035, .038, 0], [-.254, .034, .037, 0, .76]], 14)
	if slim:
		for i in range(cap, _vertices.size()):
			var origin := rest(_bones[4 * i])
			var p := _vertices[i] - origin
			_vertices[i] = origin + Vector3(p.x * .88, p.y, p.z * .88)
	var grasp := look == Look.STARTER and side == RIGHT
	if not _close:
		_loft(side + HAND, Cloth.SKIN, [
			[.016, .028, .03, 0], [-.047, .04, .032, 0],
			[-.096 if grasp else -.116, .035, .019, -.012],
			[-.105 if grasp else -.141, .021, .013, -.019]], 8)
		return
	_loft(side + HAND, Cloth.PALM, [
		[.016, .027, .03, 0], [-.013, .032, .025, .002],
		[-.037, .04, .023, .001], [-.058, .043, .021, .001],
		[-.072, .041, .018, .003], [-.081, .033, .012, .002]], 14)
	if grasp:
		_loft(side + HAND, Cloth.PALM, [
			[.012, .007, .01, 0], [-.012, .016, .018, -.009],
			[-.031, .016, .017, -.026], [-.049, .012, .014, -.037],
			[-.063, .012, .013, -.044], [-.077, .01, .011, -.046], [-.083, .004, .006, -.045]],
			10, Vector3(-.029, -.019, .001), Basis(Vector3.FORWARD, -.28))
	else:
		_loft(side + HAND, Cloth.PALM, [
			[.01, .01, .012, 0], [-.011, .016, .016, -.005],
			[-.039, .013, .013, -.008], [-.059, .01, .011, -.012],
			[-.065, .005, .006, -.014]],
			10, Vector3(-s * .029, -.035, -.009), Basis(Vector3.FORWARD, .39 * s))
	for i in 4:
		var x := (i - 1.5) * .0191 * s
		if grasp:
			_flag_grip(side + HAND, x)
			continue
		var length := .16 - .007 * absf(i - 1) - (.012 if i == 3 else 0.)
		var start := _vertices.size()
		var fingers := [
			[-.06, .009, .01, .001, .75], [-.076, .0106, .013, .002],
			[-.102, .009, .011, -.002], [-.112, .0093, .011, -.004, .82],
			[-length + .022, .0085, .009, -.009 - i * .002],
			[-length + .008, .008, .008, -.016 - i * .003],
			[-length, .0001, .0001, -.018 - i * .003]]
		_loft(side + HAND, Cloth.FINGER, fingers, 9, Vector3(x, 0, 0),
			Basis(Vector3.BACK, x * .97))
		if look != Look.STARTER:
			_curl(side + HAND, start, x, fingers)


# Keep an open-palm target on the existing skeleton. The same single
# surface curls around knuckles and fingertips for running and swatting.
func _curl(bone: int, first: int, x: float, profile: Array) -> void:
	var joint := rest(bone) + Vector3(x, -.06, 0)
	var previous := Vector3.ZERO
	for k in profile.size():
		var rot := Basis(Vector3.RIGHT, [0., .44, .87, 1.53, 2.18, 2.81, 3.07][k])
		var here := Vector3(x, profile[k][0], profile[k][3])
		if k > 0:
			joint += rot * Vector3.DOWN * here.distance_to(previous)
		for j in 10:
			var idx := first + k * 10 + j
			_fingers.append(idx)
			_open_vertices.append(_vertices[idx])
			_open_normals.append(_normals[idx])
			var ring := _vertices[idx] - rest(bone) - here
			_vertices[idx] = joint + rot * Vector3(ring.x, 0., ring.z)
			_normals[idx] = rot * _normals[idx]
		previous = here


# Turn the cross section with the knuckle instead of inverting the end
# of the finger on the return side of the flagstaff.
func _flag_grip(bone: int, x: float) -> void:
	const SIZE := [.002, .01, .0104, .0107, .0108, .0098, .009, .0087, .0077, .0001]
	var rows := []
	for i in SIZE.size():
		rows.append([-i * .011, SIZE[i], SIZE[i], 0., .82 if i in [0, 3, 7] else 1.])
	var start := _vertices.size()
	var anchor := rest(bone) + FLAG_CENTER + Vector3(x, 0., 0.)
	_loft(bone, Cloth.FINGER, rows, 9)
	for i in SIZE.size():
		var a := lerpf(-1.01, 3.55, float(i) / (SIZE.size() - 1))
		var turn := Basis(Vector3.RIGHT, a)
		for j in 10:
			var idx := start + i * 10 + j
			var p := _vertices[idx] - rest(bone)
			_vertices[idx] = anchor + turn * Vector3(p.x, 0., p.z + .024)
			_normals[idx] = turn * _normals[idx]
			_uv[idx].y = -.061 - i * .01


func _leg(side: int) -> void:
	var shorts := look == Look.RUNNER or look == Look.TEE
	var calf := Cloth.SKIN if shorts else Cloth.TROUSERS
	_loft(side + THIGH, Cloth.TROUSERS, [
		[.041, .051, .065, 0], [-.022, .077, .098, .004],
		[-.124, .088, .103, .002], [-.227, .08, .086, -.003],
		[-.293, .075, .078, -.003], [-.353, .065, .071, -.003],
		[-.414, .063, .066, .001]], 16)
	if look == Look.STARTER:
		_work_trousers(side)
		return
	_loft(side + KNEE, calf, [
		[.051, .061, .065, -.002], [.009, .065, .07, -.003],
		[-.035, .058, .064, -.002], [-.061, .054, .062, .001]], 12)
	_loft(side + SHIN, calf, [
		[.019, .057, .064, 0], [-.085, .056, .064, .005],
		[-.149, .061, .076, .012], [-.221, .052, .06, .007],
		[-.331, .039, .045, .003], [-.418, .035, .047, -.002]], 14)
	_loft(side + SHIN, Cloth.TRIM if shorts else Cloth.TROUSERS, [
		[-.252, .045, .052, .005], [-.26, .051, .055, .006],
		[-.327, .041, .05, .003], [-.371, .041, .05, .002]], 12)
	_loft(side + BOOT, Cloth.SHOE, [
		[.038, .038, .048, -.001], [.012, .049, .064, -.002],
		[-.014, .052, .092, -.027], [-.032, .056, .127, -.064],
		[-.053, .055, .135, -.068]], 16, Vector3.ZERO, Basis.IDENTITY, PI, .73)
	_loft(side + BOOT, Cloth.SOLE, [
		[-.046, .055, .134, -.068], [-.05, .058, .138, -.069],
		[-.073, .056, .136, -.068]], 16, Vector3.ZERO, Basis.IDENTITY, PI, .72)



func _work_trousers(side: int) -> void:
	var s := 1. if side == RIGHT else -1.
	_loft(side + THIGH, Cloth.POCKET, [
		[.066, .055, .012, 0], [.062, .062, .015, 0],
		[.031, .06, .016, 0], [.027, .058, .014, 0, .59],
		[.021, .057, .018, .004], [-.055, .055, .018, .006],
		[-.063, .049, .017, .009], [-.068, .047, .009, .01, .64]],
		16, Vector3(.076 * s, -.199, -.019), Basis(Vector3.UP, -1.37 * s), PI, .45)
	_loft(side + KNEE, Cloth.TROUSERS, [
		[.061, .06, .061, -.002, .77], [.035, .071, .079, -.004],
		[.013, .068, .073, -.006], [.002, .068, .074, -.006, .86],
		[-.021, .07, .074, -.004], [-.042, .066, .07, .002],
		[-.062, .061, .062, .004, .76]], 18)
	var hem := _vertices.size()
	var segments := _loft(side + SHIN, Cloth.TROUSERS, [
		[.014, .059, .068, 0], [-.037, .067, .071, .005], [-.061, .066, .071, .004],
		[-.09, .064, .074, .007], [-.15, .067, .079, .011], [-.23, .061, .071, .009],
		[-.285, .057, .063, .006], [-.301, .06, .066, .007], [-.32, .057, .062, .005, .83],
		[-.342, .061, .068, .004], [-.36, .058, .062, .002], [-.38, .061, .069, -.003],
		[-.387, .057, .067, -.003], [-.39, .046, .06, -.002, .51]], 18)
	# Break up the lower folds and drape the hem over the boot.
	for i in range(hem, _vertices.size()):
		var a := _uv[i].x * s
		var y := _uv[i].y
		var tuck := smoothstep(.159, .296, -y)
		_vertices[i].y += tuck * (.009 * sin(2. * a + y * 27.) + .006 * cos(a * 3. + y * 17.))
		_vertices[i].z -= .014 * smoothstep(.315, .386, -y)
	_smooth_rows(hem, segments, 14)
	_loft(side + BOOT, Cloth.SHOE, [
		[.103, .043, .054, .002], [.055, .053, .066, 0], [.014, .057, .08, -.01],
		[-.009, .059, .102, -.032], [-.019, .062, .132, -.061],
		[-.035, .063, .142, -.07], [-.05, .064, .142, -.069]],
		20, Vector3.ZERO, Basis.IDENTITY, PI, .74)
	_loft(side + BOOT, Cloth.SOLE, [
		[-.043, .063, .139, -.067], [-.048, .066, .144, -.07],
		[-.068, .066, .145, -.071], [-.073, .063, .139, -.067]], 20, Vector3.ZERO, Basis.IDENTITY, PI, .74)
