class_name TextureQuality
## Runtime texture tiers without shipping several copies: lower tiers upload the texture from a
## smaller mip level of the same compressed file, so memory really goes down.
## Setting "textures": 0 = 512 px, 1 = 1024 px, 2 = 2048 px (as authored).

const LIMITS := [512, 1024, 2048, 4096]
static var _cache := {}


static func limit() -> int:
	return LIMITS[clampi(int(Settings.get_value("textures")), 0, 3)]


static func get_texture(t: Texture2D) -> Texture2D:
	if t == null or maxi(t.get_width(), t.get_height()) <= limit():
		return t
	var key := "%s:%d" % [t.resource_path if t.resource_path != "" else str(t.get_rid().get_id()), limit()]
	if _cache.has(key):
		return _cache[key]
	var img := t.get_image()
	var out: Texture2D = t
	if img and img.has_mipmaps():
		var level := 0
		var w := img.get_width()
		var h := img.get_height()
		while maxi(w, h) > limit():
			w >>= 1
			h >>= 1
			level += 1
		var from := img.get_mipmap_offset(level)
		var small := Image.create_from_data(w, h, true, img.get_format(), img.get_data().slice(from))
		if small:
			out = ImageTexture.create_from_image(small)
	_cache[key] = out
	return out


static func clear() -> void:
	_cache.clear()
