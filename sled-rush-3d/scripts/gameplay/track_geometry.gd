extends RefCounted
## Longitudinal design units. One unit corresponds to 1.5 world metres.
const HARBOR_START := 392.0
const HARBOR_END := 560.0
const HARBOR_LENGTH := HARBOR_END - HARBOR_START
const FINAL_GAP_START := 796
const FINAL_GAP_END := 806
const LENGTH: float = 828.0
const LONG_SCALE: float = 1.5
const REAL_LENGTH: float = LENGTH * LONG_SCALE
const HALF_WIDTH: float = 4.2
const MESH_END: int = 834
const SECTOR_ENDS: Array[float] = [45.0, 145.0, 206.0, HARBOR_END, 654.0, LENGTH]
const CHECKPOINTS: Array[float] = [2.0, 46.0, 146.0, 208.0, 395.0, 563.0, 656.0, 781.0]
const BOOSTS: Array[float] = [192.0, 285.0, 739.0, 789.0]
const SECTOR_NAMES: Array[String] = ["Pont de pierre", "Place enneigée", "Sous les arches",
	"Canal turquoise", "Quartier enneigé", "Glace incurvée"]

# Instance-level description shared by every stage. Venice 01 keeps its historic constants;
# res://scripts/campaign/stage_track.gd overrides these for Venice 02-05.
var stage_id := 1
var length: float = LENGTH
var mesh_end: int = MESH_END
var gap_start: int = FINAL_GAP_START
var gap_end: int = FINAL_GAP_END
var checkpoints: Array[float] = CHECKPOINTS
var boosts: Array[float] = BOOSTS

## Surface kind used by physics, audio and particles: 0 stone, 1 snow square, 2 arcade stone,
## 3 water, 4 snow street, 5 curved ice. For Venice 01 it equals the historic sector index.
func surface(d: float) -> int:
	return sector(d)

func is_water(d: float) -> bool:
	return surface(d) == 3

func is_ice(d: float) -> bool:
	return surface(d) == 5

func label_at(d: float) -> String:
	if d >= HARBOR_START and d < HARBOR_END:
		return "Port des gondoles"
	return SECTOR_NAMES[sector(d)]

# Street hooks used by the shared streetscape kit.
func walk_width(d: float) -> float:
	var square := smoothstep(45.0, 54.0, d) * (1.0 - smoothstep(121.0, 143.0, d))
	return 3.1 + 3.7 * square

func quay_lift(d: float) -> float:
	return smoothstep(201.0, 210.0, d) * (1.0 - smoothstep(552.0, 565.0, d))

func narrow_bank(d: float) -> bool:
	return d >= 8.0 and d <= 26.0

func city_lots() -> Array:
	return [[34.0, 44.0, 0], [50.0, 143.0, 1], [151.0, 204.0, 2], [214.0, 555.0, 3],
		[566.0, 652.0, 4], [665.0, 825.0, 5]]

func sector(d: float) -> int:
	for i: int in range(SECTOR_ENDS.size() - 1):
		if d < SECTOR_ENDS[i]:
			return i
	return SECTOR_ENDS.size() - 1

func old_distance(d: float) -> float:
	return d - clampf(d - HARBOR_START, 0.0, HARBOR_LENGTH)

func width_at(d: float) -> float:
	var harbor := smoothstep(392.0, 412.0, d) * (1.0 - smoothstep(538.0, HARBOR_END, d))
	d = old_distance(d)
	var market := smoothstep(55.0, 74.0, d) * (1.0 - smoothstep(126.0, 144.0, d))
	var canal := smoothstep(246.0, 258.0, d) * (1.0 - smoothstep(349.0, 374.0, d))
	var alley := smoothstep(413.0, 430.0, d) * (1.0 - smoothstep(464.0, 484.0, d))
	var ice := smoothstep(495.0, 512.0, d) * (1.0 - smoothstep(610.0, 638.0, d))
	return HALF_WIDTH + 2.15 * market + 1.05 * canal + 2.0 * alley + 0.95 * ice + 3.85 * harbor

func distance_at(z: float) -> float:
	return -z/LONG_SCALE

func center_at(d: float) -> float:
	if d > HARBOR_START and d < HARBOR_END:
		var t := (d - HARBOR_START) / HARBOR_LENGTH
		var edge := HARBOR_START + 6.0 * sin(TAU * t)
		return 7.0 * sin(edge * 0.027) - 3.0 * sin(edge * 0.059) + sin(TAU * t) * pow(sin(PI * t), 2.0) * 8.0
	d = old_distance(d)
	return 7.0 * sin(d * 0.027) - 3.0 * sin(d * 0.059) + (
		smoothstep(495.0, 550.0, d) * (1.0 - smoothstep(625.0, 654.0, d)) * sin(d * 0.062) * 3.1
	)

func height_at(d: float) -> float:
	# Match the floor at both ends of the canal. Ramps are smooth ridges.
	var entry := SECTOR_ENDS[2]
	var exit := SECTOR_ENDS[3]
	if d < entry:
		var ramp := 2.0 * exp(-pow((d - 190.0) / 5.4, 2.0)) * (1.0 - smoothstep(202.0, entry, d))
		return 25.0 - d * 0.105 + ramp
	var floor_height := 25.0 - entry * 0.105
	if d < exit:
		return floor_height
	var ice_ramp := 0.64 * exp(-pow((d - 787.0) / 4.0, 2.0))
	return floor_height - (d - exit) * 0.102 + ice_ramp

func bank_at(d: float, offset: float) -> float:
	var wharf := smoothstep(402.0, 417.0, d) * (1.0 - smoothstep(536.0, 552.0, d))
	var dock := wharf * smoothstep(3.1, 5.2, -offset) * 0.38
	var stairs := smoothstep(603.0, 607.0, d) * (1.0 - smoothstep(619.0, 625.0, d))
	var steps := stairs * smoothstep(2.0, 3.3, -offset) * pow(maxf(sin((d - 606.0) * 1.12), 0.0), 2.0) * 0.20
	d = old_distance(d)
	var blend: float = smoothstep(486.0, 515.0, d) * (1.0 - smoothstep(603.0, 619.0, d))
	var final_turn: float = smoothstep(638.0, 648.0, d) * (1.0 - smoothstep(653.0, 660.0, d))
	return dock + steps + 0.087 * offset * offset * maxf(blend, final_turn * 0.60)

func tangent_at(d: float) -> Vector3:
	return Vector3(center_at(d+0.5)-center_at(d-0.5),0,-LONG_SCALE).normalized()

func point(d: float, offset: float = 0.0) -> Vector3:
	return Vector3(center_at(d)+offset,height_at(d)+bank_at(d,offset),-d*LONG_SCALE)

func grip_at(d: float) -> float:
	match surface(d):
		0: return 16.0
		3: return 11.0
		5: return 8.0
		_: return 25.0
