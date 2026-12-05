extends RefCounted
## The vehicle fleet. Each entry is a recipe that car.gd turns into a drivable
## vehicle. All of them share one construction: a smooth body skin over
## cross-sections, a glass canopy, the same textures and neon trim. All are
## original designs with invented names.
##
## body:    stations nose to tail, [z, half width, floor, shoulder height, top height]
## canopy:  stations, [z, half width, base height, top height]
## wheels:  axles, [z, x, radius, width]; x = 0 means a single centre wheel; optional for aircraft
## fly:     true for a hover vehicle (see car.gd _fly); adds climb, ground_speed, pods
##          ([x, y, z, radius] thrusters that double as wheels), fins, plates, cockpit
## skin:    options for the body skin, vehicle_tex.gd skin() (doors, intake, vents, louvres, stripe, band,
##          windows, lower: two-tone colour below the crease); arches: false leaves the wheels outside
##          the body (no wheel wells cut)
## rim:     [style, colour]: wheel look, style turbine, dial, mesh, spoke or dish (default dish, silver)
## tread:   "road" (default) or "knobbly"; flares: true gives black squared arch flares, wider
## roof:    "paint" (default), "trim" (black) or "glass": the flat top of the greenhouse
## greenhouse: "framed" (default: black sill and roof-rail frames) or "bubble" (all glass)
## rear_louvres: slats over the rear glass
## extras:  loose parts, [material, position, size]; materials are paint, trim,
##          alloy, lamp, tail, glow
## grip:    sideways grip while the tyres hold (default 30); lower lets the tail step out sooner
## slide:   sideways grip while sliding; lower slides wider (default 14). drift: false
##          switches sliding off (the motorcycle)
## hill:    steepest grade (rise over run) it climbs from a standstill (car.gd, default 0.42:
##          about 23 degrees); a run-up carries it a little steeper. Also how steep a slope it
##          holds sideways before sliding down it.
## rough:   how it copes off the road, 0 (road car: slower, more drag) to 1 (no worse than on
##          the road); default 0.3
## spot:    where it is parked, [x, z, yaw]
## jet:     aircraft only: JET mode tuning over flight.gd's DEFAULTS (speeds in m/s: min, cruise,
##          max, boost; rates in rad/s: pitch, roll, yaw; boost_time and boost_recharge in s; cam)
## armour:  aircraft only: hull and shield points (combat.gd); the shield refills after a lull
## engines: aircraft only: exhaust nozzles, [x, y, z, radius], blowing back along -z (vfx_jet.gd)
## weapons: aircraft only: loadout, weapon name (weapons.gd WEAPONS) -> rounds carried (-1 no
##          limit); muzzle is where on the craft they leave from


static func all() -> Array:
	return [
		{
			"lamp_style": "popup", "name": "VESPER GT", "kind": "supercar",
			# 4 Dec 2026: rebuilt boxy (car_contour.gd BOXY). One straight wedge from a blunt, wide nose up to the
			# windscreen, a flat belt along the doors rising gently to a chopped Kamm tail; flat fender tops over
			# the arches, no swell. An original shape in the period's spirit, copied from no real car.
			"contour": {"flank": 0.02, "shoulder": 0.015, "crown": 0.02},
			"rim": ["turbine", Color(0.78, 0.80, 0.86)], "rear_louvres": true,
			"paint": Color(0.86, 0.05, 0.07), "glow": Color(0.2, 0.95, 1.0),
			"slide": 12.5, "grip": 32.0, "max_speed": 46.0, "accel": 14.0, "turn": 1.9, "top_ratio": 0.82,
			"hill": 0.40, "rough": 0.25,
			"body": [
				[2.32, 0.84, 0.22, 0.43, 0.46], [2.18, 0.93, 0.17, 0.50, 0.53], [1.80, 0.96, 0.16, 0.60, 0.63],
				[1.38, 0.97, 0.16, 0.70, 0.73], [0.95, 0.96, 0.16, 0.77, 0.80], [0.20, 0.95, 0.16, 0.78, 0.81],
				[-0.60, 0.98, 0.16, 0.80, 0.83], [-1.32, 1.02, 0.16, 0.82, 0.85], [-1.95, 1.01, 0.18, 0.83, 0.86],
				[-2.25, 0.98, 0.26, 0.82, 0.86],
			],
			"canopy": [
				[1.00, 0.52, 0.79, 0.80], [0.60, 0.64, 0.80, 0.99], [0.15, 0.70, 0.81, 1.15], [-0.35, 0.70, 0.82, 1.18],
				[-0.95, 0.64, 0.83, 1.08], [-1.50, 0.52, 0.84, 0.94], [-1.85, 0.34, 0.85, 0.855],
			],
			"wheels": [[1.38, 0.855, 0.31, 0.26], [-1.32, 0.915, 0.31, 0.26]],
			"skin": {"doors": 2, "intake": true, "louvres": true},
			"sport": true, "wing": [-2.05, 1.06, 1.72],
			"spot": [-2.0, -12.5, PI],
		},
		{
			"name": "MERIDIAN", "kind": "saloon",
			"contour": {"haunch": 0.03, "flank": 0.03, "shoulder": 0.03, "crown": 0.03},
			"rim": ["dish", Color(0.74, 0.76, 0.80)], "lower": Color(0.10, 0.11, 0.13),
			"paint": Color(0.05, 0.33, 0.40), "glow": Color(1.0, 0.7, 0.2),
			"slide": 15.0, "grip": 30.0, "max_speed": 34.0, "accel": 8.5, "turn": 1.7, "top_ratio": 0.82,
			"hill": 0.42, "rough": 0.35,
			"body": [
				[2.45, 0.70, 0.26, 0.50, 0.54], [2.25, 0.88, 0.20, 0.62, 0.68], [1.50, 0.93, 0.19, 0.76, 0.82],
				[0.90, 0.93, 0.19, 0.80, 0.86], [-0.60, 0.94, 0.19, 0.82, 0.88], [-1.50, 0.94, 0.19, 0.82, 0.88],
				[-2.20, 0.90, 0.21, 0.78, 0.86], [-2.45, 0.80, 0.30, 0.70, 0.80],
			],
			"canopy": [
				[1.05, 0.55, 0.84, 0.85], [0.60, 0.70, 0.85, 1.12], [0.0, 0.74, 0.86, 1.34], [-0.9, 0.74, 0.87, 1.36],
				[-1.6, 0.66, 0.87, 1.12], [-2.0, 0.50, 0.86, 0.875],
			],
			"wheels": [[1.50, 0.82, 0.33, 0.24], [-1.45, 0.82, 0.33, 0.24]],
			"skin": {"doors": 4},
			"spot": [-2.0, 14.0, 0.0],
		},
		{
			"lamp_style": "bar", "name": "PIP", "kind": "city pod",
			"contour": {"haunch": 0.04, "flank": 0.05, "shoulder": 0.05, "crown": 0.05, "sill": 0.02},
			"rim": ["dial", Color(0.92, 0.92, 0.95)],
			"paint": Color(0.95, 0.74, 0.08), "glow": Color(1.0, 0.25, 0.6),
			"slide": 15.0, "grip": 34.0, "max_speed": 25.0, "accel": 9.0, "turn": 2.4, "top_ratio": 0.82,
			"hill": 0.40, "rough": 0.30,
			"body": [
				[1.50, 0.62, 0.26, 0.50, 0.56], [1.30, 0.78, 0.20, 0.66, 0.72], [0.90, 0.82, 0.19, 0.80, 0.86],
				[0.0, 0.83, 0.19, 0.84, 0.90], [-0.90, 0.83, 0.19, 0.86, 0.92], [-1.35, 0.80, 0.21, 0.84, 0.92],
				[-1.50, 0.70, 0.30, 0.74, 0.86],
			],
			"canopy": [
				[1.10, 0.45, 0.82, 0.83], [0.80, 0.62, 0.86, 1.20], [0.2, 0.70, 0.89, 1.48], [-0.5, 0.70, 0.90, 1.50],
				[-1.1, 0.62, 0.91, 1.30], [-1.40, 0.45, 0.90, 0.91],
			],
			"wheels": [[0.95, 0.72, 0.27, 0.20], [-0.95, 0.72, 0.27, 0.20]],
			"skin": {"doors": 2},
			"spot": [14.0, 2.0, PI / 2.0],
		},
		{
			"lamp_style": "bar", "name": "BRUNT", "kind": "pickup",
			"contour": {"haunch": 0.03, "flank": 0.02, "shoulder": 0.015, "crown": 0.02, "deck_crease": true},
			"rim": ["spoke", Color(0.25, 0.26, 0.29)], "tread": "knobbly", "flares": true,
			"paint": Color(0.85, 0.33, 0.05), "glow": Color(0.2, 0.95, 1.0),
			"slide": 15.0, "grip": 27.0, "max_speed": 29.0, "accel": 7.5, "turn": 1.5, "top_ratio": 0.90,
			"hill": 0.52, "rough": 0.70,
			"body": [
				[2.65, 0.80, 0.40, 0.78, 0.84], [2.45, 0.96, 0.34, 0.90, 0.96], [1.70, 1.00, 0.32, 1.00, 1.06],
				[0.90, 1.00, 0.32, 1.02, 1.08], [-0.20, 1.00, 0.32, 1.02, 1.08], [-0.50, 1.00, 0.32, 0.96, 1.00],
				[-2.40, 1.00, 0.32, 0.96, 1.00], [-2.65, 0.96, 0.38, 0.94, 1.00],
			],
			"canopy": [
				[1.15, 0.62, 1.04, 1.05], [0.80, 0.78, 1.05, 1.36], [0.30, 0.82, 1.06, 1.60], [-0.20, 0.82, 1.06, 1.62],
				[-0.50, 0.78, 1.02, 1.40], [-0.62, 0.70, 1.00, 1.01],
			],
			"wheels": [[1.70, 0.88, 0.42, 0.30], [-1.75, 0.88, 0.42, 0.30]],
			"skin": {"doors": 2},
			"extras": [
				["trim", Vector3(0.0, 1.04, -1.55), Vector3(1.7, 0.02, 1.9)],      # bed floor
				["paint", Vector3(0.93, 1.11, -1.55), Vector3(0.1, 0.2, 2.0)],     # bed rails
				["paint", Vector3(-0.93, 1.11, -1.55), Vector3(0.1, 0.2, 2.0)],
				["paint", Vector3(0.0, 1.11, -2.58), Vector3(1.96, 0.2, 0.08)],    # tailgate
				["trim", Vector3(0.0, 1.5, -0.75), Vector3(1.84, 0.08, 0.08)],     # roll bar
				["trim", Vector3(0.88, 1.28, -0.75), Vector3(0.08, 0.5, 0.08)],
				["trim", Vector3(-0.88, 1.28, -0.75), Vector3(0.08, 0.5, 0.08)],
				["lamp", Vector3(0.0, 1.66, 0.2), Vector3(1.0, 0.05, 0.08)],       # roof light bar
			],
			"spot": [-30.0, -14.0, 0.0],
		},
		{
			"lamp_style": "bar", "name": "CARRIER", "kind": "courier van",
			"contour": {"haunch": 0.02, "flank": 0.03, "shoulder": 0.04, "crown": 0.04},
			"rim": ["dish", Color(0.90, 0.90, 0.93)],
			"paint": Color(0.84, 0.85, 0.90), "glow": Color(1.0, 0.25, 0.6),
			"slide": 17.0, "grip": 26.0, "max_speed": 26.0, "accel": 6.5, "turn": 1.5, "top_ratio": 0.90,
			"hill": 0.42, "rough": 0.40,
			"body": [
				# A low nose under the cab's glass, then the cargo box from the cab's back wall.
				[2.50, 0.78, 0.36, 0.80, 0.86], [2.30, 0.94, 0.30, 0.90, 0.96], [1.90, 0.98, 0.28, 0.97, 1.02],
				[1.05, 0.98, 0.28, 1.00, 1.05], [1.00, 0.98, 0.28, 1.66, 2.08], [-2.20, 0.98, 0.28, 1.66, 2.08],
				[-2.50, 0.94, 0.34, 1.60, 2.04],
			],
			"canopy": [
				[2.40, 0.86, 0.85, 0.87], [2.20, 0.95, 0.92, 1.40], [1.80, 0.99, 0.97, 1.90], [1.40, 0.99, 0.99, 2.12],
				[1.10, 0.99, 1.00, 2.16], [0.98, 0.99, 1.00, 2.10],
			],
			"wheels": [[1.75, 0.87, 0.36, 0.26], [-1.60, 0.87, 0.36, 0.26]],
			"skin": {"doors": 2, "band": Color(1.0, 0.2, 0.55)},
			"mirrors": false,
			"extras": [
				["mirror", Vector3(1.08, 1.3, 1.75), 1.5],                       # door mirrors, both sides
				["glow", Vector3(0.0, 2.175, -0.9), Vector3(1.2, 0.03, 2.2)],      # roof signal panel, on the crowned roof
			],
			"spot": [8.0, -26.0, -PI / 2.0],
		},
		{
			"name": "RIDGE", "kind": "off-roader",
			"contour": {"haunch": 0.035, "flank": 0.02, "shoulder": 0.02, "crown": 0.025, "deck_crease": true},
			"rim": ["spoke", Color(0.12, 0.12, 0.14)], "tread": "knobbly", "flares": true, "lower": Color(0.08, 0.09, 0.08),
			"paint": Color(0.27, 0.35, 0.15), "glow": Color(1.0, 0.7, 0.2),
			"slide": 16.0, "grip": 28.0, "max_speed": 30.0, "accel": 7.5, "turn": 1.5, "top_ratio": 0.88,
			"hill": 0.68, "rough": 0.92,
			"body": [
				[2.35, 0.80, 0.44, 0.86, 0.92], [2.15, 0.96, 0.38, 0.98, 1.04], [1.45, 1.00, 0.36, 1.06, 1.12],
				[0.80, 1.00, 0.36, 1.10, 1.16], [-1.40, 1.00, 0.36, 1.12, 1.18], [-2.15, 0.98, 0.38, 1.10, 1.18],
				[-2.35, 0.90, 0.46, 1.02, 1.14],
			],
			"canopy": [
				[1.0, 0.66, 1.13, 1.14], [0.65, 0.80, 1.14, 1.46], [0.1, 0.84, 1.15, 1.72], [-1.2, 0.84, 1.16, 1.76],
				[-1.9, 0.80, 1.16, 1.60], [-2.25, 0.66, 1.15, 1.16],
			],
			"wheels": [[1.45, 0.88, 0.44, 0.30], [-1.45, 0.88, 0.44, 0.30]],
			"skin": {"doors": 4},
			"extras": [
				["lamp", Vector3(0.0, 1.80, 0.35), Vector3(1.1, 0.05, 0.08)],      # roof light bar
				["trim", Vector3(0.6, 1.79, -0.7), Vector3(0.05, 0.04, 1.5)],      # roof rails
				["trim", Vector3(-0.6, 1.79, -0.7), Vector3(0.05, 0.04, 1.5)],
			],
			"spot": [30.0, 14.0, PI],
		},
		{
			"name": "BASTION", "kind": "muscle coupe",
			"contour": {"haunch": 0.07, "flank": 0.035, "shoulder": 0.03, "crown": 0.03, "reach": 2.2},
			"rim": ["mesh", Color(0.85, 0.68, 0.30)], "roof": "trim", "rear_louvres": true,
			"paint": Color(0.38, 0.09, 0.58), "glow": Color(0.3, 1.0, 0.5),
			"slide": 10.5, "grip": 26.0, "max_speed": 40.0, "accel": 13.5, "turn": 1.75, "top_ratio": 0.82,
			"hill": 0.40, "rough": 0.30,
			"body": [
				[2.45, 0.86, 0.26, 0.56, 0.60], [2.25, 0.97, 0.20, 0.69, 0.75], [1.55, 0.99, 0.19, 0.77, 0.83],
				[0.40, 0.98, 0.19, 0.78, 0.84], [-0.80, 0.99, 0.19, 0.78, 0.84], [-1.50, 1.01, 0.19, 0.80, 0.86],
				[-2.20, 0.99, 0.22, 0.80, 0.88], [-2.45, 0.92, 0.32, 0.74, 0.86],
			],
			"canopy": [
				[0.35, 0.56, 0.83, 0.84], [0.0, 0.70, 0.84, 1.08], [-0.5, 0.74, 0.84, 1.25], [-1.0, 0.74, 0.85, 1.23],
				[-1.7, 0.64, 0.86, 1.02], [-2.2, 0.46, 0.87, 0.88],
			],
			"wheels": [[1.55, 0.87, 0.34, 0.28], [-1.50, 0.89, 0.36, 0.30]],
			"skin": {"doors": 2, "stripe": Color(0.92, 0.92, 0.95)},
			"sport": true,
			"extras": [
				["paint", Vector3(0.0, 0.935, -2.38), Vector3(1.7, 0.04, 0.14)],   # boot spoiler, just over the deck
			],
			"spot": [-14.0, -30.0, -PI / 2.0],
		},
		{
			"lamp_style": "bar", "name": "LOOP 9", "kind": "shuttle bus",
			"contour": {"haunch": 0.0, "lift": 0.0, "flank": 0.03, "shoulder": 0.05, "crown": 0.05},
			"rim": ["dish", Color(0.74, 0.76, 0.80)],
			"paint": Color(0.10, 0.30, 0.80), "glow": Color(0.2, 0.95, 1.0),
			"slide": 18.0, "grip": 26.0, "max_speed": 21.0, "accel": 5.0, "turn": 1.2, "top_ratio": 0.90,
			"hill": 0.42, "rough": 0.35,
			"body": [
				[3.50, 0.90, 0.40, 1.00, 1.30], [3.30, 1.04, 0.34, 1.10, 1.50], [2.90, 1.08, 0.32, 1.20, 1.70],
				[2.0, 1.08, 0.32, 1.25, 1.74], [-3.0, 1.08, 0.32, 1.25, 1.74], [-3.35, 1.06, 0.34, 1.22, 1.72],
				[-3.50, 0.98, 0.42, 1.16, 1.66],
			],
			"canopy": [
				[3.45, 0.80, 1.20, 1.45], [3.15, 0.98, 1.30, 2.05], [2.5, 1.0, 1.60, 2.42], [0.0, 1.0, 1.70, 2.48],
				[-2.8, 1.0, 1.70, 2.46], [-3.3, 0.96, 1.60, 2.20], [-3.48, 0.80, 1.50, 1.72],
			],
			"wheels": [[2.45, 0.96, 0.40, 0.28], [-2.30, 0.96, 0.40, 0.28]],
			"skin": {"doors": 4, "band": Color(0.92, 0.92, 0.95)}, "nose_lamp_y": 0.42,   # lamps under the destination board
			"mirrors": false,
			"extras": [
				["lamp", Vector3(0.0, 1.16, 3.505), Vector3(1.0, 0.12, 0.01)],     # destination board, flush on the nose
				["mirror", Vector3(1.22, 1.6, 3.0), 1.8],                        # mirrors, both sides
			],
			"spot": [14.0, 30.0, PI / 2.0],
		},
		{
			"no_cabin": true, "name": "DUNE RAT", "kind": "buggy",
			"contour": {"haunch": 0.03, "flank": 0.03, "shoulder": 0.03, "crown": 0.03},
			"rim": ["spoke", Color(0.90, 0.90, 0.92)], "tread": "knobbly",
			"paint": Color(0.50, 0.85, 0.10), "glow": Color(1.0, 0.25, 0.6),
			"slide": 12.0, "grip": 26.0, "max_speed": 33.0, "accel": 12.0, "turn": 2.2, "top_ratio": 0.78,
			"hill": 0.68, "rough": 0.95,
			"body": [
				[1.70, 0.50, 0.42, 0.60, 0.64], [1.45, 0.70, 0.36, 0.72, 0.78], [0.80, 0.80, 0.34, 0.80, 0.86],
				[-0.80, 0.82, 0.34, 0.84, 0.90], [-1.45, 0.76, 0.36, 0.90, 0.98], [-1.70, 0.60, 0.44, 0.86, 0.98],
			],
			"canopy": [
				[0.85, 0.50, 0.84, 0.85], [0.60, 0.62, 0.85, 1.12], [0.38, 0.60, 0.86, 1.14], [0.30, 0.50, 0.87, 0.88],
			],
			"wheels": [[1.20, 0.97, 0.40, 0.30], [-1.20, 1.00, 0.42, 0.32]],
			"skin": {"doors": 0, "arches": false},
			"mirrors": false, "half_width": 1.15,
			"extras": [
				["trim", Vector3(0.68, 1.22, -0.5), Vector3(0.06, 0.7, 0.06)],     # roll cage
				["trim", Vector3(-0.68, 1.22, -0.5), Vector3(0.06, 0.7, 0.06)],
				["trim", Vector3(0.68, 1.22, 0.3), Vector3(0.06, 0.7, 0.06)],
				["trim", Vector3(-0.68, 1.22, 0.3), Vector3(0.06, 0.7, 0.06)],
				["trim", Vector3(0.0, 1.56, -0.5), Vector3(1.42, 0.06, 0.06)],
				["trim", Vector3(0.68, 1.56, -0.1), Vector3(0.06, 0.06, 0.86)],
				["trim", Vector3(-0.68, 1.56, -0.1), Vector3(0.06, 0.06, 0.86)],
				["lamp", Vector3(0.0, 1.63, 0.3), Vector3(1.0, 0.05, 0.08)],       # roof light bar
				["trim", Vector3(0.35, 0.98, -0.3), Vector3(0.4, 0.34, 0.45)],     # seats
				["trim", Vector3(-0.35, 0.98, -0.3), Vector3(0.4, 0.34, 0.45)],
				["alloy", Vector3(0.6, 0.4, 1.2), Vector3(0.7, 0.05, 0.05)],       # suspension arms
				["alloy", Vector3(-0.6, 0.4, 1.2), Vector3(0.7, 0.05, 0.05)],
				["alloy", Vector3(0.62, 0.42, -1.2), Vector3(0.72, 0.05, 0.05)],
				["alloy", Vector3(-0.62, 0.42, -1.2), Vector3(0.72, 0.05, 0.05)],
			],
			"spot": [26.0, -42.0, 0.0],
		},
		{
			"no_cabin": true, "name": "KESTREL", "kind": "motorcycle",
			"contour": {"haunch": 0.0, "lift": 0.0, "flank": 0.03, "shoulder": 0.04, "crown": 0.04},
			"rim": ["turbine", Color(0.85, 0.68, 0.30)], "greenhouse": "bubble",
			"paint": Color(0.10, 0.45, 1.0), "glow": Color(0.2, 0.95, 1.0),
			"drift": false, "grip": 33.0, "max_speed": 44.0, "accel": 15.0, "turn": 2.3, "top_ratio": 0.70, "lean": 0.5,
			"hill": 0.50, "rough": 0.60,
			"body": [
				[0.62, 0.10, 0.62, 0.86, 0.92], [0.45, 0.17, 0.50, 0.92, 1.02], [0.10, 0.20, 0.42, 0.86, 0.94],
				[-0.30, 0.18, 0.42, 0.78, 0.84], [-0.70, 0.14, 0.52, 0.80, 0.86], [-0.98, 0.07, 0.66, 0.80, 0.84],
			],
			"canopy": [
				[0.62, 0.08, 0.90, 0.91], [0.50, 0.14, 0.98, 1.14], [0.36, 0.13, 1.00, 1.20], [0.28, 0.08, 1.02, 1.03],
			],
			"wheels": [[0.78, 0.0, 0.33, 0.13], [-0.72, 0.0, 0.33, 0.19]],
			"skin": {"doors": 0, "arches": false},
			"mirrors": false, "auto_trim": false, "half_width": 0.28, "height": 1.15,
			"extras": [
				["trim", Vector3(0.1, 0.62, 0.72), Vector3(0.035, 0.62, 0.05)],    # fork legs
				["trim", Vector3(-0.1, 0.62, 0.72), Vector3(0.035, 0.62, 0.05)],
				["trim", Vector3(0.0, 1.05, 0.42), Vector3(0.62, 0.035, 0.04)],    # handlebar
				["trim", Vector3(0.0, 0.88, -0.42), Vector3(0.26, 0.05, 0.5)],     # seat
				["alloy", Vector3(0.13, 0.36, -0.48), Vector3(0.03, 0.06, 0.6)],   # swingarm
				["alloy", Vector3(-0.13, 0.36, -0.48), Vector3(0.03, 0.06, 0.6)],
				["alloy", Vector3(0.17, 0.46, -0.72), Vector3(0.08, 0.08, 0.5)],   # exhaust
				["lamp", Vector3(0.0, 0.84, 0.64), Vector3(0.14, 0.06, 0.03)],     # headlamp
				["tail", Vector3(0.0, 0.82, -0.99), Vector3(0.12, 0.03, 0.03)],    # tail lamp
				["glow", Vector3(0.0, 0.39, -0.1), Vector3(0.05, 0.02, 0.9)],      # underglow
			],
			"spot": [2.4, -12.2, PI],
		},
		{
			# A hover car: 5.4 m long, 2.1 m wide (3.3 m across the pods), 1.1 m tall.
			"name": "HALCYON", "kind": "hover car",
			"contour": {"flank": 0.04, "shoulder": 0.04, "crown": 0.04},
			"paint": Color(0.72, 0.76, 0.84), "glow": Color(1.0, 0.25, 0.6),
			"fly": true, "max_speed": 44.0, "ground_speed": 26.0, "accel": 13.0, "turn": 1.6, "climb": 10.0,
			"top_ratio": 0.78,
			"body": [
				[2.70, 0.50, 0.30, 0.36, 0.38], [2.45, 0.82, 0.24, 0.44, 0.48], [1.90, 0.98, 0.22, 0.56, 0.62],
				[1.10, 1.04, 0.22, 0.64, 0.70], [0.00, 1.02, 0.22, 0.68, 0.74], [-1.00, 1.06, 0.22, 0.72, 0.78],
				[-1.90, 1.04, 0.24, 0.74, 0.80], [-2.45, 0.90, 0.30, 0.72, 0.80], [-2.70, 0.70, 0.40, 0.68, 0.78],
			],
			"canopy": [
				[1.75, 0.46, 0.60, 0.61], [1.35, 0.62, 0.63, 0.86], [0.70, 0.70, 0.68, 1.08], [-0.10, 0.70, 0.72, 1.12],
				[-0.90, 0.60, 0.76, 1.00], [-1.60, 0.42, 0.78, 0.86], [-2.00, 0.24, 0.79, 0.80],
			],
			"skin": {"doors": 0, "arches": false, "stripe": Color(1.0, 0.25, 0.6)},
			"mirrors": false, "half_width": 1.45, "height": 1.15,
			"cockpit": Vector3(0.0, 0.98, 0.45),
			# Four thruster pods where wheels would be: upright to roll, flat to hover.
			"pods": [[1.30, 0.34, 1.75, 0.34], [-1.30, 0.34, 1.75, 0.34], [1.34, 0.38, -1.85, 0.38], [-1.34, 0.38, -1.85, 0.38]],
			"fins": [
				["paint", [Vector2(-1.9, 0.80), Vector2(-2.6, 0.80), Vector2(-2.72, 1.12), Vector2(-2.42, 1.12)], 0.03, 0.62],
				["paint", [Vector2(-1.9, 0.80), Vector2(-2.6, 0.80), Vector2(-2.72, 1.12), Vector2(-2.42, 1.12)], 0.03, -0.62],
			],
			"extras": [
				["trim", Vector3(1.08, 0.34, 1.75), Vector3(0.34, 0.09, 0.2)],     # outriggers carrying the pods
				["trim", Vector3(-1.08, 0.34, 1.75), Vector3(0.34, 0.09, 0.2)],
				["trim", Vector3(1.12, 0.38, -1.85), Vector3(0.34, 0.09, 0.22)],
				["trim", Vector3(-1.12, 0.38, -1.85), Vector3(0.34, 0.09, 0.22)],
				["glow", Vector3(0.32, 0.60, -2.71), Vector3(0.38, 0.2, 0.05)],    # main engines
				["glow", Vector3(-0.32, 0.60, -2.71), Vector3(0.38, 0.2, 0.05)],
				["glow", Vector3(0.0, 0.205, 0.0), Vector3(1.1, 0.02, 3.2)],       # belly glow
			],
			"spot": [2.3, -5.5, 0.0],
			# Heavier and better armoured than PETREL: slower to roll and pull, takes more hits.
			"jet": {"min": 30.0, "cruise": 48.0, "max": 72.0, "boost": 98.0, "pitch": 1.1, "roll": 2.3,
				"yaw": 0.28, "boost_time": 4.5, "boost_recharge": 8.0, "cam": Vector3(0.0, 2.4, -10.5)},
			"armour": {"hull": 140.0, "shield": 40.0},
			"weapons": {"cannon": -1, "missile": 6, "flare": 8}, "muzzle": Vector3(0.0, 0.45, 2.8),
			"engines": [[0.32, 0.60, -2.74, 0.13], [-0.32, 0.60, -2.74, 0.13]],
		},
		{
			# A tilt-wing flyer: a teardrop cabin under a high wing with a lift rotor at each
			# tip and a ducted fan behind. The rotors stand upright when parked.
			"name": "PETREL", "kind": "tilt-wing flyer",
			"contour": {"flank": 0.04, "shoulder": 0.04, "crown": 0.04},
			"rim": ["dial", Color(0.78, 0.80, 0.86)],
			"paint": Color(0.80, 0.86, 0.95), "glow": Color(1.0, 0.8, 0.15),
			"fly": true, "max_speed": 50.0, "ground_speed": 18.0, "accel": 13.0, "turn": 1.5, "climb": 12.0,
			"top_ratio": 0.76,
			"body": [
				[2.30, 0.30, 0.42, 0.50, 0.52], [2.05, 0.62, 0.32, 0.56, 0.60], [1.50, 0.86, 0.26, 0.66, 0.72],
				[0.70, 0.96, 0.24, 0.74, 0.80], [-0.20, 0.98, 0.24, 0.80, 0.86], [-1.10, 0.92, 0.26, 0.84, 0.90],
				[-1.80, 0.76, 0.32, 0.84, 0.92], [-2.25, 0.50, 0.44, 0.80, 0.90],
			],
			"canopy": [
				[1.70, 0.40, 0.66, 0.67], [1.30, 0.60, 0.70, 0.92], [0.60, 0.74, 0.76, 1.18], [-0.20, 0.76, 0.82, 1.26],
				[-0.90, 0.66, 0.86, 1.16], [-1.50, 0.44, 0.88, 0.98], [-1.80, 0.24, 0.89, 0.90],
			],
			"wheels": [[1.35, 0.78, 0.22, 0.16], [-1.30, 0.80, 0.22, 0.16]],
			"skin": {"doors": 2, "intake": true},
			"mirrors": false, "half_width": 1.2, "height": 1.4,
			"cockpit": Vector3(0.0, 1.04, 0.35),
			"pods": [[2.30, 1.30, -0.95, 0.44], [-2.30, 1.30, -0.95, 0.44]],
			"plates": [
				["paint", [Vector2(0.25, -0.50), Vector2(1.95, -0.72), Vector2(1.95, -1.18), Vector2(0.25, -1.42)], 1.30, 0.08],
				["paint", [Vector2(-0.25, -0.50), Vector2(-0.25, -1.42), Vector2(-1.95, -1.18), Vector2(-1.95, -0.72)], 1.30, 0.08],
				["paint", [Vector2(-0.25, -0.50), Vector2(0.25, -0.50), Vector2(0.25, -1.42), Vector2(-0.25, -1.42)], 1.30, 0.08],
			],
			"fins": [
				["trim", [Vector2(-0.45, 0.90), Vector2(-1.50, 0.90), Vector2(-1.40, 1.28), Vector2(-0.60, 1.28)], 0.05, 0.26],
				["trim", [Vector2(-0.45, 0.90), Vector2(-1.50, 0.90), Vector2(-1.40, 1.28), Vector2(-0.60, 1.28)], 0.05, -0.26],
			],
			"extras": [
				["trim", Vector3(0.0, 0.62, -2.28), Vector3(1.0, 0.66, 0.34)],     # fan duct
				["glow", Vector3(0.0, 0.62, -2.46), Vector3(0.5, 0.24, 0.03)],     # fan glow
				["trim", Vector3(2.08, 1.30, -0.95), Vector3(0.3, 0.1, 0.3)],      # rotor mounts
				["trim", Vector3(-2.08, 1.30, -0.95), Vector3(0.3, 0.1, 0.3)],
				["lamp", Vector3(0.7, 1.35, -0.62), Vector3(0.06, 0.03, 0.06)],    # wing markers
				["lamp", Vector3(1.2, 1.35, -0.68), Vector3(0.06, 0.03, 0.06)],
				["lamp", Vector3(-0.7, 1.35, -0.62), Vector3(0.06, 0.03, 0.06)],
				["lamp", Vector3(-1.2, 1.35, -0.68), Vector3(0.06, 0.03, 0.06)],
				["glow", Vector3(0.0, 0.225, 0.0), Vector3(0.9, 0.02, 2.6)],       # belly glow
			],
			"spot": [2.6, 20.5, 0.0],
			# Nimble: quick in roll and pitch, faster, but lightly built.
			"jet": {"min": 26.0, "cruise": 52.0, "max": 84.0, "boost": 112.0, "pitch": 1.5, "roll": 3.3,
				"yaw": 0.38, "boost_time": 4.0, "boost_recharge": 7.0, "cam": Vector3(0.0, 2.8, -11.0)},
			"armour": {"hull": 90.0, "shield": 30.0},
			"weapons": {"cannon": -1, "missile": 6, "flare": 8}, "muzzle": Vector3(0.0, 0.5, 2.4),
			"engines": [[0.0, 0.62, -2.49, 0.18]],
		},
		{
			# An open-wheel track car: a narrow dart of a body, a bubble canopy, four big
			# exposed wheels on arms and twin engines behind.
			"name": "LANCE", "kind": "track special",
			"contour": {"haunch": 0.08, "flank": 0.04, "shoulder": 0.035, "crown": 0.03, "valley": 0.05, "rear_valley": 0.04},
			"rim": ["mesh", Color(0.15, 0.15, 0.17)],
			"paint": Color(0.93, 0.93, 0.95), "glow": Color(1.0, 0.2, 0.15),
			"slide": 11.0, "grip": 34.0, "max_speed": 50.0, "accel": 16.0, "turn": 2.0, "top_ratio": 0.78,
			"hill": 0.38, "rough": 0.15,
			"body": [
				[2.45, 0.20, 0.20, 0.26, 0.28], [2.10, 0.34, 0.14, 0.32, 0.36], [1.40, 0.48, 0.12, 0.42, 0.47],
				[0.60, 0.66, 0.12, 0.50, 0.55], [-0.30, 0.74, 0.12, 0.54, 0.59], [-1.10, 0.72, 0.12, 0.56, 0.61],
				[-1.90, 0.62, 0.14, 0.54, 0.60], [-2.35, 0.50, 0.22, 0.48, 0.56],
			],
			"canopy": [
				[1.10, 0.30, 0.50, 0.51], [0.75, 0.44, 0.52, 0.70], [0.20, 0.52, 0.55, 0.86], [-0.40, 0.50, 0.57, 0.88],
				[-1.00, 0.38, 0.59, 0.76], [-1.50, 0.20, 0.60, 0.61],
			],
			"wheels": [[1.55, 1.04, 0.36, 0.32], [-1.55, 1.08, 0.40, 0.40]],
			"skin": {"doors": 0, "arches": false, "vents": true, "stripe": Color(0.08, 0.08, 0.10)},
			"mirrors": false, "half_width": 1.28, "height": 0.95,
			"wing": [-2.25, 0.80, 1.9],
			"extras": [
				["alloy", Vector3(0.70, 0.30, 1.55), Vector3(0.62, 0.04, 0.07)],   # front arms
				["alloy", Vector3(-0.70, 0.30, 1.55), Vector3(0.62, 0.04, 0.07)],
				["alloy", Vector3(0.70, 0.42, 1.50), Vector3(0.62, 0.04, 0.07)],
				["alloy", Vector3(-0.70, 0.42, 1.50), Vector3(0.62, 0.04, 0.07)],
				["alloy", Vector3(0.84, 0.36, -1.55), Vector3(0.40, 0.06, 0.10)],  # rear arms
				["alloy", Vector3(-0.84, 0.36, -1.55), Vector3(0.40, 0.06, 0.10)],
				["paint", Vector3(0.0, 0.17, 2.42), Vector3(1.9, 0.04, 0.36)],     # front wing
				["trim", Vector3(0.95, 0.25, 2.42), Vector3(0.04, 0.2, 0.42)],
				["trim", Vector3(-0.95, 0.25, 2.42), Vector3(0.04, 0.2, 0.42)],
				["paint", Vector3(0.84, 0.32, -0.25), Vector3(0.26, 0.3, 1.2)],    # side pods
				["paint", Vector3(-0.84, 0.32, -0.25), Vector3(0.26, 0.3, 1.2)],
				["trim", Vector3(0.84, 0.32, 0.37), Vector3(0.22, 0.24, 0.04)],    # side pod intakes
				["trim", Vector3(-0.84, 0.32, 0.37), Vector3(0.22, 0.24, 0.04)],
				["trim", Vector3(0.40, 0.50, -2.25), Vector3(0.46, 0.34, 0.7)],    # twin engines
				["trim", Vector3(-0.40, 0.50, -2.25), Vector3(0.46, 0.34, 0.7)],
				["glow", Vector3(0.40, 0.50, -2.61), Vector3(0.32, 0.2, 0.03)],
				["glow", Vector3(-0.40, 0.50, -2.61), Vector3(0.32, 0.2, 0.03)],
				["glow", Vector3(0.0, 0.105, 0.0), Vector3(0.7, 0.02, 3.0)],       # underglow
			],
			"spot": [-2.0, 21.0, 0.0],
		},
		# --- the facet flyers: hard-edged hover craft in the supercar's low wedge, with ducted
		# lift fans in side sponsons (facet: true; see car.gd). Each has its own seed, so adding
		# them draws nothing from the world's random numbers.
		{
			# A hover GT: the supercar's stance lifted off the road. Balanced in the air.
			"name": "ARCLIGHT", "kind": "hover GT", "facet": true, "seed": 5101,
			"rear_louvres": true,
			"paint": Color(0.80, 0.12, 0.05), "glow": Color(0.2, 0.95, 1.0),
			"fly": true, "max_speed": 48.0, "ground_speed": 28.0, "accel": 14.0, "turn": 1.7, "climb": 11.0,
			"top_ratio": 0.74,
			"body": [
				[2.50, 0.40, 0.30, 0.34, 0.36], [2.30, 0.78, 0.24, 0.40, 0.44], [1.90, 0.96, 0.22, 0.50, 0.55],
				[1.40, 1.02, 0.22, 0.60, 0.65], [0.80, 0.98, 0.22, 0.62, 0.67], [0.00, 0.96, 0.22, 0.64, 0.69],
				[-0.80, 1.02, 0.22, 0.70, 0.75], [-1.50, 1.08, 0.22, 0.75, 0.80], [-2.10, 1.04, 0.24, 0.76, 0.82],
				[-2.50, 0.96, 0.34, 0.74, 0.84],
			],
			"canopy": [
				[1.10, 0.50, 0.64, 0.65], [0.75, 0.62, 0.65, 0.86], [0.25, 0.68, 0.66, 1.04], [-0.30, 0.68, 0.70, 1.08],
				[-0.95, 0.60, 0.74, 0.96], [-1.55, 0.44, 0.76, 0.82], [-1.90, 0.26, 0.78, 0.79],
			],
			"skin": {"doors": 2, "intake": true, "vents": true, "louvres": true, "arches": false},
			"sport": true, "mirrors": false, "half_width": 1.5, "height": 1.15,
			"cockpit": Vector3(0.0, 0.97, 0.2),
			"pods": [[1.32, 0.32, 1.62, 0.32], [-1.32, 0.32, 1.62, 0.32], [1.38, 0.36, -1.78, 0.36], [-1.38, 0.36, -1.78, 0.36]],
			"plates": [
				# sponsons carrying the fans, and the wing between the tail fins
				["paint", [Vector2(0.90, 2.00), Vector2(1.16, 1.86), Vector2(1.16, 1.38), Vector2(0.90, 1.24)], 0.34, 0.08],
				["paint", [Vector2(-0.90, 2.00), Vector2(-0.90, 1.24), Vector2(-1.16, 1.38), Vector2(-1.16, 1.86)], 0.34, 0.08],
				["paint", [Vector2(0.98, -1.32), Vector2(1.18, -1.50), Vector2(1.18, -2.06), Vector2(0.98, -2.22)], 0.38, 0.09],
				["paint", [Vector2(-0.98, -1.32), Vector2(-0.98, -2.22), Vector2(-1.18, -2.06), Vector2(-1.18, -1.50)], 0.38, 0.09],
				["paint", [Vector2(-0.78, -2.16), Vector2(0.78, -2.16), Vector2(0.84, -2.50), Vector2(-0.84, -2.50)], 1.14, 0.04],
			],
			"fins": [
				["paint", [Vector2(-1.70, 0.80), Vector2(-2.48, 0.82), Vector2(-2.62, 1.20), Vector2(-2.26, 1.20)], 0.025, 0.72],
				["paint", [Vector2(-1.70, 0.80), Vector2(-2.48, 0.82), Vector2(-2.62, 1.20), Vector2(-2.26, 1.20)], 0.025, -0.72],
				["trim", [Vector2(-0.10, 0.30), Vector2(-1.05, 0.30), Vector2(-1.05, 0.60), Vector2(-0.55, 0.60)], 0.04, 1.02],   # flank scoops
				["trim", [Vector2(-0.10, 0.30), Vector2(-1.05, 0.30), Vector2(-1.05, 0.60), Vector2(-0.55, 0.60)], 0.04, -1.02],
				["trim", [Vector2(2.35, 0.22), Vector2(1.70, 0.20), Vector2(1.70, 0.27), Vector2(2.45, 0.29)], 0.03, 0.55],     # nose blades
				["trim", [Vector2(2.35, 0.22), Vector2(1.70, 0.20), Vector2(1.70, 0.27), Vector2(2.45, 0.29)], 0.03, -0.55],
			],
			"extras": [
				["glow", Vector3(0.36, 0.56, -2.51), Vector3(0.40, 0.18, 0.04)],    # main engines
				["glow", Vector3(-0.36, 0.56, -2.51), Vector3(0.40, 0.18, 0.04)],
				["lamp", Vector3(0.62, 0.43, 2.29), Vector3(0.32, 0.03, 0.04)],     # headlamp slits
				["lamp", Vector3(-0.62, 0.43, 2.29), Vector3(0.32, 0.03, 0.04)],
				["glow", Vector3(1.17, 0.34, 1.62), Vector3(0.02, 0.03, 0.46)],     # sponson edge lights
				["glow", Vector3(-1.17, 0.34, 1.62), Vector3(0.02, 0.03, 0.46)],
				["glow", Vector3(1.19, 0.38, -1.78), Vector3(0.02, 0.03, 0.54)],
				["glow", Vector3(-1.19, 0.38, -1.78), Vector3(0.02, 0.03, 0.54)],
				["glow", Vector3(0.0, 0.205, -0.1), Vector3(1.0, 0.02, 3.4)],      # belly glow
			],
			"spot": [-14.0, -2.4, -PI / 2.0],
			"jet": {"min": 28.0, "cruise": 50.0, "max": 78.0, "boost": 104.0, "pitch": 1.3, "roll": 2.8,
				"yaw": 0.33, "boost_time": 4.5, "boost_recharge": 7.5, "cam": Vector3(0.0, 2.4, -10.0)},
			"armour": {"hull": 110.0, "shield": 35.0},
			"weapons": {"cannon": -1, "missile": 6, "flare": 8}, "muzzle": Vector3(0.0, 0.40, 2.6),
			"engines": [[0.36, 0.56, -2.54, 0.12], [-0.36, 0.56, -2.54, 0.12]],
		},
		{
			# A heavy hover interceptor: a long armoured slab with big fans, a chin cannon
			# and a dorsal spine. Slow to throw about, takes the most punishment.
			"name": "HALBERD", "kind": "hover interceptor", "facet": true, "seed": 5102,
			"paint": Color(0.30, 0.32, 0.36), "glow": Color(1.0, 0.62, 0.12),
			"fly": true, "max_speed": 40.0, "ground_speed": 22.0, "accel": 11.0, "turn": 1.4, "climb": 9.0,
			"top_ratio": 0.80,
			"body": [
				[2.90, 0.50, 0.36, 0.44, 0.46], [2.70, 0.90, 0.28, 0.54, 0.58], [2.20, 1.10, 0.26, 0.66, 0.72],
				[1.50, 1.16, 0.26, 0.76, 0.82], [0.70, 1.12, 0.26, 0.80, 0.86], [-0.20, 1.12, 0.26, 0.84, 0.90],
				[-1.10, 1.18, 0.26, 0.90, 0.96], [-1.90, 1.20, 0.26, 0.92, 0.98], [-2.55, 1.14, 0.30, 0.92, 1.00],
				[-2.90, 1.02, 0.42, 0.88, 1.00],
			],
			"canopy": [
				[1.35, 0.56, 0.78, 0.79], [0.95, 0.70, 0.79, 1.00], [0.40, 0.76, 0.80, 1.20], [-0.30, 0.76, 0.84, 1.24],
				[-1.00, 0.70, 0.88, 1.14], [-1.60, 0.52, 0.92, 1.00], [-1.95, 0.30, 0.94, 0.95],
			],
			"skin": {"doors": 2, "vents": true, "louvres": true, "arches": false, "stripe": Color(1.0, 0.62, 0.12)},
			"mirrors": false, "half_width": 1.8, "height": 1.3,
			"cockpit": Vector3(0.0, 1.12, 0.35),
			"pods": [[1.54, 0.42, 1.85, 0.42], [-1.54, 0.42, 1.85, 0.42], [1.58, 0.44, -2.05, 0.44], [-1.58, 0.44, -2.05, 0.44]],
			"plates": [
				["paint", [Vector2(1.02, 2.40), Vector2(1.30, 2.22), Vector2(1.30, 1.50), Vector2(1.02, 1.32)], 0.42, 0.10],
				["paint", [Vector2(-1.02, 2.40), Vector2(-1.02, 1.32), Vector2(-1.30, 1.50), Vector2(-1.30, 2.22)], 0.42, 0.10],
				["paint", [Vector2(1.10, -1.50), Vector2(1.32, -1.68), Vector2(1.32, -2.42), Vector2(1.10, -2.60)], 0.44, 0.11],
				["paint", [Vector2(-1.10, -1.50), Vector2(-1.10, -2.60), Vector2(-1.32, -2.42), Vector2(-1.32, -1.68)], 0.44, 0.11],
			],
			"fins": [
				["paint", [Vector2(-1.80, 0.98), Vector2(-2.86, 1.00), Vector2(-2.86, 1.24), Vector2(-2.20, 1.24)], 0.12, 0.0],    # dorsal spine
				["glow", [Vector2(-2.30, 1.25), Vector2(-2.80, 1.25), Vector2(-2.80, 1.27), Vector2(-2.30, 1.27)], 0.04, 0.0],
				["trim", [Vector2(1.20, 0.40), Vector2(-0.70, 0.40), Vector2(-0.70, 0.72), Vector2(0.95, 0.66)], 0.03, 1.18],      # flank armour
				["trim", [Vector2(1.20, 0.40), Vector2(-0.70, 0.40), Vector2(-0.70, 0.72), Vector2(0.95, 0.66)], 0.03, -1.18],
				["trim", [Vector2(-1.00, 0.44), Vector2(-2.50, 0.44), Vector2(-2.50, 0.80), Vector2(-1.30, 0.84)], 0.03, 1.22],
				["trim", [Vector2(-1.00, 0.44), Vector2(-2.50, 0.44), Vector2(-2.50, 0.80), Vector2(-1.30, 0.84)], 0.03, -1.22],
				["paint", [Vector2(-2.10, 1.00), Vector2(-2.85, 1.00), Vector2(-3.00, 1.38), Vector2(-2.62, 1.38)], 0.03, 0.86],  # tail fins
				["paint", [Vector2(-2.10, 1.00), Vector2(-2.85, 1.00), Vector2(-3.00, 1.38), Vector2(-2.62, 1.38)], 0.03, -0.86],
			],
			"extras": [
				["alloy", Vector3(0.0, 0.30, 2.90), Vector3(0.14, 0.14, 0.70)],     # chin cannon
				["trim", Vector3(0.0, 0.30, 2.58), Vector3(0.30, 0.20, 0.30)],
				["alloy", Vector3(1.16, 0.30, 0.0), Vector3(0.08, 0.08, 1.40)],     # missile rails
				["alloy", Vector3(-1.16, 0.30, 0.0), Vector3(0.08, 0.08, 1.40)],
				["glow", Vector3(0.46, 0.66, -2.91), Vector3(0.50, 0.24, 0.04)],    # main engines
				["glow", Vector3(-0.46, 0.66, -2.91), Vector3(0.50, 0.24, 0.04)],
				["lamp", Vector3(0.70, 0.56, 2.69), Vector3(0.36, 0.05, 0.04)],     # headlamp bars
				["lamp", Vector3(-0.70, 0.56, 2.69), Vector3(0.36, 0.05, 0.04)],
				["glow", Vector3(1.31, 0.42, 1.86), Vector3(0.02, 0.04, 0.68)],     # sponson edge lights
				["glow", Vector3(-1.31, 0.42, 1.86), Vector3(0.02, 0.04, 0.68)],
				["glow", Vector3(1.33, 0.44, -2.05), Vector3(0.02, 0.04, 0.70)],
				["glow", Vector3(-1.33, 0.44, -2.05), Vector3(0.02, 0.04, 0.70)],
				["glow", Vector3(0.0, 0.245, -0.1), Vector3(1.2, 0.02, 4.0)],      # belly glow
			],
			"spot": [-20.5, -2.4, -PI / 2.0],
			"jet": {"min": 32.0, "cruise": 46.0, "max": 68.0, "boost": 92.0, "pitch": 1.0, "roll": 2.0,
				"yaw": 0.25, "boost_time": 5.0, "boost_recharge": 8.5, "cam": Vector3(0.0, 2.6, -11.0)},
			"armour": {"hull": 180.0, "shield": 50.0},
			"weapons": {"cannon": -1, "missile": 8, "flare": 10}, "muzzle": Vector3(0.0, 0.30, 3.3),
			"engines": [[0.46, 0.66, -2.94, 0.15], [-0.46, 0.66, -2.94, 0.15]],
		},
		{
			# A hover dart: narrow and very low, small fans ahead, big ones behind, long swept
			# tail fins and canards. The quickest thing in the sky and the most fragile.
			"name": "SCYTHE", "kind": "hover dart", "facet": true, "seed": 5103,
			"paint": Color(0.05, 0.17, 0.19), "glow": Color(1.0, 0.2, 0.75),
			"fly": true, "max_speed": 54.0, "ground_speed": 30.0, "accel": 16.0, "turn": 1.9, "climb": 13.0,
			"top_ratio": 0.70,
			"body": [
				[2.80, 0.26, 0.26, 0.28, 0.30], [2.50, 0.56, 0.20, 0.34, 0.38], [1.90, 0.74, 0.18, 0.44, 0.49],
				[1.20, 0.80, 0.18, 0.52, 0.57], [0.40, 0.80, 0.18, 0.56, 0.61], [-0.40, 0.84, 0.18, 0.60, 0.65],
				[-1.20, 0.86, 0.18, 0.62, 0.67], [-1.90, 0.80, 0.20, 0.60, 0.66], [-2.40, 0.66, 0.26, 0.56, 0.64],
				[-2.60, 0.52, 0.32, 0.52, 0.60],
			],
			"canopy": [
				[1.20, 0.36, 0.54, 0.55], [0.85, 0.48, 0.55, 0.74], [0.35, 0.54, 0.57, 0.90], [-0.25, 0.52, 0.60, 0.92],
				[-0.85, 0.42, 0.62, 0.80], [-1.35, 0.26, 0.64, 0.66],
			],
			"skin": {"doors": 0, "intake": true, "vents": true, "arches": false, "stripe": Color(1.0, 0.2, 0.75)},
			"sport": true, "mirrors": false, "half_width": 1.6, "height": 0.95,
			"cockpit": Vector3(0.0, 0.82, 0.15),
			"pods": [[1.06, 0.28, 1.68, 0.28], [-1.06, 0.28, 1.68, 0.28], [1.24, 0.38, -1.80, 0.38], [-1.24, 0.38, -1.80, 0.38]],
			"plates": [
				["paint", [Vector2(0.64, 1.96), Vector2(0.86, 1.84), Vector2(0.86, 1.50), Vector2(0.68, 1.42)], 0.29, 0.07],
				["paint", [Vector2(-0.64, 1.96), Vector2(-0.68, 1.42), Vector2(-0.86, 1.50), Vector2(-0.86, 1.84)], 0.29, 0.07],
				["paint", [Vector2(0.78, -1.40), Vector2(0.96, -1.54), Vector2(0.96, -2.06), Vector2(0.72, -2.22)], 0.38, 0.09],
				["paint", [Vector2(-0.78, -1.40), Vector2(-0.72, -2.22), Vector2(-0.96, -2.06), Vector2(-0.96, -1.54)], 0.38, 0.09],
				["paint", [Vector2(0.24, 2.30), Vector2(0.78, 2.10), Vector2(0.78, 2.02), Vector2(0.28, 2.06)], 0.27, 0.03],   # canards
				["paint", [Vector2(-0.24, 2.30), Vector2(-0.28, 2.06), Vector2(-0.78, 2.02), Vector2(-0.78, 2.10)], 0.27, 0.03],
			],
			"fins": [
				["paint", [Vector2(-1.30, 0.64), Vector2(-2.50, 0.62), Vector2(-2.95, 1.16), Vector2(-2.62, 1.16)], 0.02, 0.52],
				["paint", [Vector2(-1.30, 0.64), Vector2(-2.50, 0.62), Vector2(-2.95, 1.16), Vector2(-2.62, 1.16)], 0.02, -0.52],
				["glow", [Vector2(-2.62, 1.16), Vector2(-2.95, 1.16), Vector2(-2.93, 1.13), Vector2(-2.60, 1.13)], 0.025, 0.52],
				["glow", [Vector2(-2.62, 1.16), Vector2(-2.95, 1.16), Vector2(-2.93, 1.13), Vector2(-2.60, 1.13)], 0.025, -0.52],
				["trim", [Vector2(0.30, 0.24), Vector2(-0.90, 0.24), Vector2(-0.90, 0.50), Vector2(-0.30, 0.50)], 0.035, 0.84],   # flank scoops
				["trim", [Vector2(0.30, 0.24), Vector2(-0.90, 0.24), Vector2(-0.90, 0.50), Vector2(-0.30, 0.50)], 0.035, -0.84],
			],
			"extras": [
				["glow", Vector3(0.0, 0.44, -2.61), Vector3(0.62, 0.20, 0.04)],     # main engine
				["lamp", Vector3(0.36, 0.33, 2.52), Vector3(0.24, 0.025, 0.04)],    # headlamp slits
				["lamp", Vector3(-0.36, 0.33, 2.52), Vector3(0.24, 0.025, 0.04)],
				["glow", Vector3(0.86, 0.29, 1.67), Vector3(0.02, 0.03, 0.34)],     # sponson edge lights
				["glow", Vector3(-0.86, 0.29, 1.67), Vector3(0.02, 0.03, 0.34)],
				["glow", Vector3(0.97, 0.38, -1.80), Vector3(0.02, 0.03, 0.50)],
				["glow", Vector3(-0.97, 0.38, -1.80), Vector3(0.02, 0.03, 0.50)],
				["glow", Vector3(0.0, 0.165, 0.0), Vector3(0.8, 0.02, 3.6)],       # belly glow
			],
			"spot": [-7.5, -2.4, -PI / 2.0],   # (was x -27: in the x = -28 / z = 0 crossing; the road audit)
			"jet": {"min": 26.0, "cruise": 56.0, "max": 90.0, "boost": 120.0, "pitch": 1.6, "roll": 3.6,
				"yaw": 0.40, "boost_time": 3.5, "boost_recharge": 6.5, "cam": Vector3(0.0, 2.3, -10.0)},
			"armour": {"hull": 75.0, "shield": 25.0},
			"weapons": {"cannon": -1, "missile": 4, "flare": 8}, "muzzle": Vector3(0.0, 0.32, 2.9),
			"engines": [[0.17, 0.44, -2.64, 0.10], [-0.17, 0.44, -2.64, 0.10]],
		},
		# Two 80s road cars in the VESPER's family (1 Dec 2026). Each has its own seed, so adding them draws
		# nothing from the world's random numbers. Original shapes and names.
		{
			# Rear-engine sports coupe: short nose, front wheels near it, one long fastback from the roof to a
			# low tail, wide rear haunches and staggered wheels, a flat tail wing on the engine lid.
			"lamp_style": "popup", "name": "STRIX", "kind": "rear-engine coupe", "seed": 5201,
			"contour": {"haunch": 0.07, "lift": 0.08, "valley": 0.06, "flank": 0.05, "shoulder": 0.04, "crown": 0.04},
			"rim": ["spoke", Color(0.80, 0.82, 0.86)], "rear_louvres": true,
			"paint": Color(0.56, 0.60, 0.66), "glow": Color(1.0, 0.22, 0.70),
			"slide": 12.0, "grip": 29.0, "max_speed": 44.0, "accel": 13.5, "turn": 2.05, "top_ratio": 0.74,
			"hill": 0.40, "rough": 0.28,
			"body": [
				[2.12, 0.60, 0.26, 0.36, 0.40], [1.98, 0.80, 0.20, 0.47, 0.53], [1.70, 0.86, 0.18, 0.60, 0.66],
				[1.30, 0.88, 0.18, 0.67, 0.73], [0.85, 0.87, 0.18, 0.69, 0.75], [0.20, 0.88, 0.18, 0.70, 0.76],
				[-0.45, 0.93, 0.18, 0.71, 0.77], [-1.00, 0.99, 0.18, 0.75, 0.81], [-1.55, 0.98, 0.19, 0.75, 0.81],
				[-1.95, 0.93, 0.24, 0.73, 0.80], [-2.15, 0.85, 0.32, 0.69, 0.77],
			],
			"canopy": [
				[0.88, 0.54, 0.74, 0.75], [0.50, 0.66, 0.75, 1.10], [0.10, 0.69, 0.76, 1.29], [-0.35, 0.69, 0.75, 1.31],
				[-0.80, 0.66, 0.79, 1.22], [-1.25, 0.60, 0.81, 1.08], [-1.65, 0.50, 0.81, 0.94], [-1.95, 0.38, 0.80, 0.84],
				[-2.06, 0.30, 0.79, 0.795],
			],
			"wheels": [[1.30, 0.80, 0.29, 0.24], [-1.00, 0.86, 0.33, 0.30]],
			"skin": {"doors": 2},
			"sport": true, "wing": [-1.90, 0.99, 1.60],
			"extras": [
				["trim", Vector3(0.0, 0.48, -2.16), Vector3(1.40, 0.05, 0.03)],    # full-width tail reflector
			],
			"spot": [-2.0, -19.5, PI],
		},
		{
			# Sport saloon: upright three-box glasshouse, a forward-leaning shark nose, squared black arch flares,
			# a raised boot with a lip spoiler, charcoal lower body and one colour band down the flank.
			"name": "MARSHAL", "kind": "sport saloon", "seed": 5202,
			"contour": {"haunch": 0.03, "lift": 0.01, "flank": 0.025, "shoulder": 0.015, "crown": 0.02, "deck_crease": true},
			"rim": ["mesh", Color(0.78, 0.80, 0.84)], "flares": true, "lower": Color(0.12, 0.12, 0.14),
			"paint": Color(0.90, 0.90, 0.88), "glow": Color(0.25, 0.60, 1.0),
			"slide": 14.0, "grip": 31.0, "max_speed": 38.0, "accel": 11.0, "turn": 1.95, "top_ratio": 0.86,
			"hill": 0.42, "rough": 0.32,
			"body": [
				[2.18, 0.80, 0.38, 0.60, 0.64], [2.10, 0.87, 0.22, 0.63, 0.69], [1.70, 0.91, 0.20, 0.68, 0.74],
				[1.35, 0.93, 0.20, 0.70, 0.76], [0.70, 0.91, 0.20, 0.72, 0.78], [0.0, 0.91, 0.20, 0.73, 0.79],
				[-0.80, 0.91, 0.20, 0.74, 0.80], [-1.30, 0.93, 0.20, 0.76, 0.82], [-1.80, 0.91, 0.21, 0.79, 0.86],
				[-2.10, 0.87, 0.28, 0.79, 0.86], [-2.18, 0.82, 0.34, 0.77, 0.84],
			],
			"canopy": [
				[0.80, 0.60, 0.78, 0.79], [0.55, 0.70, 0.79, 1.10], [0.28, 0.73, 0.80, 1.36], [-0.75, 0.73, 0.80, 1.38],
				[-1.12, 0.70, 0.82, 1.30], [-1.45, 0.60, 0.85, 0.865],
			],
			"wheels": [[1.35, 0.83, 0.31, 0.24], [-1.30, 0.83, 0.31, 0.24]],
			"skin": {"doors": 2, "band": Color(0.25, 0.60, 1.0)}, "nose_lamps": 2,   # twin-lamp clusters let into the nose
			"extras": [
				["paint", Vector3(0.0, 0.915, -2.02), Vector3(1.46, 0.04, 0.20)],   # boot lip spoiler
			],
			"spot": [-42.0, -26.0, PI / 2.0],   # (was (-2, -26): in the x = 0 / z = -28 crossing; the road audit, 2 Dec 2026)
		},
			# A ducted-fan gunship (4 Dec 2026; the user wanted a heavy VTOL in the spirit of a fan-lift concept, with the
		# jet cockpit): an angular armoured hull with a stepped canopy, two big lift fans on stub wings that stay
		# flat (`pods_fixed`: it stands on skids, the fans tip forward to fly), a swept aft wing, twin tails canted
		# out, a twin-barrel chin gun and rocket pods under the stubs. Original shape and name; own seed.
		{
			"name": "HARROW", "kind": "fan gunship", "facet": true, "seed": 5104, "pods_fixed": true,
			"paint": Color(0.27, 0.29, 0.31), "glow": Color(0.62, 1.0, 0.2),
			"fly": true, "max_speed": 36.0, "ground_speed": 14.0, "accel": 10.0, "turn": 1.5, "climb": 11.0,
			"top_ratio": 0.78,
			"body": [
				[3.40, 0.18, 0.62, 0.66, 0.68], [3.10, 0.46, 0.50, 0.74, 0.80], [2.50, 0.74, 0.42, 0.86, 0.96],
				[1.70, 0.92, 0.40, 0.96, 1.08], [0.80, 1.02, 0.40, 1.04, 1.18], [-0.20, 1.06, 0.42, 1.10, 1.26],
				[-1.20, 1.00, 0.46, 1.14, 1.32], [-2.10, 0.86, 0.52, 1.14, 1.32], [-2.80, 0.66, 0.60, 1.10, 1.26],
				[-3.20, 0.46, 0.68, 1.04, 1.18],
			],
			"canopy": [
				[2.30, 0.40, 0.92, 0.93], [1.90, 0.56, 0.98, 1.22], [1.30, 0.66, 1.04, 1.46], [0.60, 0.66, 1.12, 1.52],
				[-0.10, 0.58, 1.20, 1.46], [-0.70, 0.40, 1.24, 1.34], [-1.00, 0.24, 1.26, 1.28],
			],
			"skin": {"doors": 2, "vents": true, "louvres": true, "arches": false, "stripe": Color(0.62, 1.0, 0.2)},
			"mirrors": false, "half_width": 3.1, "height": 1.6,
			"cockpit": Vector3(0.0, 1.38, 0.9),
			"pods": [[2.30, 1.00, -0.35, 0.74, 0.42], [-2.30, 1.00, -0.35, 0.74, 0.42]],
			"plates": [
				["paint", [Vector2(0.85, 0.30), Vector2(1.66, 0.05), Vector2(1.66, -0.85), Vector2(0.85, -1.05)], 1.00, 0.22],   # fan stubs
				["paint", [Vector2(-0.85, 0.30), Vector2(-0.85, -1.05), Vector2(-1.66, -0.85), Vector2(-1.66, 0.05)], 1.00, 0.22],
				["trim", [Vector2(0.85, 0.10), Vector2(1.60, -0.10), Vector2(1.60, -0.70), Vector2(0.85, -0.90)], 0.86, 0.05],
				["trim", [Vector2(-0.85, 0.10), Vector2(-0.85, -0.90), Vector2(-1.60, -0.70), Vector2(-1.60, -0.10)], 0.86, 0.05],
				["paint", [Vector2(0.75, -1.30), Vector2(2.90, -2.35), Vector2(2.90, -2.72), Vector2(0.75, -2.70)], 1.08, 0.07],  # aft wing
				["paint", [Vector2(-0.75, -1.30), Vector2(-0.75, -2.70), Vector2(-2.90, -2.72), Vector2(-2.90, -2.35)], 1.08, 0.07],
				["glow", [Vector2(2.70, -2.38), Vector2(2.90, -2.38), Vector2(2.90, -2.70), Vector2(2.70, -2.70)], 1.08, 0.08],
				["glow", [Vector2(-2.70, -2.38), Vector2(-2.70, -2.70), Vector2(-2.90, -2.70), Vector2(-2.90, -2.38)], 1.08, 0.08],
			],
			"canted_fins": [
				["paint", [Vector2(-1.95, 1.22), Vector2(-3.00, 1.22), Vector2(-3.30, 2.05), Vector2(-2.85, 2.05)], 0.035, 0.62, -0.42, 1.22],
				["paint", [Vector2(-1.95, 1.22), Vector2(-3.00, 1.22), Vector2(-3.30, 2.05), Vector2(-2.85, 2.05)], 0.035, -0.62, 0.42, 1.22],
				["glow", [Vector2(-2.85, 2.05), Vector2(-3.30, 2.05), Vector2(-3.28, 2.01), Vector2(-2.83, 2.01)], 0.04, 0.62, -0.42, 1.22],
				["glow", [Vector2(-2.85, 2.05), Vector2(-3.30, 2.05), Vector2(-3.28, 2.01), Vector2(-2.83, 2.01)], 0.04, -0.62, 0.42, 1.22],
			],
			"fins": [
				["paint", [Vector2(-0.90, 1.30), Vector2(-2.70, 1.28), Vector2(-2.70, 1.44), Vector2(-1.40, 1.44)], 0.16, 0.0],   # dorsal spine
				["trim", [Vector2(2.20, 0.46), Vector2(0.60, 0.44), Vector2(0.60, 0.80), Vector2(1.90, 0.78)], 0.03, 0.98],      # flank armour
				["trim", [Vector2(2.20, 0.46), Vector2(0.60, 0.44), Vector2(0.60, 0.80), Vector2(1.90, 0.78)], 0.03, -0.98],
				["trim", [Vector2(-1.30, 0.50), Vector2(-2.60, 0.58), Vector2(-2.60, 0.90), Vector2(-1.50, 0.94)], 0.03, 0.88],
				["trim", [Vector2(-1.30, 0.50), Vector2(-2.60, 0.58), Vector2(-2.60, 0.90), Vector2(-1.50, 0.94)], 0.03, -0.88],
			],
			"extras": [
				["trim", Vector3(0.0, 0.36, 2.55), Vector3(0.40, 0.24, 0.42)],      # chin turret
				["alloy", Vector3(0.07, 0.34, 3.10), Vector3(0.06, 0.06, 0.80)],    # twin barrels
				["alloy", Vector3(-0.07, 0.34, 3.10), Vector3(0.06, 0.06, 0.80)],
				["alloy", Vector3(1.28, 0.80, -0.30), Vector3(0.20, 0.18, 1.10)],    # rocket pods under the stubs
				["alloy", Vector3(-1.28, 0.80, -0.30), Vector3(0.20, 0.18, 1.10)],
				["trim", Vector3(1.28, 0.80, 0.26), Vector3(0.16, 0.14, 0.02)],
				["trim", Vector3(-1.28, 0.80, 0.26), Vector3(0.16, 0.14, 0.02)],
				["trim", Vector3(0.75, 0.06, 0.0), Vector3(0.10, 0.07, 3.80)],      # skids
				["trim", Vector3(-0.75, 0.06, 0.0), Vector3(0.10, 0.07, 3.80)],
				["alloy", Vector3(0.70, 0.24, 1.30), Vector3(0.07, 0.34, 0.07)],    # skid struts
				["alloy", Vector3(-0.70, 0.24, 1.30), Vector3(0.07, 0.34, 0.07)],
				["alloy", Vector3(0.70, 0.27, -1.40), Vector3(0.07, 0.40, 0.07)],
				["alloy", Vector3(-0.70, 0.27, -1.40), Vector3(0.07, 0.40, 0.07)],
				["glow", Vector3(0.30, 0.90, -3.21), Vector3(0.30, 0.20, 0.04)],    # main engines
				["glow", Vector3(-0.30, 0.90, -3.21), Vector3(0.30, 0.20, 0.04)],
				["lamp", Vector3(0.42, 0.62, 2.95), Vector3(0.22, 0.04, 0.04)],     # headlamp slits
				["lamp", Vector3(-0.42, 0.62, 2.95), Vector3(0.22, 0.04, 0.04)],
				["glow", Vector3(1.56, 1.00, -0.40), Vector3(0.02, 0.05, 0.80)],    # stub edge lights
				["glow", Vector3(-1.56, 1.00, -0.40), Vector3(0.02, 0.05, 0.80)],
				["glow", Vector3(0.0, 0.385, 0.0), Vector3(1.2, 0.02, 4.4)],       # belly glow
			],
			"spot": [-56.0, -77.0, PI / 2.0],
			# Heavy and steady: slow to roll, the most hull and shield, the most rockets.
			"jet": {"min": 22.0, "cruise": 40.0, "max": 60.0, "boost": 82.0, "pitch": 0.9, "roll": 1.6,
				"yaw": 0.35, "boost_time": 5.0, "boost_recharge": 9.0, "cam": Vector3(0.0, 3.6, -14.0)},
			"armour": {"hull": 220.0, "shield": 60.0},
			"weapons": {"cannon": -1, "missile": 12, "flare": 12}, "muzzle": Vector3(0.0, 0.34, 3.6),
			"engines": [[0.30, 0.90, -3.24, 0.12], [-0.30, 0.90, -3.24, 0.12]],
		},
	]


## The BAILIFF: the corps' driverless patrol car (patrol.gd; heat.gd sends it when Law heat is 2+ and he is driving).
## An original four-door on the MERIDIAN saloon's frame: graphite, no cabin (nobody sits in it:
## the glass is dark), a cold violet trim line. Not in `all()`: it is not in the fleet, the GARAGE or LOWLIGHT_DRIVE.
## Its own `seed`, so building it draws nothing from the world's random numbers.
static func bailiff() -> Dictionary:
	var base: Dictionary = {}
	for r in all():
		if r["name"] == "MERIDIAN":
			base = r
	var recipe: Dictionary = base.duplicate(true)
	recipe["name"] = "BAILIFF"
	recipe["kind"] = "corp patrol unit"
	recipe["seed"] = 7311
	recipe["paint"] = Color(0.10, 0.11, 0.13)
	recipe["glow"] = Color(0.62, 0.38, 1.0)
	recipe["rim"] = ["turbine", Color(0.30, 0.31, 0.34)]
	recipe["lamp_style"] = "bar"
	recipe["no_cabin"] = true
	recipe["hover"] = false
	recipe["max_speed"] = 40.0
	recipe["accel"] = 12.0
	recipe["grip"] = 33.0
	recipe["slide"] = 16.0
	recipe["turn"] = 1.9
	recipe.erase("spot")
	return recipe
