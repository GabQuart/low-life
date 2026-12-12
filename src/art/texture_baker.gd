class_name TextureBaker
extends RefCounted
## Gera texturas pixeladas/low-res por código (sem assets de terceiros).

static var _cache: Dictionary = {} ## String -> ImageTexture


static func clear_cache() -> void:
	_cache.clear()


static func get_texture(kind: String) -> ImageTexture:
	if _cache.has(kind):
		return _cache[kind]
	var img: Image
	match kind:
		"floor":
			img = _bake_floor()
		"wall":
			img = _bake_wall()
		"wood":
			img = _bake_wood()
		"fabric":
			img = _bake_fabric()
		"metal":
			img = _bake_metal()
		"face_neutral":
			img = _bake_face_neutral()
		"face_closed":
			img = _bake_face_closed()
		_:
			img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
			img.fill(Color.MAGENTA)
	var tex := ImageTexture.create_from_image(img)
	_cache[kind] = tex
	return tex


static func save_png(kind: String, path: String) -> Error:
	var tex := get_texture(kind)
	var img := tex.get_image()
	if img == null:
		return ERR_INVALID_DATA
	return img.save_png(path)


static func _bake_floor() -> Image:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := ArtPalette.color("world", "floor", Color("D9C8A8"))
	var line := ArtPalette.color("world", "floor_line", Color("C4B08C"))
	img.fill(base)
	# Tábuas horizontais pixeladas.
	for y in size:
		for x in size:
			var plank := int(y / 8)
			var shade := 1.0 + 0.04 * float((plank + x / 16) % 3 - 1)
			var c := base * shade
			if y % 8 == 0 or (x % 16 == 0 and (y / 8) % 2 == 0):
				c = line
			elif (x + y * 3) % 17 == 0:
				c = base.darkened(0.06)
			img.set_pixel(x, y, c)
	return img


static func _bake_wall() -> Image:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := ArtPalette.color("world", "wall", Color("F2EEE6"))
	var detail := ArtPalette.color("world", "wall_detail", Color("E4DDD2"))
	img.fill(base)
	for y in size:
		for x in size:
			var n := ((x * 13 + y * 7) % 23)
			if n < 2:
				img.set_pixel(x, y, detail)
			elif y % 32 == 0:
				img.set_pixel(x, y, detail.darkened(0.05))
	# Rodapé / faixa inferior.
	for y in range(size - 6, size):
		for x in size:
			img.set_pixel(x, y, ArtPalette.color("world", "wall_trim", Color("C8BBA8")))
	return img


static func _bake_wood() -> Image:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := ArtPalette.color("furniture", "wood", Color("8B5E3C"))
	var dark := ArtPalette.color("furniture", "wood_dark", Color("6E482E"))
	for y in size:
		for x in size:
			var offset: int = x + int(sin(float(y) * 0.4) * 2.0)
			var grain: int = absi((offset % 6) - 3)
			var c: Color = base.lerp(dark, float(grain) / 6.0)
			if y % 8 == 0:
				c = dark
			img.set_pixel(x, y, c)
	return img


static func _bake_fabric() -> Image:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := ArtPalette.color("furniture", "sofa", Color("5B7C99"))
	var dark := ArtPalette.color("furniture", "sofa_dark", Color("3F5A72"))
	for y in size:
		for x in size:
			var weave := ((x / 2) + (y / 2)) % 2
			var c := base if weave == 0 else base.lerp(dark, 0.25)
			if x % 8 == 0 or y % 8 == 0:
				c = dark.lightened(0.05)
			img.set_pixel(x, y, c)
	return img


static func _bake_metal() -> Image:
	## Porta de geladeira opaca: painéis + junta + puxador (sempre alpha=1).
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := ArtPalette.color("furniture", "fridge", Color("C5CDD8"))
	base.a = 1.0
	var accent := ArtPalette.color("furniture", "fridge_accent", Color("8A93A3"))
	accent.a = 1.0
	var seam := base.darkened(0.14)
	seam.a = 1.0
	var highlight := base.lightened(0.12)
	highlight.a = 1.0
	img.fill(base)
	for y in size:
		for x in size:
			var c := base
			# Painéis superior / inferior.
			if y == size / 2 or y == size / 2 - 1:
				c = seam
			elif x <= 1 or x >= size - 2 or y <= 1 or y >= size - 2:
				c = seam
			elif x >= size - 6 and x <= size - 4 and y > 6 and y < size - 6:
				c = accent # puxador
			elif (x + y * 3) % 21 == 0:
				c = highlight
			img.set_pixel(x, y, c)
	return img


static func _bake_face_neutral() -> Image:
	## Rosto expressivo 64×64 (nearest): olhos grandes, blush, boca simples.
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	# Fundo totalmente transparente (não preto opaco).
	img.fill(Color(0, 0, 0, 0))

	var skin := ArtPalette.color("character", "skin", Color("F0C9A0"))
	var eye_w := ArtPalette.color("character", "eye_white", Color("FFFDF8"))
	var iris := ArtPalette.color("character", "eye_iris", Color("3B2A1E"))
	var outline := ArtPalette.color("character", "eye_outline", Color("1A1410"))
	var blush := ArtPalette.color("character", "blush", Color("E88A8A"))
	var mouth := ArtPalette.color("character", "mouth", Color("5A3030"))

	# Oval de pele (só a área frontal do cartão facial).
	_fill_ellipse(img, 32, 34, 26, 28, skin)

	# Olhos grandes amendoados (híbrido PS1 + chibi).
	_draw_eye(img, 20, 28, 10, 12, eye_w, iris, outline)
	_draw_eye(img, 44, 28, 10, 12, eye_w, iris, outline)

	# Blush em traços diagonais pixelados.
	for i in 6:
		img.set_pixel(12 + i, 41 + (i % 2), blush)
		img.set_pixel(46 + i, 41 + (i % 2), blush)
		img.set_pixel(13 + i, 42 + ((i + 1) % 2), blush.darkened(0.05))
		img.set_pixel(47 + i, 42 + ((i + 1) % 2), blush.darkened(0.05))

	# Boca aberta simples (pixelada).
	for x in range(27, 38):
		img.set_pixel(x, 47, mouth)
	for y in range(48, 52):
		for x in range(29, 36):
			var edge := x == 29 or x == 35 or y == 51
			img.set_pixel(x, y, mouth if edge else mouth.lightened(0.25))

	return img


static func _bake_face_closed() -> Image:
	## Mesmo rosto com olhos fechados (linha) — usado ao dormir.
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var skin := ArtPalette.color("character", "skin", Color("F0C9A0"))
	var outline := ArtPalette.color("character", "eye_outline", Color("1A1410"))
	var blush := ArtPalette.color("character", "blush", Color("E88A8A"))
	var mouth := ArtPalette.color("character", "mouth", Color("5A3030"))
	_fill_ellipse(img, 32, 34, 26, 28, skin)
	## Cílios / olhos fechados.
	for i in 9:
		img.set_pixel(16 + i, 28, outline)
		img.set_pixel(16 + i, 29, outline.lightened(0.1))
		img.set_pixel(39 + i, 28, outline)
		img.set_pixel(39 + i, 29, outline.lightened(0.1))
	for i in 5:
		img.set_pixel(14 + i, 42, blush)
		img.set_pixel(45 + i, 42, blush)
	for x in range(28, 37):
		img.set_pixel(x, 48, mouth)
	return img


static func _fill_ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, color: Color) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := float(x - cx) / float(rx)
			var dy := float(y - cy) / float(ry)
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, color)


static func _draw_eye(
	img: Image,
	cx: int,
	cy: int,
	rx: int,
	ry: int,
	white: Color,
	iris_color: Color,
	outline: Color
) -> void:
	# Contorno irregular (hand-drawn).
	for y in range(cy - ry - 1, cy + ry + 2):
		for x in range(cx - rx - 1, cx + rx + 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := float(x - cx) / float(rx + 1)
			var dy := float(y - cy) / float(ry + 1)
			var d := dx * dx + dy * dy
			if d <= 1.15 and d >= 0.72:
				# Borda irregular: pula alguns pixels.
				if ((x * 3 + y * 5) % 7) != 0:
					img.set_pixel(x, y, outline)
	_fill_ellipse(img, cx, cy, rx - 1, ry - 1, white)
	_fill_ellipse(img, cx, cy + 1, 3, 4, iris_color)
	# Brilho.
	if cx + 2 < img.get_width() and cy - 2 >= 0:
		img.set_pixel(cx + 2, cy - 2, Color.WHITE)
		img.set_pixel(cx + 3, cy - 2, Color(1, 1, 1, 0.85))
	# Pestana superior grossa.
	for x in range(cx - rx + 1, cx + rx):
		var y := cy - ry + 1 + ((x + cx) % 2)
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
			img.set_pixel(x, y, outline)
			if y + 1 < img.get_height():
				img.set_pixel(x, y + 1, outline)
