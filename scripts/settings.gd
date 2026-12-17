extends RefCounted
## The game settings (sound, flight, rumble and shake, LIGHTING HIGH / LOW, DISPLAY full screen / window), shared by the title screen and the phone's SETTINGS app so both show and
## change the same things. Every change is saved at once (Game.save_game).
## A row is [id, label, kind]: "switch" flips on use or left/right, "slider" steps by STEP
## with left/right (use steps up and wraps to 0 past the top).

const ROWS := [
	["music", "MUSIC", "switch"],
	["music_vol", "MUSIC VOLUME", "slider"],
	["master", "MASTER VOLUME", "slider"],
	["sfx", "EFFECTS VOLUME", "slider"],
	["ambience", "RAIN AND CITY VOLUME", "slider"],
	["invert_y", "INVERT Y (JET)", "switch"],
	["assist", "JET ASSIST", "switch"],
	["rumble", "CONTROLLER RUMBLE", "switch"],
	["shake", "CAMERA SHAKE", "switch"],
	["lighting", "LIGHTING", "switch"],
	["display", "DISPLAY", "switch"],
]
const STEP := 0.1


static func is_on(id: String) -> bool:
	match id:
		"music": return Game.music_on
		"invert_y": return Game.invert_y
		"assist": return Game.flight_assist
		"rumble": return Game.rumble_on
		"shake": return Game.shake_on
		"lighting": return Game.lighting_high
		"display": return Game.fullscreen
	return false


## 0..1 for a slider.
static func level(id: String) -> float:
	match id:
		"music_vol": return float(Game.audio["music"])
		"master": return float(Game.audio["master"])
		"sfx": return float(Game.audio["sfx"])
		"ambience": return float(Game.audio["ambience"])
	return 0.0


static func text(id: String, kind: String) -> String:
	if id == "lighting":
		return "HIGH" if Game.lighting_high else "LOW"
	if id == "display":
		return "FULL SCREEN" if Game.fullscreen else "WINDOW"
	if kind == "switch":
		return "ON" if is_on(id) else "OFF"
	return str(roundi(level(id) * 10.0))


## dir: -1 left, 1 right, 0 use.
static func change(id: String, kind: String, dir: int) -> void:
	if kind == "switch":
		match id:
			"music": Game.music_on = not Game.music_on
			"invert_y": Game.invert_y = not Game.invert_y
			"assist": Game.flight_assist = not Game.flight_assist
			"rumble":
				Game.rumble_on = not Game.rumble_on
				if Game.rumble_on and Game.using_pad:
					for pad in Input.get_connected_joypads():
						Input.start_joy_vibration(pad, 0.3, 0.5, 0.2)   # a nudge, so you know it is on
			"shake": Game.shake_on = not Game.shake_on
			"lighting": Game.lighting_high = not Game.lighting_high   # lighting.gd follows it next frame
			"display":
				Game.fullscreen = not Game.fullscreen
				var main_node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main")
				if main_node != null and main_node.has_method("apply_display"):
					main_node.apply_display()
	else:
		var key := "music" if id == "music_vol" else id
		var v := roundf(float(Game.audio[key]) / STEP)
		if dir == 0:
			v = 0.0 if v >= 10.0 else v + 1.0
		else:
			v = clampf(v + float(dir), 0.0, 10.0)
		Game.audio[key] = v * STEP
		if id == "music_vol" and v > 0.0:
			Game.music_on = true   # turning the volume up means wanting to hear it
	Game.save_game()
