extends "res://scripts/gameplay/track_geometry.gd"
## Data-driven track for Venice 02-05. A stage is a chain of sections; every quantity is
## pre-sampled every 0.25 design unit (1 unit = 1.5 m) so runtime queries are O(1) lookups
## and continuity at section joints is guaranteed by construction.

const STEP := 0.25

var sections: Array = []      # [length, surface, half_width, center, slope, bank, label, walk]
var ramps: Array = []         # [d, height, sigma]
var docks: Array = []         # [start, end, side, from_offset, lift]
var lots: Array = []
var names: Array[String] = []
var _starts := PackedFloat32Array()
var _center := PackedFloat32Array()
var _height := PackedFloat32Array()
var _width := PackedFloat32Array()
var _bank := PackedFloat32Array()
var _walk := PackedFloat32Array()
var _surface := PackedInt32Array()
var _quay := PackedFloat32Array()

func setup(data: Dictionary) -> void:
	stage_id = int(data["id"])
	sections = data["sections"]
	ramps = data.get("ramps", [])
	docks = data.get("docks", [])
	lots = data.get("lots", [])
	var total := 0.0
	_starts.clear()
	for section: Array in sections:
		_starts.append(total)
		total += float(section[0])
		names.append(str(section[6]))
	length = total
	mesh_end = int(total) + 6
	gap_start = -1
	gap_end = -1
	var marks: Array[float] = [2.0]
	for start: float in _starts:
		if start > 10.0:
			marks.append(start + 2.0)
	checkpoints = marks
	var b: Array[float] = []
	for value: float in data.get("boosts", []):
		b.append(value)
	boosts = b
	_sample(int(ceil((total + 12.0) / STEP)) + 1)

func _sample(count: int) -> void:
	_center.resize(count)
	_height.resize(count)
	_width.resize(count)
	_bank.resize(count)
	_walk.resize(count)
	_surface.resize(count)
	var h := 32.0
	for i: int in range(count):
		var d := float(i) * STEP - 8.0
		var index := _section_index(d)
		var section: Array = sections[index]
		var start: float = _starts[index] if d >= 0.0 else -8.0
		var span: float = float(section[0]) if d >= 0.0 else 8.0
		var t := clampf((d - start) / span, 0.0, 1.0)
		var prev_center: float = 0.0 if index == 0 or d < 0.0 else float(sections[index - 1][3])
		var ease := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		_center[i] = lerpf(prev_center, float(section[3]), ease)
		# Width and bank blend over the first 10 units of each section.
		var blend := smoothstep(0.0, minf(10.0, span * 0.5), d - start)
		var prev: Array = sections[maxi(index - 1, 0)]
		_width[i] = lerpf(float(prev[2]), float(section[2]), blend)
		_bank[i] = lerpf(float(prev[5]), float(section[5]), blend)
		_walk[i] = lerpf(float(prev[7]), float(section[7]), blend)
		_surface[i] = int(section[1])
		if i > 0:
			# Slopes blend across 6 units so the floor never kinks at a joint.
			var slope_blend := smoothstep(0.0, minf(6.0, span * 0.5), d - start)
			h -= lerpf(float(prev[4]), float(section[4]), slope_blend) * STEP
		_height[i] = h
	# Quay walls rise smoothly around water so pavements never step at a joint.
	_quay.resize(count)
	var reach := int(5.0 / STEP)
	for i: int in range(count):
		var lift := 0.0
		for k: int in range(maxi(0, i - reach), mini(count, i + reach + 1)):
			if _surface[k] == 3:
				lift = maxf(lift, 1.0 - float(absi(k - i)) / float(reach + 1))
		_quay[i] = smoothstep(0.0, 1.0, lift)

func _section_index(d: float) -> int:
	for i: int in range(sections.size() - 1, -1, -1):
		if d >= _starts[i]:
			return i
	return 0

func _lookup(table: PackedFloat32Array, d: float) -> float:
	var f := (d + 8.0) / STEP
	var i := clampi(floori(f), 0, table.size() - 2)
	return lerpf(table[i], table[i + 1], clampf(f - float(i), 0.0, 1.0))

func surface(d: float) -> int:
	var i := clampi(roundi((d + 8.0) / STEP), 0, _surface.size() - 1)
	return _surface[i]

func sector(d: float) -> int:
	return surface(d)

func section_at(d: float) -> int:
	return _section_index(d)

func label_at(d: float) -> String:
	return names[_section_index(clampf(d, 0.0, length - 0.01))]

func width_at(d: float) -> float:
	return _lookup(_width, d)

func center_at(d: float) -> float:
	return _lookup(_center, d)

func height_at(d: float) -> float:
	var h := _lookup(_height, d)
	for ramp: Array in ramps:
		var x := (d - float(ramp[0])) / float(ramp[2])
		if absf(x) < 4.0:
			h += float(ramp[1]) * exp(-x * x)
	return h

func bank_at(d: float, offset: float) -> float:
	var lift := 0.0
	for dock: Array in docks:
		var on := smoothstep(float(dock[0]), float(dock[0]) + 6.0, d) * (1.0 - smoothstep(float(dock[1]) - 6.0, float(dock[1]), d))
		if on > 0.0:
			lift += on * smoothstep(float(dock[3]), float(dock[3]) + 1.8, offset * float(dock[2])) * float(dock[4])
	return lift + _lookup(_bank, d) * offset * offset

func walk_width(d: float) -> float:
	return _lookup(_walk, d)

func quay_lift(d: float) -> float:
	return _lookup(_quay, d)

func narrow_bank(_d: float) -> bool:
	return false

func city_lots() -> Array:
	return lots

func sector_start(index: int) -> float:
	return _starts[index]
