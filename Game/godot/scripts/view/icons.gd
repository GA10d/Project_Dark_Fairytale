class_name Icons
extends RefCounted
## 图标：运行时把 SVG 栅格化成贴图（白色，按需着色）

static var _cache := {}

static func tex(icon: String, scale := 2.0) -> Texture2D:
	var key := "%s@%s" % [icon, scale]
	if _cache.has(key): return _cache[key]
	var path := "res://assets/icons/%s.svg" % icon
	var img: Image
	if FileAccess.file_exists(path):
		img = Image.new()
		img.load_svg_from_string(FileAccess.get_file_as_string(path), scale)
	elif ResourceLoader.exists(path):
		# Exported SVGs are imported textures. Match the pixel dimensions
		# used by Sprite3D and the HUD in the editor.
		var imported := load(path) as Texture2D
		if imported:
			img = imported.get_image()
			if img:
				if img.is_compressed(): img.decompress()
				img.resize(maxi(1, roundi(img.get_width() * scale)), maxi(1, roundi(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	if img == null or img.is_empty(): return null
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t
