extends RefCounted
## Geometry in metres, longitudinal coordinate d = -z.
const LENGTH: float = 420.0
const LONG_SCALE: float = 1.5
const REAL_LENGTH: float = LENGTH*LONG_SCALE
const HALF_WIDTH: float = 4.2
const CHECKPOINTS: Array[float] = [2.0,46.0,111.0,156.0,261.0,326.0]
const BOOSTS: Array[float] = [145.0,212.0,375.0]
const SECTOR_NAMES: Array[String] = ["Pont de pierre","Place enneigée","Sous les arches","Canal turquoise","Quartier enneigé","Glace incurvée"]

func sector(d: float) -> int:
	if d < 45.0: return 0
	if d < 110.0: return 1
	if d < 155.0: return 2
	if d < 260.0: return 3
	if d < 325.0: return 4
	return 5

func distance_at(z: float) -> float:
	return -z/LONG_SCALE

func center_at(d: float) -> float:
	return 7.0*sin(d*0.027)-3.0*sin(d*0.059)

func height_at(d: float) -> float:
	# Continuous canal floor, no hidden vertical step at its entrance/exit.
	if d < 155.0:
		return 25.0 - d*0.14 + 2.0*exp(-pow((d-143.0)/4.0,2.0))
	if d < 260.0:
		return 25.0-155.0*0.14 + 2.0*exp(-9.0)
	return 25.0-155.0*0.14 + 2.0*exp(-9.0) - (d-260.0)*0.115

func bank_at(d: float, offset: float) -> float:
	var blend: float = smoothstep(325.0,342.0,d) * (1.0-smoothstep(405.0,420.0,d))
	return 0.105 * offset*offset*blend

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
