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
## skin:    options for Tex.car_skin (doors, intake, vents, louvres, stripe, band, arches,
##          windows)
## extras:  loose parts, [material, position, size]; materials are paint, trim,
##          alloy, lamp, tail, glow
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
## weapons: aircraft only: loadout, weapon name (weapons.gd WEAPONS) -> rounds carried (-1 no
##          limit); muzzle is where on the craft they leave from


static func all() -> Array:
	return [
		{
			"name": "VESPER GT", "kind": "supercar",
			"paint": Color(0.86, 0.05, 0.07), "glow": Color(0.2, 0.95, 1.0),
			"slide": 12.5, "max_speed": 24.0, "accel": 10.0, "turn": 1.9, "top_ratio": 0.80,
			"hill": 0.40, "rough": 0.25,
			"body": [
				[2.30, 0.55, 0.24, 0.28, 0.30], [2.10, 0.80, 0.17, 0.36, 0.40], [1.75, 0.92, 0.16, 0.50, 0.55],
				[1.38, 0.97, 0.16, 0.63, 0.68], [0.95, 0.94, 0.16, 0.62, 0.67], [0.20, 0.93, 0.16, 0.63, 0.68],
				[-0.60, 0.97, 0.16, 0.67, 0.72], [-1.32, 1.03, 0.16, 0.72, 0.77], [-1.90, 1.00, 0.19, 0.73, 0.79],
				[-2.25, 0.94, 0.30, 0.71, 0.81],
			],
			"canopy": [
				[1.05, 0.50, 0.66, 0.67], [0.70, 0.62, 0.66, 0.86], [0.20, 0.68, 0.67, 1.06], [-0.30, 0.68, 0.69, 1.10],
				[-0.90, 0.62, 0.72, 0.98], [-1.50, 0.48, 0.74, 0.82], [-1.85, 0.30, 0.76, 0.775],
			],
			"wheels": [[1.38, 0.855, 0.31, 0.26], [-1.32, 0.915, 0.31, 0.26]],
			"skin": {"doors": 2, "intake": true, "vents": true, "louvres": true},
			"sport": true, "wing": [-2.05, 1.03, 1.72],
			"spot": [-2.0, -12.5, PI],
		},
		{
			"name": "MERIDIAN", "kind": "saloon",
			"paint": Color(0.05, 0.33, 0.40), "glow": Color(1.0, 0.7, 0.2),
			"slide": 15.0, "max_speed": 20.0, "accel": 7.0, "turn": 1.7, "top_ratio": 0.82,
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
			"name": "PIP", "kind": "city pod",
			"paint": Color(0.95, 0.74, 0.08), "glow": Color(1.0, 0.25, 0.6),
			"slide": 15.0, "max_speed": 16.0, "accel": 8.0, "turn": 2.4, "top_ratio": 0.82,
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
			"name": "BRUNT", "kind": "pickup",
			"paint": Color(0.85, 0.33, 0.05), "glow": Color(0.2, 0.95, 1.0),
			"slide": 15.0, "max_speed": 18.0, "accel": 7.0, "turn": 1.5, "top_ratio": 0.90,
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
			"name": "CARRIER", "kind": "courier van",
			"paint": Color(0.84, 0.85, 0.90), "glow": Color(1.0, 0.25, 0.6),
			"slide": 17.0, "max_speed": 16.0, "accel": 6.0, "turn": 1.5, "top_ratio": 0.90,
			"hill": 0.42, "rough": 0.40,
			"body": [
				[2.50, 0.78, 0.36, 0.90, 1.00], [2.30, 0.94, 0.30, 1.10, 1.25], [1.90, 0.98, 0.28, 1.30, 1.60],
				[1.30, 0.98, 0.28, 1.60, 2.02], [0.0, 0.98, 0.28, 1.66, 2.08], [-2.20, 0.98, 0.28, 1.66, 2.08],
				[-2.50, 0.94, 0.34, 1.60, 2.04],
			],
			"canopy": [
				[2.38, 0.74, 0.95, 1.22], [2.12, 0.92, 1.05, 1.60], [1.72, 0.96, 1.25, 1.94], [1.36, 0.96, 1.50, 2.17],
				[1.15, 0.88, 1.90, 2.21], [1.00, 0.60, 2.10, 2.12],
			],
			"wheels": [[1.75, 0.87, 0.36, 0.26], [-1.60, 0.87, 0.36, 0.26]],
			"skin": {"doors": 2, "band": Color(1.0, 0.2, 0.55), "windows": [0.75, 1.85]},
			"mirrors": false,
			"extras": [
				["trim", Vector3(1.02, 1.25, 1.75), Vector3(0.12, 0.2, 0.08)],     # door mirrors
				["trim", Vector3(-1.02, 1.25, 1.75), Vector3(0.12, 0.2, 0.08)],
				["glow", Vector3(0.0, 2.13, -0.9), Vector3(1.2, 0.03, 2.2)],       # roof signal panel
			],
			"spot": [8.0, -26.0, -PI / 2.0],
		},
		{
			"name": "RIDGE", "kind": "off-roader",
			"paint": Color(0.27, 0.35, 0.15), "glow": Color(1.0, 0.7, 0.2),
			"slide": 16.0, "max_speed": 19.0, "accel": 7.0, "turn": 1.5, "top_ratio": 0.88,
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
				["trim", Vector3(0.0, 0.52, 2.38), Vector3(1.5, 0.14, 0.08)],      # bull bar
			],
			"spot": [30.0, 14.0, PI],
		},
		{
			"name": "BASTION", "kind": "muscle coupe",
			"paint": Color(0.38, 0.09, 0.58), "glow": Color(0.3, 1.0, 0.5),
			"slide": 11.5, "max_speed": 22.0, "accel": 11.0, "turn": 1.75, "top_ratio": 0.82,
			"hill": 0.40, "rough": 0.30,
			"body": [
				[2.45, 0.84, 0.26, 0.54, 0.58], [2.25, 0.96, 0.20, 0.66, 0.72], [1.55, 0.99, 0.19, 0.74, 0.80],
				[0.40, 0.98, 0.19, 0.76, 0.82], [-0.80, 0.99, 0.19, 0.78, 0.84], [-1.50, 1.01, 0.19, 0.80, 0.86],
				[-2.20, 0.99, 0.22, 0.80, 0.88], [-2.45, 0.92, 0.32, 0.74, 0.86],
			],
			"canopy": [
				[0.35, 0.56, 0.80, 0.81], [0.0, 0.70, 0.81, 1.06], [-0.5, 0.74, 0.82, 1.24], [-1.0, 0.74, 0.83, 1.22],
				[-1.7, 0.64, 0.85, 1.02], [-2.2, 0.46, 0.86, 0.87],
			],
			"wheels": [[1.55, 0.87, 0.34, 0.28], [-1.50, 0.89, 0.36, 0.30]],
			"skin": {"doors": 2, "vents": true, "stripe": Color(0.92, 0.92, 0.95)},
			"sport": true,
			"extras": [
				["trim", Vector3(0.0, 0.87, 1.0), Vector3(0.5, 0.07, 0.7)],        # bonnet scoop
				["paint", Vector3(0.0, 0.93, -2.38), Vector3(1.7, 0.04, 0.14)],    # boot spoiler
			],
			"spot": [-14.0, -30.0, -PI / 2.0],
		},
		{
			"name": "LOOP 9", "kind": "shuttle bus",
			"paint": Color(0.10, 0.30, 0.80), "glow": Color(0.2, 0.95, 1.0),
			"slide": 18.0, "max_speed": 14.0, "accel": 4.5, "turn": 1.2, "top_ratio": 0.90,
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
			"skin": {"doors": 4, "band": Color(0.92, 0.92, 0.95)},
			"mirrors": false,
			"extras": [
				["lamp", Vector3(0.0, 1.16, 3.5), Vector3(1.0, 0.12, 0.05)],       # destination board
				["trim", Vector3(1.14, 1.5, 3.0), Vector3(0.12, 0.26, 0.08)],      # mirrors
				["trim", Vector3(-1.14, 1.5, 3.0), Vector3(0.12, 0.26, 0.08)],
			],
			"spot": [14.0, 30.0, PI / 2.0],
		},
		{
			"name": "DUNE RAT", "kind": "buggy",
			"paint": Color(0.50, 0.85, 0.10), "glow": Color(1.0, 0.25, 0.6),
			"slide": 13.0, "max_speed": 20.0, "accel": 10.0, "turn": 2.2, "top_ratio": 0.78,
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
			"name": "KESTREL", "kind": "motorcycle",
			"paint": Color(0.10, 0.45, 1.0), "glow": Color(0.2, 0.95, 1.0),
			"drift": false, "max_speed": 26.0, "accel": 13.0, "turn": 2.3, "top_ratio": 0.70, "lean": 0.5,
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
			"paint": Color(0.72, 0.76, 0.84), "glow": Color(1.0, 0.25, 0.6),
			"fly": true, "max_speed": 38.0, "ground_speed": 18.0, "accel": 12.0, "turn": 1.6, "climb": 10.0,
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
		},
		{
			# A tilt-wing flyer: a teardrop cabin under a high wing with a lift rotor at each
			# tip and a ducted fan behind. The rotors stand upright when parked.
			"name": "PETREL", "kind": "tilt-wing flyer",
			"paint": Color(0.80, 0.86, 0.95), "glow": Color(1.0, 0.8, 0.15),
			"fly": true, "max_speed": 44.0, "ground_speed": 14.0, "accel": 12.0, "turn": 1.5, "climb": 12.0,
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
		},
		{
			# An open-wheel track car: a narrow dart of a body, a bubble canopy, four big
			# exposed wheels on arms and twin engines behind.
			"name": "LANCE", "kind": "track special",
			"paint": Color(0.93, 0.93, 0.95), "glow": Color(1.0, 0.2, 0.15),
			"slide": 11.0, "max_speed": 30.0, "accel": 14.0, "turn": 2.0, "top_ratio": 0.78,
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
	]