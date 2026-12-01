@tool
extends EditorExportPlugin


func _get_name() -> String:
	return "BuildId"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var id := head_id()
	if id == "":
		push_warning("Build ID: no git HEAD found; the HUD will show '?'.")
		return
	add_file("res://BUILD_ID", id.to_utf8_buffer(), false)
	print("Build ID: ", id)


## Short commit id of the repo's HEAD: a loose ref, or packed-refs (GitHub Desktop packs them).
static func head_id() -> String:
	var git := ProjectSettings.globalize_path("res://.git/")
	var head := FileAccess.get_file_as_string(git + "HEAD").strip_edges()
	if head.begins_with("ref: "):
		var ref := head.substr(5)
		var loose := FileAccess.get_file_as_string(git + ref).strip_edges()
		if loose != "":
			head = loose
		else:
			head = ""
			for line in FileAccess.get_file_as_string(git + "packed-refs").split("\n"):
				if line.ends_with(" " + ref):
					head = line.get_slice(" ", 0)
					break
	return head.substr(0, 7) if head.length() >= 7 else ""
