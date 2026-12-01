@tool
extends EditorPlugin
## Exported builds have no .git, so main.gd `_build_id` reads res://BUILD_ID instead.
## This plugin puts that file into every export (editor or command line), from the
## repo's HEAD at export time: nothing to remember, nothing committed.

var exporter: EditorExportPlugin


func _enter_tree() -> void:
	exporter = preload("res://addons/build_id/exporter.gd").new()
	add_export_plugin(exporter)


func _exit_tree() -> void:
	remove_export_plugin(exporter)
	exporter = null
