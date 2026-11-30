extends RefCounted
## Geometry in metres, longitudinal coordinate d = -z.
const LENGTH: float = 420.0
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

func center_at(d: float) -> float:
	return 5.5*sin(d*0.027)-2.2*sin(d*0.059)

func height_at(d: float) -> float:
	# Continuous canal floor, no hidden vertical step at its entrance/exit.
	if d < 155.0:
		return 16.0 - d*0.085 + 1.4*exp(-pow((d-143.0)/4.0,2.0))
	if d < 260.0:
		return 16.0-155.0*0.085 + 1.4*exp(-9.0)
	return 16.0-155.0*0.085 + 1.4*exp(-9.0) - (d-260.0)*0.07

func bank_at(d: float, offset: float) -> float:
	var blend: float = smoothstep(325.0,342.0,d) * (1.0-smoothstep(405.0,420.0,d))
	return 0.105 * offset*offset*blend

func tangent_at(d: float) -> Vector3:
	return Vector3(center_at(d+0.5)-center_at(d-0.5),0,-1).normalized()

func point(d: float, offset: float = 0.0) -> Vector3:
	return Vector3(center_at(d)+offset,height_at(d)+bank_at(d,offset),-d)

func grip_at(d: float) -> float:
	match sector(d):
		0: return 16.0
		3: return 11.0
		5: return 8.0
		_: return 25.0
