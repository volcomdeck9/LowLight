extends RefCounted
## The game settings (sound, flight, LIGHTING HIGH / LOW), shared by the title screen and the phone's SETTINGS app so both show and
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
	["lighting", "LIGHTING", "switch"],
]
const STEP := 0.1


static func is_on(id: String) -> bool:
	match id:
		"music": return Game.music_on
		"invert_y": return Game.invert_y
		"assist": return Game.flight_assist
		"lighting": return Game.lighting_high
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
			"lighting": Game.lighting_high = not Game.lighting_high   # lighting.gd follows it next frame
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
