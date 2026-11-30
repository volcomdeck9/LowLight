extends RefCounted
## Normal maps derived from albedo textures, for ps1.gdshader's per-pixel lights (LIGHTING HIGH). Nothing is hand
## painted: the texture's brightness is read as height (dark mortar, cracks and seams sit lower) and turned into a
## tangent-space normal map by the engine (Image.bump_map_to_normal_map), with mipmaps. One map per texture, kept in
## memory by texture and on disk in user://texcache/normals/ by a hash of the texture's pixels, so a repainted texture
## gets a new map and an unchanged one is read back. Strength is not baked in: the material's `normal_strength` sets it.
## Self-lit pixels (alpha 0) are unlit in the shader, so their bumps never show.

const CACHE := "user://texcache/normals/"
const VERSION := "1"        # bump when the way maps are made changes; old files are pruned
const BUMP := 3.0           # engine bump scale: brightness steps of a 512 texture are small

static var _mem := {}       # texture instance id -> ImageTexture (or null when it cannot be read)
static var _pruned := false
static var made := 0        # maps made this run (cold), for the stats line
static var read := 0        # maps read from the disk cache (warm)
static var usec := 0        # time spent here


## The normal map for `tex`, or null (no pixels to read, as headless, or too small to bother).
static func for_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var id := tex.get_instance_id()
	if _mem.has(id):
		return _mem[id]
	var t0 := Time.get_ticks_usec()
	var out: Texture2D = _make(tex)
	usec += Time.get_ticks_usec() - t0
	_mem[id] = out
	return out


static func _make(tex: Texture2D) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var img := tex.get_image()
	if img == null or img.is_empty() or img.get_width() < 16:
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if not _pruned:
		_prune()
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_MD5)
	hc.update(img.get_data())
	hc.update(("%dx%d" % [img.get_width(), img.get_height()]).to_utf8_buffer())
	var key := hc.finish().hex_encode()
	var path := CACHE + key + "_" + VERSION + ".png"
	if FileAccess.file_exists(path):
		var hit := Image.load_from_file(ProjectSettings.globalize_path(path))
		if hit != null and not hit.is_empty():
			hit.generate_mipmaps()
			read += 1
			return ImageTexture.create_from_image(hit)
	# Height = brightness (the engine reads the red channel, so put the luminance there).
	img.convert(Image.FORMAT_RGBA8)
	var lum := img.duplicate()
	lum.convert(Image.FORMAT_L8)
	lum.convert(Image.FORMAT_RGBA8)
	lum.bump_map_to_normal_map(BUMP)
	DirAccess.make_dir_recursive_absolute(CACHE)
	lum.save_png(path)
	lum.generate_mipmaps()
	made += 1
	return ImageTexture.create_from_image(lum)


static func _prune() -> void:
	_pruned = true
	var dir := DirAccess.open(CACHE)
	if dir == null:
		return
	for f in dir.get_files():
		if not f.ends_with("_" + VERSION + ".png"):
			dir.remove(f)
