extends SceneTree
## Makes models/anims/stand.res: the street character standing still, taken
## from the first moment of Mixamo's "Start Walking" clip (before she steps off).
## The source FBX is not in this repo. To rerun: put it in a scratch Godot
## project as start_walking.fbx, copy this script there, import, and run
##   godot --headless --path <scratch> -s res://extract_stand.gd

const OUT := "/home/claude/lowlight/models/anims/stand.res"


func _init() -> void:
	var scene: Node = load("res://start_walking.fbx").instantiate()
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var src: Animation = player.get_animation(player.get_animation_list()[0])
	var out := Animation.new()
	out.length = 1.0
	out.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
			continue
		var track := out.add_track(type)
		out.track_set_path(track, src.track_get_path(i))
		match type:
			Animation.TYPE_POSITION_3D: out.position_track_insert_key(track, 0.0, src.position_track_interpolate(i, 0.0))
			Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(track, 0.0, src.rotation_track_interpolate(i, 0.0))
			Animation.TYPE_SCALE_3D: out.scale_track_insert_key(track, 0.0, src.scale_track_interpolate(i, 0.0))
	print("## tracks ", out.get_track_count(), " saved ", ResourceSaver.save(out, OUT, ResourceSaver.FLAG_COMPRESS))
	quit()
