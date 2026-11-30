extends RefCounted
## Longitudinal design units. One unit corresponds to 1.5 world metres.
const LENGTH: float = 660.0
const LONG_SCALE: float = 1.5
const REAL_LENGTH: float = LENGTH * LONG_SCALE
const HALF_WIDTH: float = 4.2
const MESH_END: int = 666
const SECTOR_ENDS: Array[float] = [45.0, 145.0, 206.0, 392.0, 486.0, LENGTH]
const CHECKPOINTS: Array[float] = [2.0, 46.0, 146.0, 208.0, 395.0, 488.0]
const BOOSTS: Array[float] = [192.0, 285.0, 571.0, 621.0]
const SECTOR_NAMES: Array[String] = ["Pont de pierre", "Place enneigée", "Sous les arches",
	"Canal turquoise", "Quartier enneigé", "Glace incurvée"]

func sector(d: float) -> int:
	for i: int in range(SECTOR_ENDS.size() - 1):
		if d < SECTOR_ENDS[i]:
			return i
	return SECTOR_ENDS.size() - 1

func width_at(d: float) -> float:
	var market := smoothstep(55.0, 74.0, d) * (1.0 - smoothstep(126.0, 144.0, d))
	var canal := smoothstep(246.0, 258.0, d) * (1.0 - smoothstep(349.0, 374.0, d))
	var alley := smoothstep(413.0, 430.0, d) * (1.0 - smoothstep(464.0, 484.0, d))
	var ice := smoothstep(495.0, 512.0, d) * (1.0 - smoothstep(610.0, 638.0, d))
	return HALF_WIDTH + 2.15 * market + 1.05 * canal + 2.0 * alley + 0.95 * ice

func distance_at(z: float) -> float:
	return -z/LONG_SCALE

func center_at(d: float) -> float:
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
	var ice_ramp := 0.64 * exp(-pow((d - 619.0) / 4.0, 2.0))
	return floor_height - (d - exit) * 0.102 + ice_ramp

func bank_at(d: float, offset: float) -> float:
	var blend := smoothstep(486.0, 515.0, d) * (1.0 - smoothstep(603.0, 619.0, d))
	var final_turn := smoothstep(633.0, 641.0, d) * (1.0 - smoothstep(647.0, LENGTH, d))
	return 0.087 * offset * offset * maxf(blend, final_turn * 0.60)

func tangent_at(d: float) -> Vector3:
	return Vector3(center_at(d+0.5)-center_at(d-0.5),0,-LONG_SCALE).normalized()

func point(d: float, offset: float = 0.0) -> Vector3:
	return Vector3(center_at(d)+offset,height_at(d)+bank_at(d,offset),-d*LONG_SCALE)

func grip_at(d: float) -> float:
	match sector(d):
		0: return 16.0
		3: return 11.0
		5: return 8.0
		_: return 25.0
