extends RefCounted
## Venice campaign: five stages in one destination. Distances are design units (1 u = 1.5 m).
## Section = [length, surface, half_width, center, slope, ice_bank, label, sidewalk]
## Surfaces: 0 stone, 1 snow square, 2 arcade stone, 3 water, 4 snow street, 5 curved ice.

const COUNT := 5
const VERSION := 1

const NAMES: Array[String] = [
	"Le Pont des cloches", "Le marché du Rialto", "La régate du Grand Canal",
	"Le Carnaval des lanternes", "Le Dernier Saut sur la lagune",
]
const NAMES_AR: Array[String] = [
	"جسر الأجراس", "سوق ريالتو", "سباق القناة الكبرى", "كرنفال الفوانيس", "القفزة الأخيرة على البحيرة",
]
## Venice passport: one stamp per stage, each behind an observable clue.
const STAMPS: Array[String] = ["Pont", "Chariot", "Rame", "Masque", "Fanion"]
const STAMPS_AR: Array[String] = ["الجسر", "العربة", "المجداف", "القناع", "الراية"]
## Stamp placement: [d, lane offset, height above the surface].
const STAMP_SPOTS: Array = [[96.0, -4.3, 0.9], [222.0, -5.3, 0.9], [431.0, 6.6, 2.4], [463.0, -4.6, 0.9], [1336.0, 4.4, 0.9]]
## Signature passages for targeted training: [label, start d (with approach), end d].
const PASSAGES: Array = [
	["Le rideau de neige", 40.0, 130.0], ["La galerie et le chariot", 140.0, 290.0],
	["Le sillage de la régate", 270.0, 575.0], ["La ruelle des lanternes", 360.0, 500.0],
	["Le dernier saut", 1180.0, 1440.0],
]
const PASSAGES_AR: Array[String] = ["ستار الثلج", "الرواق والعربة", "أثر سباق القوارب", "زقاق الفوانيس", "القفزة الأخيرة"]
## Gold needs no recovery and a time at or under the first value; silver needs the second.
const MEDALS: Array = [[44.0, 49.0], [61.0, 67.0], [62.0, 68.0], [65.0, 71.0], [80.5, 87.0]]
const CHALLENGES: Array[String] = [
	"", "Franchis la galerie sans choc", "Gagne la régate",
	"Passe les trois lanternes de la ruelle", "Réussis le saut final et finis avec un combo",
]

static func title(index: int, arabic := false) -> String:
	return ("البندقية %02d — %s" if arabic else "Venise %02d — %s") % [index + 1, (NAMES_AR if arabic else NAMES)[index]]

static func stage(index: int) -> Dictionary:
	match index:
		1: return _rialto()
		2: return _regatta()
		3: return _cannaregio()
		4: return _lagoon()
	return {}

static func _rialto() -> Dictionary:
	return {
		"id": 2,
		"sections": [
			[60, 0, 4.4, 0.0, 0.10, 0.0, "Quai de livraison", 3.4],
			[80, 4, 4.6, 6.0, 0.09, 0.0, "Ruelle des marchands", 3.1],
			[150, 1, 8.2, 2.0, 0.06, 0.0, "Place du marché", 6.6],
			[120, 2, 5.0, -5.0, 0.08, 0.0, "Galeries couvertes", 3.0],
			[90, 4, 4.4, 3.0, 0.11, 0.0, "Calle del Sale", 3.1],
			[140, 4, 4.6, 7.0, 0.09, 0.0, "Traverse des drapiers", 3.1],
			[150, 1, 7.2, -2.0, 0.07, 0.0, "Campo delle Erbe", 5.6],
			[110, 2, 5.4, 4.0, 0.09, 0.0, "Arcades du Rialto", 3.2],
			[120, 4, 4.6, -4.0, 0.10, 0.0, "Descente des orfèvres", 3.1],
			[100, 0, 5.4, 0.0, 0.06, 0.0, "Rive du grand pont", 3.4],
		],
		"ramps": [[548.0, 1.7, 5.0], [760.0, 1.5, 4.6]],
		"boosts": [120.0, 545.0, 755.0, 1060.0],
		# Choice: the left lane of the square is a pillared gallery, shorter to the exit turbo.
		"routes": [["Galerie", 222.0, -1.0, 2.6, 70.0, Color("#e8a940"), ""]],
		"launch_turbo": [[192.0, -5.3, 4.6]],
		"fountain": [181.0, -2.6],
		"bunting": [266.0, 280.0, 294.0, 308.0],
		"hazards": [
			[40, 2.6, "crate"], [95, -2.8, "barrier"], [118, 3.0, "crate"], [168, 4.4, "barrier"],
			[255, 4.8, "crate"], [318, -2.9, "barrier"], [352, 2.7, "crate"], [404, -2.6, "crate"],
			[440, 2.8, "barrier"], [470, -2.9, "crate"], [560, 2.8, "crate"], [598, -4.2, "barrier"],
			[655, 3.1, "barrier"], [690, -3.0, "crate"], [732, 2.6, "crate"], [800, -2.8, "barrier"],
			[842, 2.9, "crate"], [888, -2.7, "crate"], [930, 2.6, "barrier"], [985, -2.9, "crate"],
		],
		"pillars": [[196.0, 250.0, -1.0, 5.4]],
		"coins": [
			[14, -1.3], [70, 2.0], [128, -1.8], [185, 0.0], [214, 4.6], [236, 4.9], [258, 4.4],
			[300, -1.4], [380, 1.5], [430, -1.6], [500, 1.8], [580, 0.0], [640, -4.3],
			[700, 3.8], [780, 0.0], [850, -1.6], [920, 1.7], [1000, 0.0], [1080, -1.0],
		],
		"lots": [
			[4.0, 58.0, 0], [64.0, 138.0, 4], [142.0, 286.0, 1], [294.0, 408.0, 2],
			[412.0, 638.0, 4], [644.0, 788.0, 1], [792.0, 1018.0, 4], [1024.0, 1080.0, 0, [-1.0]],
		],
		# Synced cart: [trigger d, shop d, shop x, crossing d, crossing x, push-out s, crossing s]
		"cart": [170.0, 244.0, 7.2, 258.0, 0.6, 2.4, 3.6],
		"gallery": [196.0, 252.0],
		"splits": [[140.0, "Livraison"], [290.0, "Marché"], [500.0, "Galeries"], [790.0, "Erbe"], [1120.0, "Pont"]],
		"light": {"sun": Vector3(-36, -48, 0), "color": Color("#fff1d8"), "energy": 0.78,
			"top": Color("#5b8fc2"), "horizon": Color("#e2e9ec"), "ambient": Color("#dfe9ff"), "fog": Color("#cfe2ef")},
		"landmark": "rialto",
	}

static func _regatta() -> Dictionary:
	return {
		"id": 3,
		"sections": [
			[50, 0, 4.4, 0.0, 0.11, 0.0, "Embarcadère", 3.0],
			[220, 3, 8.6, 5.0, 0.0, 0.0, "Grand Canal", 3.0],
			[70, 3, 4.8, 2.0, 0.0, 0.0, "Sous le pont", 2.6],
			[240, 3, 8.4, -6.0, 0.0, 0.0, "Canal de la régate", 3.0],
			[80, 3, 6.0, -2.0, 0.0, 0.0, "Pontons", 3.0],
			[190, 3, 8.6, 6.0, 0.0, 0.0, "Bassin de San Marco", 3.0],
			[100, 3, 5.2, 4.0, 0.0, 0.0, "Rio di Palazzo", 2.8],
			[140, 3, 7.2, -4.0, 0.0, 0.0, "Canal des Remèdes", 3.0],
			[60, 0, 4.8, 0.0, 0.09, 0.0, "Quai d’arrivée", 3.2],
		],
		"docks": [[352.0, 520.0, 1.0, 4.6, 0.46]],
		"boosts": [150.0, 600.0, 640.0, 905.0],
		"hazards": [
			[90, -3.6, "boat"], [128, 4.2, "boat"], [176, -2.9, "boat"], [232, 3.6, "boat"],
			 [378, -3.4, "boat"], [462, -2.4, "boat"], [560, 3.0, "boat"],
			[690, -3.8, "boat"], [722, 3.8, "boat"], [770, -2.6, "boat"], [826, 2.8, "boat"],
			[880, -2.6, "boat"], [950, 3.0, "boat"], [1010, -3.4, "boat"],
		],
		"launch": [[418.0, 6.4, 2.4]],
		"coins": [
			[20, -1.3], [80, 2.0], [140, -2.2], [205, 2.4], [260, -1.6], [292, 0.0],
			[360, 6.2], [380, 6.4], [404, 6.5], [440, -1.8], [495, 2.2], [575, -1.6],
			[620, 0.0], [700, 1.8], [760, 2.6], [840, -1.4], [920, 0.0], [985, 1.6], [1060, 0.0],
		],
		"lots": [
			[2.0, 48.0, 0], [56.0, 264.0, 3], [276.0, 334.0, 2], [346.0, 580.0, 3, [-1.0]],
			[590.0, 652.0, 3], [662.0, 846.0, 3], [852.0, 946.0, 2], [952.0, 1086.0, 3], [1092.0, 1146.0, 0],
		],
		"rival": [292.0, 560.0, -5.2, 26.5, 4.0],
		"wake": true,
		"delivery": [60.0, 18.0],
		"rival_vault": [432.0, -5.2],
		"bridges": [305.0],
		"splits": [[270.0, "Grand Canal"], [580.0, "Régate"], [850.0, "San Marco"], [1150.0, "Arrivée"]],
		"light": {"sun": Vector3(-42, -62, 0), "color": Color("#fff6e6"), "energy": 0.82,
			"top": Color("#4f93cd"), "horizon": Color("#e6efef"), "ambient": Color("#e3efff"), "fog": Color("#d5ebf3")},
		"landmark": "regatta",
	}

static func _cannaregio() -> Dictionary:
	return {
		"id": 4,
		"sections": [
			[70, 4, 4.4, 0.0, 0.10, 0.0, "Fondamenta della Misericordia", 3.0],
			[60, 4, 4.0, 7.0, 0.10, 0.0, "Calle stretta", 2.2],
			[60, 4, 4.0, -3.0, 0.10, 0.0, "Virage du porche", 2.2],
			[100, 2, 4.6, -1.0, 0.09, 0.0, "Sotoportego", 2.6],
			[90, 1, 9.0, 3.0, 0.03, 0.0, "Corte silenziosa", 6.4],
			[140, 4, 6.6, -4.0, 0.09, 0.0, "Rio della Sensa", 3.0],
			[60, 4, 4.0, 4.0, 0.11, 0.0, "Passerelles", 2.4],
			[60, 4, 4.0, -4.0, 0.11, 0.0, "Double virage", 2.4],
			[180, 3, 7.0, 0.0, 0.0, 0.0, "Canal des lanternes", 3.0],
			[120, 2, 5.0, 5.0, 0.09, 0.0, "Ghetto des lanternes", 2.6],
			[130, 4, 6.6, -2.0, 0.10, 0.0, "Calle dei Fiori", 3.0],
			[100, 0, 5.0, 0.0, 0.07, 0.0, "Campo dei Mori", 3.4],
		],
		"boosts": [560.0, 705.0, 1100.0],
		# Lantern shortcuts: lit lanes under the houses, readable before the fork.
		"routes": [
			["Lanternes", 452.0, -1.0, 2.6, 66.0, Color("#ffc47b"), "turbo"],
			["Lanternes II", 1010.0, 1.0, 2.6, 60.0, Color("#ffc47b"), "turbo"],
		],
		"porches": [[452.0, -1.0, 66.0], [1010.0, 1.0, 60.0]],
		"lantern_gates": [[430.0, -4.6], [452.0, -4.6], [474.0, -4.6], [992.0, 4.6], [1010.0, 4.6], [1028.0, 4.6]],
		"hazards": [
			[50, 2.6, "crate"], [96, -2.4, "barrier"], [150, 2.4, "crate"], [196, -2.5, "barrier"],
			[236, 2.6, "crate"], [270, -2.4, "barrier"], [424, 3.6, "barrier"],
			[500, 3.0, "crate"], [548, -2.4, "barrier"], [598, 2.5, "crate"], [662, -3.2, "boat"],
			[728, 3.2, "boat"], [790, -3.0, "boat"], [860, 2.5, "crate"], [920, -2.6, "barrier"],
			[982, -3.4, "crate"], [1050, -3.0, "barrier"],
		],
		"coins": [
			[16, -1.2], [76, 1.4], [132, -1.4], [180, 0.0], [222, 1.2], [300, -1.4],
			[350, -5.0], [400, 2.0], [430, -4.6], [460, -4.6], [520, 1.5], [580, -1.4],
			[640, 0.0], [690, 0.0], [760, 2.2], [830, -1.6], [890, 1.4], [995, 4.6], [1060, 0.0], [1110, -1.0],
		],
		"lots": [
			[2.0, 128.0, 4], [134.0, 286.0, 2], [292.0, 316.0, 1], [376.0, 520.0, 4, [1.0]], [434.0, 520.0, 4, [-1.0]],
			[526.0, 648.0, 4], [656.0, 816.0, 3], [830.0, 946.0, 2], [952.0, 1078.0, 4], [1084.0, 1166.0, 0],
		],
		"courtyard": 335.0,
		"reflections": [396.0, 408.0, 420.0],
		"moon_cart": [255.0, 318.0, 11.0, -11.0, 5.0],
		"musicians": [362.0, -7.0],
		"footbridges": [535.0, 565.0, 610.0],
		"splits": [[290.0, "Porches"], [530.0, "Cour"], [830.0, "Canal"], [1170.0, "Mori"]],
		"light": {"sun": Vector3(-14, -112, 0), "color": Color("#ffb36b"), "energy": 0.92,
			"top": Color("#6d7fb3"), "horizon": Color("#f2c49b"), "ambient": Color("#c9c3df"), "fog": Color("#e7c8ad")},
		"landmark": "lanterns",
	}

static func _lagoon() -> Dictionary:
	return {
		"id": 5,
		"sections": [
			[80, 0, 4.6, 0.0, 0.12, 0.0, "Sommet du pont", 2.0],
			[120, 1, 7.0, 6.0, 0.10, 0.0, "Campo Santo Stefano", 5.0],
			[110, 4, 4.6, -3.0, 0.11, 0.0, "Calle des souvenirs", 3.0],
			[120, 4, 5.0, 3.0, 0.10, 0.0, "Riva degli Schiavoni", 3.0],
			[320, 3, 8.6, 5.0, 0.0, 0.0, "Poursuite sur la lagune", 3.0],
			[120, 3, 6.0, -5.0, 0.0, 0.0, "Chenal des bricole", 3.0],
			[60, 0, 5.0, -2.0, 0.10, 0.0, "Rampe des Zattere", 3.0],
			[240, 5, 6.0, 7.0, 0.10, 0.087, "Glace incurvée", 3.0],
			[180, 5, 6.6, -6.0, 0.10, 0.087, "Grande courbe", 3.0],
			[90, 5, 5.0, 0.0, 0.08, 0.04, "Ligne de la lagune", 3.4],
		],
		"ramps": [[262.0, 1.5, 4.6]],
		"docks": [[470.0, 700.0, -1.0, 4.6, 0.46]],
		"boosts": [258.0, 760.0, 900.0],
		"routes": [["Saut final", 1290.0, 1.0, 2.6, 56.0, Color("#a9efff"), "launch"]],
		"launch": [[612.0, -6.4, 2.4]],
		"hazards": [
			[60, 2.6, "crate"], [118, -3.0, "barrier"], [176, 2.8, "crate"], [224, -2.6, "barrier"],
			[300, 2.4, "crate"], [345, -2.6, "barrier"], [420, -3.0, "boat"], [500, 3.4, "boat"],
			[560, -2.2, "boat"], [650, 3.2, "boat"], [740, -3.0, "boat"], [800, 2.6, "boat"],
			[880, -2.8, "crate"],
		],
		"coins": [
			[18, -1.2], [70, 1.6], [140, -1.8], [200, 1.4], [254, 0.0], [320, -1.6], [390, 1.8],
			[450, -1.6], [520, 2.0], [590, -6.2], [640, 0.0], [700, -1.8], [770, 1.6], [840, 0.0],
			[920, 2.4], [1000, -2.0], [1080, 2.2], [1160, -2.4], [1240, 0.0], [1300, 4.4], [1400, 0.0],
		],
		"lots": [
			[2.0, 74.0, 0, [1.0]], [86.0, 196.0, 1], [204.0, 430.0, 4], [436.0, 750.0, 3, [1.0]],
			[756.0, 868.0, 3], [878.0, 930.0, 0], [940.0, 1160.0, 5, [1.0]],
		],
		"rival": [440.0, 800.0, 5.2, 26.6, 12.0],
		"final_ring": [1316.0, 4.4, 3.4],
		"landing_flags": [1336.0, 4.4, 1.7],
		"beacon": true,
		"splits": [[430.0, "Pierre"], [870.0, "Lagune"], [1290.0, "Glace"], [1440.0, "Arrivée"]],
		"light": {"sun": Vector3(-28, -150, 0), "color": Color("#ffe4c4"), "energy": 0.86,
			"top": Color("#4d7fb8"), "horizon": Color("#f3d6c3"), "ambient": Color("#d8dff5"), "fog": Color("#dfe4ee")},
		"landmark": "lagoon",
	}
