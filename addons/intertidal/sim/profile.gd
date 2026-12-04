extends RefCounted

## Initial intertidal bed. Distances and heights are metres.
static func height(x: float, z: float) -> float:
	var shoreline := 2.94 + 0.18 * sin(1.13 * x) + 0.16 * cos(0.47 * x)
	var cross_shore := z - shoreline
	var base := maxf(-0.26, cross_shore * 0.085) + 0.027 * sin(x * 2.1 + z * 1.6) * sin(z * 1.15)
	var bend := 0.13 * sin(x * 1.7 + z * 1.05) + 0.041 * sin(4.6 * x - 2.8 * z)
	var phase := TAU * (z * 4.5 + x * 1.2 + bend + 0.14 * sin(x * 3.6 + z * 2.14))
	# A crest gains or loses one wavelength around each phase defect.
	phase += atan2(z - 4.18, x - 3.65) - atan2(z - 4.70, x - 4.32)
	phase += atan2(z - 3.45, x - 2.76) - atan2(z - 3.29, x - 3.18)
	var crest := (0.5 + 0.5 * sin(phase + 0.28 * sin(phase))) ** 2.1
	var banks := smoothstep(-0.6, 0.55, sin(1.6 * x + 0.85 * z) + 0.64 * cos(1.5 * z - x))
	var ripple_zone := smoothstep(-1.9,-0.48,cross_shore) * (0.62+0.38*sin(1.51*x-1.29*z))
	var relief := (0.005 + 0.019 * banks) * ripple_zone
	return base + relief * (crest - 0.34)

static func build(side: int, cell: float) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(side * side * 4)
	for row in side:
		var z := (row + 0.5) * cell
		for col in side:
			var x := (col + 0.5) * cell
			var h := height(x, z)
			var wet := clampf(1.0 - smoothstep(0.025,0.265,h) + 0.035 * sin(x * 2.2 - z), 0.06, 1.0)
			var i := (row * side + col) * 4
			field[i] = h
			field[i + 1] = wet
			field[i + 2] = lerpf(0.22, 0.82, wet)
	return field
